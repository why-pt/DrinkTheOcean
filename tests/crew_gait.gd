extends SceneTree
const Hero=preload("res://gameplay/trade_avatar.gd")
var bad:=0
func check(ok:bool,what:String)->void:
	if not ok:
		bad+=1
		printerr(what)
func _initialize()->void:
	call_deferred("run")
func run()->void:
	for slot in 2:
		var avatar:=Hero.new()
		root.add_child(avatar)
		avatar.set_crew_slot(slot)
		var contacts:=0
		var highest:=0.0
		var max_stance:=0.0
		var worst_slip:=0.0
		var prev_pt:=Vector3.ZERO
		var prev_stance:=false
		for i in 560:
			avatar.follow(Vector3(0,0,-0.030*i),1.0/60)
			if i<100:
				continue
			var foot:=avatar._feet[0] as Node3D
			var point:=foot.to_global(Vector3(0,-0.10,0))
			var stance:bool=avatar._phase<0.5
			if stance:
				contacts+=1
				max_stance=maxf(max_stance,absf(point.y))
				if prev_stance:
					worst_slip=maxf(worst_slip,(prev_pt-point).length())
			highest=maxf(highest,point.y)
			prev_pt=point;prev_stance=stance
		print("crew ",slot," stance samples ",contacts," error ",max_stance," peak swing ",highest," slide/frame ",worst_slip)
		check(contacts>100 and max_stance<0.0015 and highest>0.10 and worst_slip<0.0007,"planted footsteps")
		for i in 160: avatar.follow(avatar.position,1.0/60)
		var heading=avatar.rotation.y
		var start:Vector3=avatar.position
		for i in 25: avatar.follow(start+Vector3.UP*.90,1.0/60,true)
		check(absf(avatar.rotation.y-heading)<.001 and avatar.position.y>.8 and avatar._jump>.90,"airborne movement and heading")
		check(avatar._shins[0].rotation.x < -0.5, "Tucked jump")
		avatar.free()
	print("CREW GAIT ", "PASS" if bad==0 else "FAIL")
	quit(bad)
