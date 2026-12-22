extends SceneTree
const A := preload("res://gameplay/remote_crew_actions.gd")
const Ocean := preload("res://economy/ocean_volume.gd")
var failures := 0

func _initialize() -> void:
	var start := row(0,0,50,42,Ocean.ML_PER_KM3-250)
	var scoop := row(500,0,50,43,250)
	var pour := row(0,0,550,43,250)
	check(A.compare(start,scoop,0)==A.SCOOP and A.compare(start,scoop,1)==A.NONE,"positive exact wrap matches just host")
	check(A.compare(scoop,pour,0)==A.POUR and A.compare(scoop,pour,1)==A.NONE,"exact cargo-to-tank matches just host")
	check(A.compare(scoop,scoop,0)==A.NONE and A.compare(pour,pour,1)==A.NONE,"repeat receipt is inert")
	check(A.compare(PackedInt64Array(),scoop,0)==A.NONE,"first loaded/rejoin state never mimics a gesture")
	check(A.compare(start,row(500,3000,50,43,3250),0)==A.NONE,"coalesced dual intake discarded, not guessed")
	check(A.compare(row(500,3000,0,43,3250),row(0,0,3500,43,3250),1)==A.NONE,"coalesced dual pour discarded")
	check(A.compare(scoop,row(0,0,50,42,Ocean.ML_PER_KM3-250),0)==A.NONE,"cargo recovery is not pour")
	check(A.compare(scoop,row(0,0,50,43,250),0)==A.NONE,"delivery/consumption is not pour")
	check(A.compare(scoop,row(0,0,550,43,250,1),0)==A.NONE,"equipment plus cargo changes skipped")
	check(A.compare(scoop,row(500,0,50,43,250,0,1),0)==A.NONE,"till sale not attributed to an actor")
	check(A.compare(start,row(500,0,150,43,250),0)==A.NONE,"ambiguous unrelated tank growth skipped")
	check(A.compare(row(0,9,0,2,0),row(0,509,0,2,500),1)==A.SCOOP,"guest too, with already held cargo")
	print("REMOTE ACTION PROJECTION ", "PASS" if failures==0 else failures)
	quit(failures)
func row(c0:int,c1:int,tank:int,km:int,ml:int,tier:=0,served:=0)->PackedInt64Array:
	return PackedInt64Array([c0,c1,tank,km,ml,served,tier,0,1,0])
func check(ok:bool, what:String)->void:
	if not ok:
		failures+=1
		printerr(what)
