extends SceneTree
# Confirm that Main's actual remote deckhand follows replicated feet and that a
# vertical jump in place never changes the model's heading. No GPU is required.
const S = preload("res://network/session.gd")
const A = preload("res://gameplay/trade_avatar.gd")
var errors: Array[String] = []
func _initialize() -> void: call_deferred("_run")
func ck(ok: bool, label: String) -> void:
	if not ok:
		errors.append(label)
		printerr(label)
func wait_for(pred: Callable) -> bool:
	for i in 180:
		if pred.call():
			return true
		await create_timer(.015).timeout
	return false
func _run() -> void:
	var main = load("res://Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var host: S = main.session
	var port := int(OS.get_environment("GAME_TEST_PORT"))
	if port == 0: port=35926
	host.open(true, "127.0.0.1", port, null, false, true)
	var sub := Node.new()
	sub.name="Client"; root.add_child(sub)
	set_multiplayer(SceneMultiplayer.new(),sub.get_path())
	var ghost_main := Node.new()
	ghost_main.name=main.name; sub.add_child(ghost_main)
	var guest := S.new(); guest.name=host.name; ghost_main.add_child(guest)
	guest.open(false,"127.0.0.1",port)
	var ok := await wait_for(func():return guest.positions.size()==2 and host.positions.size()==2 and main.deckhands.size()==1)
	ck(ok,"host main scene created remote avatar after actual admission")
	if ok:
		var id := guest.multiplayer.get_unique_id()
		var avatar: A = main.deckhands[id]
		var y := avatar.position.y
		var yaw := avatar.rotation.y
		guest.jump_local()
		ck(await wait_for(func():return avatar.position.y>y+.42 and host.actor_airborne(id)),"guest jump lifted 3D avatar in host's scene")
		ck(await wait_for(func():return not host.actor_airborne(id) and absf(avatar.position.y-y)<.006),"3D avatar landed and settled")
		ck(absf(angle_difference(avatar.rotation.y,yaw))<.002,"jump in place preserves avatar heading")
	guest.close("");host.close("")
	print("JUMP VISIBLE TO HOST / MAIN: errors=",errors)
	quit(0 if errors.is_empty() else 1)
