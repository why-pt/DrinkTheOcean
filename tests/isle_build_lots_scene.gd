extends SceneTree
# End-to-end local UI signals + host Session + actual TradeIsland scene.
const Session = preload("res://network/session.gd")
const Lots = preload("res://economy/isle_build_lots.gd")
const Island = preload("res://gameplay/trade_island.gd")
const PlotPanel = preload("res://gameplay/land_plot_panel.gd")
const Turf = preload("res://gameplay/isle_grass_cover.gd")
const Token := Session.TradeRules.SUBUNITS_PER_TOKEN
var errors := PackedStringArray()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var island := Island.new()
	root.add_child(island)
	island.set_process(false)
	var session := Session.new()
	root.add_child(session)
	var panel := PlotPanel.new()
	root.add_child(panel)
	var port := int(OS.get_environment("EVREI_TEST_PORT"))
	session.open(true, "127.0.0.1", port if port > 0 else 43395, null, false, true, true)
	session.set_physics_process(false)
	var assembled := session.peer != null and island.mainland_lot_layer != null
	_require(assembled, "playable island and real local host")
	if not assembled:
		quit(1)
		return
	var wall := island.mainland_lot_layer
	var plot0 := wall.get_node("Plot01")
	var plot1 := wall.get_node("Plot02")
	_require(plot0.get_node("NativeBrush").visible and plot1.get_node("NativeBrush").visible
		and not plot0.get_node("ClearedPad").visible, "untouched plot has real plants and stones")
	var mask := Turf.build()
	for check in Lots.CENTERS:
		_require(Turf.sample(mask, check) < 0.02, "no permanent turf sprouts through reserved foundation")
	session.changed.connect(func():
		island.update_plot_lots(session.plot_lots, session.survey_mask)
		if panel.visible:
			var id := panel.plot_id()
			var quote := session.lot_quote(id)
			quote.in_range = session.lot_near(session.positions.get(1, Vector2.INF)) == id
			panel.refresh_quote(quote))
	session.lot_result.connect(func(id: int, ok: bool, message: String):
		panel.apply_result(id, ok, message, session.lot_quote(id)))
	panel.action_requested.connect(session.lot_action_local)
	session.tokens = 88 * Token
	session.buckets[0] = true
	session.trade_tool_tiers[0] = 1
	session.positions[1] = Lots.survey_point(0)
	session.isle_interact_local("survey", 0)
	session.positions[1] = Lots.STATIONS[0]
	panel.open_quote(session.lot_quote(session.lot_near(session.positions[1])))
	var actions: Dictionary = panel._actions
	_require(actions.has(0) and not actions[0].disabled, "surveyed plot opens clear button")
	if actions.has(0):
		actions[0].pressed.emit()
		actions["send"].pressed.emit()
	_require(session.plot_lots == [1,0,0] and session.tokens == 82 * Token
		and not plot0.get_node("NativeBrush").visible and plot0.get_node("ClearedPad").visible
		and plot1.get_node("NativeBrush").visible, "clear removes brushes only on selected plot")
	_require(actions.has(3) and not actions[3].disabled, "after clearing actual restaurant button available")
	if actions.has(3):
		actions[3].pressed.emit()
		actions["send"].pressed.emit()
	var building := plot0.get_node_or_null("CompletedBuilding/TerraceRestaurant") as MeshInstance3D
	_require(session.plot_lots == [4,0,0] and session.tokens == 10 * Token
		and building != null and building.mesh.get_surface_count() == 1, "paid choice builds visible restaurant immediately")
	_require(plot1.get_node("CompletedBuilding").get_child_count() == 0,
		"unselected neighbours don't build or lose foliage")
	island.update_plot_lots(Lots.initial(), 0)
	_require(plot0.get_node("CompletedBuilding").get_child_count() == 0
		and plot0.get_node("NativeBrush").visible, "loading a different save resets prior visual building")
	session.close("")
	if errors.is_empty():
		print("MAINLAND PLOT SCENE PASS: real menu buttons, host authority, one lot cleared and restaurant visibly built")
	else:
		printerr("MAINLAND PLOT SCENE FAIL: ", errors)
	quit(0 if errors.is_empty() else 1)

func _require(condition: bool, description: String) -> void:
	if not condition:
		errors.append(description)
