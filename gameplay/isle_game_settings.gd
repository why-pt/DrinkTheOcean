extends RefCounted


const PATH: = "user://settings.cfg"
const LEGACY_PATH: = "user://display_settings.cfg"
const WINDOWED: = 0
const BORDERLESS: = 1
const FULLSCREEN: = 2
const CONFIRM_MS: = 15000
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(640, 480), Vector2i(800, 600), Vector2i(960, 540), Vector2i(960, 600), 
	Vector2i(960, 640), Vector2i(1024, 640), Vector2i(1152, 720), Vector2i(1280, 720), 
	Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1440, 810), Vector2i(1440, 900), 
	Vector2i(1600, 900), Vector2i(1680, 1050), Vector2i(1920, 1080), Vector2i(1920, 1200), 
	Vector2i(2048, 1152), Vector2i(2560, 1440), Vector2i(2560, 1600), Vector2i(3440, 1440), 
	Vector2i(3840, 2160), 
]
var video: = {"mode": WINDOWED, "size": Vector2i(960, 640), "render_size": Vector2i.ZERO, "vsync": true}
var volume: = 100
var ambience: = 100
var effects: = 100
var sensitivity: = 100
var trial: Dictionary = {}
var deadline_ms: = 0
var _window: Window
var _restore: Dictionary = {}
var _native: = false
var _vsync_available: = true
var _startup_video: Dictionary = {}
var _frame_size: = Vector2i.ZERO
var _frame_inset: = Vector2i.ZERO

func start(window: Window) -> void :
	_window = window
	_native = DisplayServer.get_name() != "headless"
	var adapter: = RenderingServer.get_video_adapter_name().to_lower()

	_vsync_available = _native and not (adapter.contains("llvmpipe") or adapter.contains("softpipe") or adapter.contains("swrast"))

	var cli: = OS.get_cmdline_args()
	var forced_window: = cli.has("--resolution") or cli.has("--windowed") or cli.has("--maximized") or cli.has("--fullscreen")
	_measure_frame()
	var cfg: = ConfigFile.new()
	if cfg.load(PATH) == OK:
		volume = _number(cfg.get_value("audio", "volume", 100), 0, 100, 100)
		ambience = _number(cfg.get_value("audio", "ambience", 100), 0, 100, 100)
		effects = _number(cfg.get_value("audio", "effects", 100), 0, 100, 100)
		sensitivity = _number(cfg.get_value("controls", "mouse", 100), 25, 250, 100)
		var dims: Variant = cfg.get_value("display", "window_size", Vector2i(960, 640))
		video = validated({"mode": cfg.get_value("display", "mode", WINDOWED), 
			"size": dims if dims is Vector2i else Vector2i(960, 640), 
			"render_size": cfg.get_value("display", "render_size", Vector2i.ZERO), 
			"vsync": cfg.get_value("display", "vsync", true)})
	else:
		var legacy: = ConfigFile.new()
		if legacy.load(LEGACY_PATH) == OK and legacy.get_value("display", "fullscreen", false) == true:
			video.mode = BORDERLESS
		video = validated(video)

		if window.size.x > 0 and window.size.y > 0 and window.mode == Window.MODE_WINDOWED:
			video.size = validated({"size": window.size}).size
	apply_audio()
	if not _native:
		return
	if forced_window:
		_startup_video = video.duplicate()
		video.mode = actual_mode()
		if video.mode == WINDOWED and window.mode != Window.MODE_MAXIMIZED:
			video.size = validated({"size": window.size}).size
		_apply_vsync(video.vsync)
	else:
		_apply_video(video)

func available_modes() -> PackedInt32Array:

	if _native and DisplayServer.get_name().to_lower() == "windows":
		return PackedInt32Array([WINDOWED, BORDERLESS, FULLSCREEN])
	return PackedInt32Array([WINDOWED, BORDERLESS])

func vsync_available() -> bool:
	return _vsync_available

func actual_mode() -> int:
	match _window.mode:
		Window.MODE_EXCLUSIVE_FULLSCREEN: return FULLSCREEN
		Window.MODE_FULLSCREEN: return BORDERLESS
		_: return WINDOWED

func _screen_rect() -> Rect2i:
	if not _native:
		return Rect2i(0, 0, 1920, 1200)
	return Rect2i(DisplayServer.screen_get_position(_window.current_screen), DisplayServer.screen_get_size(_window.current_screen))

func _measure_frame() -> void :
	if not _native or _window.mode != Window.MODE_WINDOWED:
		return
	_frame_size = (_window.get_size_with_decorations() - _window.size).maxi(0)
	_frame_inset = (_window.position - _window.get_position_with_decorations()).maxi(0)

func _window_rect() -> Rect2i:
	var work: = _screen_rect()
	if _native:
		var usable: = DisplayServer.screen_get_usable_rect(_window.current_screen)
		if usable.has_area():
			work = usable.intersection(work)
	return Rect2i(work.position + _frame_inset, (work.size - _frame_size).maxi(1))

func available_sizes(extra: Vector2i = Vector2i.ZERO, render: = false) -> Array[Vector2i]:
	_measure_frame()
	var limit: = _screen_rect().size if render else _window_rect().size
	var result: Array[Vector2i] = []
	for dims in RESOLUTIONS:
		if dims.x <= limit.x and dims.y <= limit.y:
			result.append(dims)
	if extra.x > 0 and extra.y > 0 and extra.x <= limit.x and extra.y <= limit.y and not result.has(extra):
		result.append(extra)
	if result.is_empty():
		result.append(Vector2i(maxi(1, limit.x), maxi(1, limit.y)))
	result.sort_custom( func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	return result

func validated(value: Dictionary) -> Dictionary:
	var mode: = _number(value.get("mode", WINDOWED), WINDOWED, FULLSCREEN, WINDOWED)
	if not available_modes().has(mode):
		mode = BORDERLESS if mode == FULLSCREEN else WINDOWED
	var dims: Variant = value.get("size", Vector2i(960, 640))
	if not dims is Vector2i or dims.x < 480 or dims.y < 360:
		dims = Vector2i(960, 640)
	var supported: = available_sizes(dims)
	if not supported.has(dims):
		var pos: = Vector2i(960, 640)
		if supported.has(pos):
			dims = pos
		else:
			dims = supported.back()
	var render: Variant = value.get("render_size", Vector2i.ZERO)
	if not render is Vector2i or render.x < 480 or render.y < 360 or not available_sizes(render, true).has(render):
		render = Vector2i.ZERO
	var sync: Variant = value.get("vsync", true)
	return {"mode": mode, "size": dims, "render_size": render, "vsync": sync if sync is bool else true}

static func _number(value: Variant, low: int, high: int, fallback: int) -> int:
	return clampi(value, low, high) if value is int else fallback

func apply_audio() -> void :

	_apply_bus(&"Master", volume)
	_apply_bus(&"Ambience", ambience)
	_apply_bus(&"SFX", effects)

static func _apply_bus(bus: StringName, percent: int) -> void :
	var index: = AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, percent == 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.001, float(percent) / 100.0)))

func apply_ambience(value: int) -> Error:
	ambience = clampi(value, 0, 100)
	_apply_bus(&"Ambience", ambience)
	return store()

func apply_effects(value: int) -> Error:
	effects = clampi(value, 0, 100)
	_apply_bus(&"SFX", effects)
	return store()

func apply_volume(value: int) -> Error:
	volume = clampi(value, 0, 100)
	apply_audio()
	return store()

func apply_sensitivity(value: int) -> Error:
	sensitivity = clampi(value, 25, 250)
	return store()

func mouse_radians() -> float:
	return 0.0025 * float(sensitivity) / 100.0

func begin_video(value: Dictionary) -> bool:
	if not trial.is_empty():
		return false
	var next: = validated(value)
	if next == video:
		return false
	_restore = {"mode": _window.mode, "size": _window.size, "position": _window.position, 
		"borderless": _window.get_flag(Window.FLAG_BORDERLESS), "vsync": DisplayServer.window_get_vsync_mode(), 
		"scale_mode": _window.content_scale_mode, "scale_aspect": _window.content_scale_aspect, "scale_size": _window.content_scale_size}
	trial = next
	deadline_ms = Time.get_ticks_msec() + CONFIRM_MS
	_apply_video(trial)
	return true

func cancel_video() -> void :
	if trial.is_empty():
		return
	if _native:
		_window.mode = _restore.mode
		_window.set_flag(Window.FLAG_BORDERLESS, _restore.borderless)
		if int(_restore.mode) == Window.MODE_WINDOWED:
			_window.size = best_restore_size(_restore.size)
			var pos: Vector2i = _restore.position
			var work: = _screen_rect()
			_window.position = pos if work.encloses(Rect2i(pos, _window.size)) else _center_on_screen(_window.size)
		_window.content_scale_size = _restore.scale_size
		_window.content_scale_aspect = _restore.scale_aspect
		_window.content_scale_mode = _restore.scale_mode
		if _vsync_available:
			DisplayServer.window_set_vsync_mode(_restore.vsync)
	trial.clear()
	_restore.clear()
	deadline_ms = 0

func best_restore_size(dims: Vector2i) -> Vector2i:
	var screen: = _window_rect().size
	return Vector2i(mini(screen.x, dims.x), mini(screen.y, dims.y))

func confirm_video() -> Error:
	if trial.is_empty():
		return OK

	var previous: = video
	var startup: = _startup_video
	_startup_video = {}
	video = trial.duplicate()
	var result: = store()
	if result != OK:
		video = previous
		_startup_video = startup
		cancel_video()
		return result
	trial.clear()
	_restore.clear()
	deadline_ms = 0
	return OK

func toggle_target() -> Dictionary:
	var next: = video.duplicate()
	if actual_mode() == WINDOWED:
		next.size = validated({"size": _window.size}).size
		next.mode = BORDERLESS
	else:
		next.mode = WINDOWED
	return next

func store() -> Error:
	var cfg: = ConfigFile.new()
	var display: = _startup_video if not _startup_video.is_empty() else video
	cfg.set_value("display", "mode", display.mode)
	cfg.set_value("display", "window_size", display.size)
	cfg.set_value("display", "render_size", display.render_size)
	cfg.set_value("display", "vsync", display.vsync)
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("audio", "ambience", ambience)
	cfg.set_value("audio", "effects", effects)
	cfg.set_value("controls", "mouse", sensitivity)
	return cfg.save(PATH)

func _center_on_screen(dims: Vector2i) -> Vector2i:
	var work: = _window_rect()
	return work.position + (work.size - dims).maxi(0) / 2

func _apply_vsync(sync: bool) -> void :
	if _vsync_available:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if sync else DisplayServer.VSYNC_DISABLED)

func _apply_video(next: Dictionary) -> void :
	if not _native:
		return
	_apply_vsync(next.vsync)


	var logical: Vector2i = Vector2i.ZERO if int(next.mode) == WINDOWED else next.render_size
	_window.content_scale_size = logical
	_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	_window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED if logical == Vector2i.ZERO else Window.CONTENT_SCALE_MODE_VIEWPORT
	match int(next.mode):
		WINDOWED:
			_window.mode = Window.MODE_WINDOWED
			_window.set_flag(Window.FLAG_BORDERLESS, false)
			_measure_frame()
			var safe: = best_restore_size(next.size)
			if _window.size != safe or not _window_rect().encloses(Rect2i(_window.position, safe)):
				_window.size = safe
				_window.position = _center_on_screen(safe)
		FULLSCREEN:
			_window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		_:
			_window.mode = Window.MODE_FULLSCREEN
