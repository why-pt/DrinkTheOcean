extends SceneTree

const Session = preload("res://network/session.gd")
const Store = preload("res://saves/world_store.gd")
const PORT := 35489
const OCEAN_KM3 := 1335000000
const ML_PER_KM3 := 1000000000000000
var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred("_run")

func _require(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)

func _place_at_water(s: Session) -> void:
	# The old DRINK_AT is now a dry landing. Use the actual retreating bank.
	var edge := Session.ShoreIntake.edge_at_x(Session.ShoreIntake.CENTER_X,s._local_water_surface())
	s.positions[1] = edge + Vector2(0,0.27)
	s.feet_y.erase(1)
	s._vertical_speed.erase(1)
	_require(bool(s.trade_intake_probe(s.positions[1],0).ok), "fixture reaches valid wet edge")

func _run() -> void:
	var store := Store.new("user://ocean_test_%d" % OS.get_process_id())
	var s := Session.new()
	root.add_child(s)
	s.open(true, "127.0.0.1", PORT, store, false, true)
	if not s.peer:
		printerr("WORLD OCEAN FAIL: could not open host UDP ", PORT)
		quit(1)
		return

	_place_at_water(s)
	_require(s.ocean_used_km3 == 0 and s.ocean_used_ml == 0, "fresh shore starts with all ocean water")
	s.interact_local()
	_require(s.cargo == [500, 0] and s.ocean_used_km3 == 0 and s.ocean_used_ml == 500, "first coconut debits exactly 500 mL")
	s.buckets = [true, false]
	for draw in 41:
		# Mock disposal between real host draws to avoid unrelated shop/order gating in this fixture.
		s.cargo[0] = 0
		_place_at_water(s)
		s.interact_local()
		_require(s.cargo[0] == 3000 and s.ocean_used_km3 == 0 and s.ocean_used_ml == 500 + 3000 * (draw + 1), "real host draw #%d (old 120 L limit must not stop play)" % (draw + 1))

	s.ocean_used_km3 = 7
	s.ocean_used_ml = ML_PER_KM3 - 200
	s._sync_trade_ocean_preview()
	s.cargo[0] = 0
	s.buckets[0] = false
	_place_at_water(s)
	s.interact_local()
	_require(s.cargo[0] == 500 and s.ocean_used_km3 == 8 and s.ocean_used_ml == 300, "500 mL draw crosses split-unit boundary exactly")

	s.ocean_used_km3 = OCEAN_KM3 - 1
	s.ocean_used_ml = ML_PER_KM3 - 317
	s._sync_trade_ocean_preview()
	s.cargo = [0, 0]
	_place_at_water(s)
	s.interact_local()
	_require(s.cargo[0] == 317 and s.ocean_used_km3 == OCEAN_KM3 and s.ocean_used_ml == 0, "last less-than-coconut draw reaches precisely 1,335,000,000 km³")
	s.cargo = [0, 0]
	_place_at_water(s)
	s.interact_local()
	_require(s.cargo[0] == 0 and s.ocean_used_km3 == OCEAN_KM3 and s.ocean_used_ml == 0 and not s.trade_ocean_can_draw(), "no overshoot after complete depletion")
	s.close("")
	s.open(true, "127.0.0.1", PORT, store, true)
	_require(s.peer != null and s.ocean_used_km3 == OCEAN_KM3 and s.ocean_used_ml == 0, "exact total survives save and reopen")
	if s.peer:
		# Simulate a stranded guest cargo when the ocean ledger is exactly exhausted.
		s.cargo = [0, 317]
		_place_at_water(s)
		s.interact_local(true)
		_require(s.ocean_used_km3 == OCEAN_KM3 - 1 and s.ocean_used_ml == ML_PER_KM3 - 317 and s.cargo == [0, 0], "recovering guest water borrows one km³ and restores 317 mL")
		s.interact_local()
		_require(s.ocean_used_km3 == OCEAN_KM3 and s.ocean_used_ml == 0 and s.cargo == [317, 0], "reclaimed water can be drawn exactly once")
		s.close("")
	for i in 2:
		DirAccess.remove_absolute(store._path(i))
	if failures.is_empty():
		print("WORLD OCEAN PASS")
	else:
		printerr("WORLD OCEAN FAIL: ", failures)
	quit(0 if failures.is_empty() else 1)
