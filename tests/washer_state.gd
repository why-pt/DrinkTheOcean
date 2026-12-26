extends SceneTree
const W = preload("res://gameplay/washer/washer_state.gd")
var bad := 0
var count := 0

func ck(ok: bool, label: String) -> void:
	count += 1
	if not ok:
		bad += 1
		printerr("FAIL ",label)

func _initialize() -> void:
	var w := W.new()
	var noon := 43200000.0
	ck(w.layers==0 and w.pay_pulse(0,0,500,0)==0,"free clean start / empty trigger")
	ck(not w.consider_gull(1,10,noon),"no early grind")
	w.tick_host(181.0)
	ck(not w.consider_gull(2,4,noon) and not w.consider_gull(3,10,0.0),"five paid customers / daylight prerequisite")
	ck(w.consider_gull(4,5,noon) and w.layers==0,"flyover begins before stain")
	ck(not w.tick_host(2.0) and w.tick_host(.60) and w.layers==3,"single visible landing")
	ck(not w.tick_host(7.0) and not w.consider_gull(4,5,noon),"no second stain")
	var stock := 590
	var stale := w.serial
	ck(w.pay_pulse(0,stale,500,500)==0,"current quote protected")
	stock -= w.pay_pulse(1,w.serial,stock,500)
	ck(stock==560 and w.layers==2 and w.owner==1,"first paid layer, authoritative owner")
	ck(w.pay_pulse(0,stale,stock,500)==0 and w.pay_pulse(1,w.serial,stock,500)==0,"same observation / spam rejected")
	w.tick_host(.34)
	ck(w.pay_pulse(0,w.serial,stock,500)==0,"two operators cannot overlap")
	stock -= w.pay_pulse(1,w.serial,stock,500)
	w.tick_host(.50)
	stock -= w.pay_pulse(0,w.serial,stock,500)
	ck(stock==500 and w.layers==0 and w.buyer_rate()==1.0,"90 mL/mark, complete and normal demand")
	var mirror := W.new()
	mirror.accept(w.wire())
	ck(mirror.offered and mirror.layers==w.layers and mirror.serial==w.serial,"snapshot")
	mirror.restore(null)
	ck(not mirror.offered and mirror.layers==0 and mirror.fx_left==0,"old save / disconnect resets")
	mirror.restore([9,1234])
	ck(mirror.persist()==[9,1234] and is_equal_approx(mirror.buyer_rate(),.96),"bounded optional save and demand")
	ck(not W.valid_save([10,0]) and not W.valid_save([1,-1]) and not W.valid_save([2.0,4]),"malformed save rejected")
	ck(W.at_station(W.STATION) and not W.at_station(W.Base.CHECKOUT_FRAME+Vector2(-.2,-.3)), "service side only, no wash through booth")
	ck(not W.at_station(Vector2.INF) and not W.at_station(W.STATION+Vector2(3.0,0.0)), "invalid or far away")
	ck(W.legal_operator(0,false,0,false) and W.legal_operator(1,false,0,false), "both seats")
	ck(not W.legal_operator(0,true,0,false) and not W.legal_operator(0,false,1,false) and not W.legal_operator(0,false,0,true), "booth / full vessel / airborne")
	w.restore([6,123456])
	ck(w.persist()==[6,123456] and w.layers==6, "millisecond save round-trip")
	mirror.accept(w.wire())
	mirror.accept(["bad"])
	ck(mirror.layers==6 and mirror.offered, "bad delta leaves prior snapshot alone")
	mirror.accept(null)
	ck(not mirror.offered and mirror.layers==0,"old host removes feature")
	print("WASHER STATE ",count-bad,"/",count)
	quit(1 if bad>0 else 0)
