extends SceneTree
# Two real ENet peers; fixture positions and tides come from the authoritative
# host. Every guest E follows the original native Session interaction RPC.
const S=preload("res://network/session.gd")
const Shore=S.ShoreIntake
const Map=preload("res://gameplay/open_map.gd")
const Gear=preload("res://economy/isle_scoop_gear.gd")
const Ocean=preload("res://economy/ocean_volume.gd")
var h:=S.new()
var g:=S.new()
var gid:=0
var bad:=0
func _initialize()->void:
	call_deferred("run")
func ck(ok:bool,what:String)->void:
	if not ok:
		bad+=1;printerr("FAIL: ",what)
func until(pred:Callable)->bool:
	for tick in 230:
		if pred.call():
			return true
		await create_timer(.016).timeout
	return false
func wait_rpc()->void:
	await create_timer(.12).timeout
func fixture(p_host:Vector2,p_guest:Vector2,guest_air:bool=false)->void:
	h.positions[1]=p_host
	h.positions[gid]=p_guest
	h.feet_y.clear()
	h._vertical_speed.clear()
	if guest_air:
		h.feet_y[gid]=Map.foot_y(p_guest)+.21
		h._vertical_speed[gid]=.5
	h._send_world(false)
	h.apply_island_state.rpc(h.island_event,h.island_tide_mm)
	h.apply_positions.rpc(h.positions,h.feet_y,h._vertical_speed.keys())
func run()->void:
	h.name="Session"
	root.add_child(h)
	var scope:=Node.new()
	scope.name="Remote"
	root.add_child(scope)
	set_multiplayer(SceneMultiplayer.new(),scope.get_path())
	g.name="Session"
	scope.add_child(g)
	var port:=int(OS.get_environment("EVREI_TEST_PORT"))
	if port<=0:port=45398
	h.open(true,"127.0.0.1",port,null,false,true,true)
	h.cargo=[0,270] # Existing carried cargo may predate the change.
	h._change_trade_ocean_used(270)
	g.open(false,"127.0.0.1",port)
	if not await until(func()->bool: return h.positions.size()==2 and g.positions.size()==2 and g.trade_mode):
		printerr("No two-peer world")
		quit(3)
		return
	h.set_physics_process(false)
	g.set_physics_process(false)
	gid=g.multiplayer.get_unique_id()
	h.island_tide_mm=120
	fixture(S.DRINK_AT,S.DRINK_AT)
	await wait_rpc()
	ck(g.cargo==[0,270] and h.cargo==[0,270],"existing cargo arrives without changing the saved identity/volume")
	h.interact_local()
	g.interact_local()
	await wait_rpc()
	ck(h.cargo==[0,270] and h.ocean_used_ml==270 and not g.trade_can_draw_at(S.DRINK_AT,1),"dry legacy E rejected by host and guest prompt")
	fixture(S.DRINK_AT,S.Balance.TRADE_TANK)
	await wait_rpc()
	g.interact_local()
	ck(await until(func()->bool: return g.tank_units==270 and g.cargo[1]==0),"previously carried water can be poured at original tank")
	ck(h.ocean_used_ml==270,"pour is not a second ocean debit")
	var high:=h._local_water_surface()
	var host_high:=Shore.edge_at_x(Shore.CENTER_X-.20,high)+Vector2(0,.27)
	var guest_high:=Shore.edge_at_x(Shore.CENTER_X+.20,high)+Vector2(0,.27)
	fixture(host_high,guest_high,true)
	await wait_rpc()
	ck(h.trade_can_draw_at(host_high,0) and not g.trade_can_draw_at(guest_high,1),"host and airborne guest independently checked")
	g.interact_local()
	h.interact_local()
	await wait_rpc()
	ck(h.cargo==[500,0] and h.ocean_used_ml==770,"only grounded first coconut succeeds")
	fixture(host_high,guest_high)
	ck(await until(func()->bool: return g.trade_can_draw_at(guest_high,1)), "replicated grounded foot and tide enable guest prompt")
	g.interact_local()
	g.interact_local()
	ck(await until(func()->bool: return g.cargo==[500,500] and g.ocean_used_ml==1270),"guest first coconut fills once; repeated RPC cannot overfill")
	fixture(S.Balance.TRADE_TANK,S.Balance.TRADE_TANK)
	await wait_rpc()
	g.interact_local()
	h.interact_local()
	ck(await until(func()->bool: return g.tank_units==1270 and g.cargo==[0,0]),"original tank accepts both players at once, no ocean double debit")
	ck(h.ocean_used_ml==1270,"shared tank still uses exact ledger")
	h.ocean_used_km3=int(float(Ocean.TOTAL_KM3)*.95)
	h.ocean_used_ml=0
	h.island_tide_mm=0
	h._sync_trade_ocean_preview()
	h.buckets[1]=true
	h.trade_tool_tiers[1]=2
	h.scoop_masks[1]=Gear.bit(Gear.HOSE)
	h.scoop_equipped[1]=Gear.HOSE
	fixture(host_high,guest_high)
	ck(await until(func()->bool: return g.trade_scoop_kit(1)==Gear.HOSE and absf(g._local_water_surface()-h._local_water_surface())<.001),"guest sees same lower surface with owned hose")
	g.interact_local()
	h.interact_local()
	await wait_rpc()
	ck(h.cargo==[0,0] and h.ocean_used_ml==0,"old high-tide wet point becomes dry and denies both players")
	var low:=h._local_water_surface()
	var host_low:=Shore.edge_at_x(Shore.CENTER_X-.20,low)+Vector2(0,.86)
	var guest_low:=Shore.edge_at_x(Shore.CENTER_X+.20,low)+Vector2(0,.86)
	fixture(host_low,guest_low)
	ck(await until(func()->bool: return g.trade_can_draw_at(guest_low,1)), "hose can reach a current wet target farther than hand")
	ck(not h.trade_can_draw_at(host_low,0),"ordinary coconut can't draw from same dry band")
	g.interact_local()
	h.interact_local()
	ck(await until(func()->bool: return g.cargo==[0,8000] and g.ocean_used_ml==8000),"guest hose still gets actual 8 L, no host cargo stealing")
	fixture(S.Balance.TRADE_TANK,S.Balance.TRADE_TANK)
	await wait_rpc()
	g.interact_local()
	ck(await until(func()->bool: return g.tank_units==9270 and g.cargo==[0,0]),"8 L canister can pour at tank after recession")
	ck(h.ocean_used_ml==8000,"tank E did not draw with hose")
	g.close("")
	h.close("")
	print("LIVE SHORE ENET ", "PASS" if bad==0 else "FAIL", " - ",bad)
	quit(bad)
