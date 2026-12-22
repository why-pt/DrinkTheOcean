extends SceneTree
# Loaded both actual avatars; validate switch, grips and prior jump/walk variables
# on the real remote actor. Number keys use real Godot physical InputEventKey.
const Keys=preload("res://gameplay/hand_slot_input.gd")
const Avatar=preload("res://gameplay/trade_avatar.gd")
const Actions=preload("res://gameplay/remote_crew_actions.gd")
var bad:=PackedStringArray()
var checks:=0
func ck(ok:bool,what:String)->void:
	checks+=1
	if not ok: bad.append(what)
func _initialize()->void:call_deferred("_run")
func _run()->void:
	var e:=InputEventKey.new()
	for n in 6:
		for keycode:int in [KEY_0+n,KEY_KP_0+n]:
			e.pressed=true;e.physical_keycode=keycode
			ck(Keys.index_for(e)==n,"unmodified number should work")
			e.echo=true;ck(Keys.index_for(e)==-1,"ignore repeat");e.echo=false
			e.ctrl_pressed=true;ck(Keys.index_for(e)==-1,"ignore ctrl");e.ctrl_pressed=false
			e.pressed=false;ck(Keys.index_for(e)==-1,"ignore key release")
	for other:int in [KEY_6,KEY_KP_6,KEY_W,KEY_SPACE,KEY_E,KEY_F,KEY_ESCAPE]:
		e.pressed=true;e.physical_keycode=other;ck(Keys.index_for(e)==-1,"do not steal gameplay key")
	var players:Array[Avatar]=[]
	for seat in 2:
		var actor:=Avatar.new();root.add_child(actor);players.append(actor);actor.set_crew_slot(seat)
		actor.set_remote_tool(1,0,500,3000)
		var prev=actor._carry._body.mesh
		actor.set_remote_tool(1,0,500,3000,true)
		var comp=actor._carry._compass_prop
		ck(comp!=null and comp.visible and comp.has_node("TideLid") and not actor._carry._body.visible and not actor._carry._fill.visible,"one dry compass, not a bucket")
		actor.show_confirmed_action(Actions.SCOOP,Vector2(-3.64,-3.8))
		ck(actor._action==Actions.NONE,"do not animate compass as a scoop")
		for pose in [Vector3.ZERO,Vector3(0,0,-.8),Vector3(.1,.45,-1.1),Vector3(.3,0,-1.3)]:
			for i in 12:
				actor.follow(pose,1./60.,pose.y>0,func(_p:Vector2)->float:return 0.0)
			ck(actor._carry.to_global(actor._carry.grip()).distance_to(actor._hand_world(0))<.002,"left hand contact on walk/jump/landing")
		actor.set_remote_tool(1,0,500,3000,true)
		ck(comp==actor._carry._compass_prop,"reuse model on repeated state")
		actor.set_remote_tool(1,0,500,3000)
		ck(not comp.visible and actor._carry._body.visible and prev==actor._carry._body.mesh and actor._carry._fill.visible and actor._carry._fill.mesh!=null,"same bucket and visible saved water on return")
		actor.follow(actor.position,1./60.)
		ck(actor._carry.to_global(actor._carry.grip()).distance_to(actor._hand_world(1))<.002,"right hand regrips vessel on return")
	for error in bad:printerr(error)
	print("HAND_COMPASS_ART_INPUT: ",checks," checks, ",bad.size()," failed")
	for actor in players:actor.queue_free()
	await process_frame; quit(0 if bad.is_empty() else 1)
