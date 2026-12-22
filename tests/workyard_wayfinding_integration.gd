extends "res://tests/workyard_landmarks.gd"
var extra_done:=false
func _project_sign(tag: String, sign:Label3D, at:Vector2, natural_spawn:bool, minw:float,minh:float)->void:
	super(tag,sign,at,natural_spawn,minw,minh)
	if extra_done:return
	extra_done=true
	var start:Label3D=game.trade_island.ocean_goal_board.get_node("WorkIslandDirections")
	for i in 2:
		super("goal-directions-"+str(i),start,Balance.TradeBase.SPAWNS[i],true,100,20)
	var junction:Node3D=game.trade_island.get_node("TradeJunctionSign")
	var left_at:=Balance.TradeBase.ARRIVAL_TO_JUNCTION[5]
	for child in junction.get_children():
		if child is Label3D:
			var txt:=String(child.text)
			super("fork-"+txt,child,left_at,false,60,8)
			var target:Vector2=Balance.TradeBase.TANK if "БАК" in txt else (Balance.TradeBase.WORKSHOP if "МАСТЕРСКАЯ" in txt else Balance.TradeBase.REGISTER)
			var delta:=target-Balance.TradeBase.AT_SPLIT
			var screen:=Vector2(-delta.x,-delta.y).normalized()
			var glyph:=txt[-1];var options:={"→":Vector2.RIGHT,"↑":Vector2.UP,"↓":Vector2.DOWN,"←":Vector2.LEFT,"↖":Vector2(-1,-1),"↗":Vector2(1,-1),"↙":Vector2(-1,1),"↘":Vector2(1,1)}
			expect(options.has(glyph) and screen.dot(Vector2(options[glyph]).normalized())>=cos(PI/8.)-.001,"direction to physical target "+txt)
	var marks:Node=game.trade_island.get_node("WorkingIslandWayfinding")
	var arrows:=[]
	for mesh:MeshInstance3D in marks.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh is ArrayMesh:continue
		var vert:PackedVector3Array=mesh.mesh.get_faces()
		for q in range(0,vert.size(),6):
			var p:=vert[q];var left:=vert[q+1];var right:=vert[q+5]
			var dir:=Vector2(p.x-.5*(left.x+right.x),p.z-.5*(left.z+right.z)).normalized()
			var mid:=Vector2(p.x,p.z)-dir*.23
			arrows.append([mid,dir])
	for i in arrows.size():
		for j in range(i):
			var a:Array=arrows[i];var b:Array=arrows[j]
			if Vector2(a[1]).dot(Vector2(b[1]))<-.85 and Vector2(a[0]).distance_to(Vector2(b[0]))<.45:
				expect(false,"opposing/overlapping dry chevrons "+str(a)+" and "+str(b))
	print("Dry stencils count=",arrows.size())

	expect(game.trade_island.get_node("OceanShoreWaymark").has_node("FinalShoreInlay"),"final dry foot marker visible")
	_view(at,sign.global_position,natural_spawn)
