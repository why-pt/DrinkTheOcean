extends Node
## Bounded ENet datagram adapter for TWO players and the trusted room service.
## This does not replace Godot multiplayer authority, carry saves, or expose a UDP
## listener on the LAN. Uses TLS on every service URL except explicit local test URLs.
signal room_created(code: String)
signal tunnel_ready(local_port: int)
signal tunnel_closed(message: String)

enum Phase { IDLE, CONNECTING, WAITING, PAIRED }
const MAX_PACKET := 1500
const MAX_PENDING := 128
const BUDGET := 64
const BUFFER_BYTES := 262144
const MAX_BUFFERED_SEND := 131072
const SIGNAL_TIMEOUT_MS := 15000
const GUEST_TIMEOUT_MS := 20000
const HOST_TIMEOUT_MS := 600000
const LOOPBACK := "127.0.0.1"
const CODE_CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
var phase: Phase = Phase.IDLE
var _ws: WebSocketPeer
var _udp: PacketPeerUDP
var _hosting := false
var _destination := 0
var _room_code := ""
var _deadline := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(phase != Phase.IDLE)

func _exit_tree() -> void:
	stop()

static func valid_room_code(code: String) -> bool:
	if code.length() != 8:
		return false
	for i in code.length():
		if not CODE_CHARS.contains(code.substr(i, 1)):
			return false
	return true

static func valid_endpoint(value: String) -> bool:
	if value.is_empty() or value.length() > 2048 or value != value.strip_edges():
		return false
	if value.contains("#") or value.contains("\\") or value.contains("@"):
		return false
	for i in value.length():
		if value.unicode_at(i) < 33 or value.unicode_at(i) == 127:
			return false
	if value.begins_with("wss://"):
		return not value.substr(6).get_slice("/", 0).is_empty()
	if not value.begins_with("ws://"):
		return false
	var authority := value.substr(5).get_slice("/", 0)
	return authority == "127.0.0.1" or (authority.begins_with("127.0.0.1:") and authority.substr(10).is_valid_int() and authority.substr(10).to_int() >= 1 and authority.substr(10).to_int() <= 65535)

func create_room(url: String, local_game_port: int) -> Error:
	if local_game_port < 1 or local_game_port > 65535:
		return ERR_INVALID_PARAMETER
	return _begin(url, true, local_game_port, "")

func join_room(url: String, code: String) -> Error:
	var normalized := code.strip_edges().to_upper()
	if not valid_room_code(normalized):
		return ERR_INVALID_PARAMETER
	return _begin(url, false, 0, normalized)

func _begin(url: String, is_host: bool, local_port: int, code: String) -> Error:
	if phase != Phase.IDLE:
		return ERR_ALREADY_IN_USE
	if not valid_endpoint(url):
		return ERR_INVALID_PARAMETER
	_hosting = is_host
	_destination = local_port
	_room_code = code
	_udp = PacketPeerUDP.new()
	var result := _udp.bind(0, LOOPBACK, BUFFER_BYTES)
	if result != OK:
		stop()
		return result
	if is_host:
		result = _udp.set_dest_address(LOOPBACK, local_port)
		if result != OK:
			stop()
			return result
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = BUFFER_BYTES
	_ws.outbound_buffer_size = BUFFER_BYTES
	_ws.max_queued_packets = MAX_PENDING
	result = _ws.connect_to_url(url)
	if result != OK:
		stop()
		return result
	phase = Phase.CONNECTING
	_deadline = Time.get_ticks_msec() + SIGNAL_TIMEOUT_MS
	set_process(true)
	return OK

func stop() -> void:
	phase = Phase.IDLE
	set_process(false)
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.close(1000, "Room closed")
	if _udp != null:
		_udp.close()
	_ws = null
	_udp = null
	_destination = 0
	_room_code = ""
	_deadline = 0

func _fail(message: String) -> void:
	stop()
	tunnel_closed.emit(message)

func _process(_delta: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	var state := _ws.get_ready_state()
	if state == WebSocketPeer.STATE_CLOSED or state == WebSocketPeer.STATE_CLOSING:
		_fail("Соединение с комнатой закрыто.")
		return
	if phase != Phase.PAIRED and Time.get_ticks_msec() > _deadline:
		_fail("Время ожидания комнаты истекло.")
		return
	if state != WebSocketPeer.STATE_OPEN:
		return
	if phase == Phase.CONNECTING:
		var message := {"op": "create"} if _hosting else {"op": "join", "code": _room_code}
		if _ws.send_text(JSON.stringify(message)) != OK:
			_fail("Не удалось передать запрос комнаты.")
			return
		phase = Phase.WAITING
		_deadline = Time.get_ticks_msec() + (HOST_TIMEOUT_MS if _hosting else GUEST_TIMEOUT_MS)
	for i in mini(_ws.get_available_packet_count(), BUDGET):
		var data := _ws.get_packet()
		if _ws.get_packet_error() != OK:
			_fail("Не удалось прочитать данные комнаты.")
			return
		if _ws.was_string_packet():
			if not _control(data):
				return
		elif phase != Phase.PAIRED or data.is_empty() or data.size() > MAX_PACKET:
			_fail("Некорректный игровой пакет комнаты.")
			return
		elif _destination > 0:
			# Short transient UDP errors act like ordinary packet loss; ENet owns retries.
			_udp.put_packet(data)
		if _ws == null:
			return
	if phase != Phase.PAIRED:
		return
	for i in mini(_udp.get_available_packet_count(), BUDGET):
		var packet := _udp.get_packet()
		if _udp.get_packet_error() != OK:
			break
		if packet.is_empty() or packet.size() > MAX_PACKET or _udp.get_packet_ip() != LOOPBACK:
			continue
		var src := _udp.get_packet_port()
		if _destination == 0:
			# The joining ENet socket sends the first handshake from its ephemeral port.
			if src <= 0 or _udp.set_dest_address(LOOPBACK, src) != OK:
				continue
			_destination = src
		if src != _destination:
			continue
		if _ws.get_current_outbound_buffered_amount() < MAX_BUFFERED_SEND:
			_ws.send(packet, WebSocketPeer.WRITE_MODE_BINARY)

func _control(data: PackedByteArray) -> bool:
	if data.size() == 0 or data.size() > 1024:
		_fail("Неподдерживаемое сообщение комнаты.")
		return false
	var obj: Variant = JSON.parse_string(data.get_string_from_utf8())
	if typeof(obj) != TYPE_DICTIONARY:
		_fail("Некорректный ответ сервера комнат.")
		return false
	var op: Variant = obj.get("op")
	if op == "created" and _hosting and phase == Phase.WAITING and _room_code.is_empty():
		var code: Variant = obj.get("code")
		if typeof(code) == TYPE_STRING and valid_room_code(code):
			_room_code = code
			room_created.emit(code)
			return phase != Phase.IDLE
	elif op == "ready" and phase == Phase.WAITING and not _room_code.is_empty():
		phase = Phase.PAIRED
		tunnel_ready.emit(_udp.get_local_port())
		return phase != Phase.IDLE
	elif op == "error":
		_fail("Комната недоступна, заполнена или срок кода истёк.")
		return false
	_fail("Неожиданный ответ сервера комнат.")
	return false
