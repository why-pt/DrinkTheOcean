extends SceneTree
# Structural visual checks; the native capture fixture separately exercises
# the real C key and ENet-driven player/observer view.
const Hud = preload("res://gameplay/postcard_hud.gd")
const Markers = preload("res://gameplay/postcard_island_markers.gd")
const Postcard = preload("res://economy/isle_photo_postcard.gd")
var failures := PackedStringArray()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var hud := Hud.new()
	root.add_child(hud)
	var world := Markers.new()
	root.add_child(world)
	var aligned := {"aligned": true, "clear": true}

	world.apply_state(true,0)
	hud.present(true,0,0,aligned,true,Postcard.HOLD_MS-10)
	_require(hud._mode and hud._holding and hud._progress>0.95 and hud._flash_until==0
		and not hud._toast.visible and not world._glints[0].visible, "even an almost aligned full exposure has no speculative confirmation")
	hud.show_notice("Кадр не сохранился. Жетоны не начислены.")
	hud.present(true,0,0,aligned,true,0)
	_require(not hud._success and hud._flash_until==0 and not world._glints[0].visible
		and hud._toast.text=="Кадр не засчитан", "failure is an amber text receipt, never flash or pose")

	# Actor is aiming at the first stand, a partner independently finishes the second.
	hud.present(true,0,2,aligned,true,Postcard.HOLD_MS-10)
	world.apply_state(true,2)
	_require(hud._mode and hud._toast.visible and hud._flash_until==0
		and not world._glints[0].visible and world._glints[1].visible
		and hud._receipt_subtitle.text=="Домик сетей",
		"partner's other photograph updates team receipt and only their world indicator; no full-screen flash")
	var burst_at: int = world._glint_started[1]
	world.apply_state(true,2)
	_require(world._glint_started[1]==burst_at, "duplicate replicated mask does not replay a physical shutter")

	# Only an authoritative new local frame switches the viewfinder into a success.
	hud.present(true,0,3,aligned,true,Postcard.HOLD_MS)
	world.apply_state(true,3)
	_require(hud._flash_until>Time.get_ticks_msec() and not hud._mode
		and hud._toast.text.contains("+6") and hud._receipt_subtitle.text=="Сломанный причал",
		"acceptance closes focus and briefly confirms the completed postcard with subject and award")
	var until := Time.get_ticks_msec() + Markers.GLINT_MS + 35
	while Time.get_ticks_msec() < until:
		await create_timer(0.030).timeout
	await process_frame
	_require(not world._glints[0].visible and not world._glints[1].visible and not world.is_processing(),
		"mounted camera flash ends and has no recurring work")
	hud.present(false,-1,3,{},false,0)
	world.apply_state(false,3)
	hud.present(true,0,3,aligned,false,0)
	world.apply_state(true,3)
	_require(hud._flash_until==0 and not hud._toast.visible and not world._glints[0].visible
		and world._plates[0].text=="КАДР ПРИНЯТ" and world._plates[1].text=="КАДР ПРИНЯТ",
		"rejoin restores completed plates without phantom receipt or flash")
	if failures.is_empty():
		print("PHOTO SHUTTER VISUALS PASS: focus / failure / partner / accepted / rejoin")
	else:
		printerr("PHOTO SHUTTER VISUALS FAIL: ",failures)
	quit(0 if failures.is_empty() else 1)

func _require(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
