extends SceneTree
func _initialize() -> void: call_deferred("_test")
func _test() -> void:
 var main = load("res://Main.tscn").instantiate()
 root.add_child(main)
 await process_frame
 main.lobby.create_requested.emit(0,1,28973)
 await process_frame
 assert(main.trade_active)
 var kiosk = main.trade_island.checkout_dressing
 var banner: Node3D = kiosk.get_node("PrintedCashierBanner")
 var readout: Node3D = kiosk.get_node("CheckoutReadout")
 assert(kiosk.get_node("CheckoutScreen").size==Vector2i(640,200))
 assert(absf(kiosk._event_pill.get_child(0).position.y-readout.position.y)>0.17)
 kiosk.update_display("Рыбак", "2,5 л", "24 / 24 жет.", true)
 assert(kiosk._readout.customer=="Рыбак" and kiosk._readout.volume=="2,5 л" and kiosk._readout.till=="24 / 24 жет." and kiosk._readout.full)
 for stage in range(10):
  kiosk.set_stall_level(stage)
  assert(is_instance_valid(readout) and is_instance_valid(banner))
 kiosk.update_display("", "", "", false)
 assert(kiosk._readout.customer=="" and not kiosk._readout.full)
 print("CHECKOUT READOUT PASS - all stall stages; live balance, order, empty and full; banner and event retained")
 main.session.close("")
 quit()
