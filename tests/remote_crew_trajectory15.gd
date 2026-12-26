extends SceneTree
const Hero=preload("res://gameplay/trade_avatar.gd")
var checks:=0;var fails:=0;var worst:=1.;var maximum_gap:=0.
func _initialize()->void: go.call_deferred()
func go()->void:
 var v:=Hero.new();root.add_child(v)
 for seat in 2:
  v.set_crew_slot(seat)
  for key in range(13):
   if key in [1,2]:continue # side-carry OBB envelope now covered by remote_crew_hang16.gd
   v.set_remote_tool(key if key<10 else 1,0 if key<10 else key-9,0,500)
   for kind in range(7):
    for gait in range(7):
     for tick in range(25):
      for step in range(12):
       v._weight=0. if gait in [0,3] else (0.45 if gait==5 else 1.)
       v._jump=1. if gait==3 else (.45 if gait==6 else 0.)
       v._landing=1. if gait==4 else (.55 if gait==5 else 0.)
       v._speed_weight=1. if gait in [2,4,6] else 0.
       v._phase=float(step)/12.
       v._action=kind
       v._action_age=float(tick)/24.*(.66 if kind==1 else .78)
       v._pose()
       var torso:=v._torso as MeshInstance3D
       var item:=v._carry._body as MeshInstance3D
       var box:AABB=torso.global_transform.affine_inverse()*item.global_transform*item.get_aabb()
       var clearance:float=torso.get_aabb().position.z-box.end.z
       var gap:=maxf(v._hand_world(0).distance_to(v._carry.to_global(v._carry.support())),v._hand_world(1).distance_to(v._carry.to_global(v._carry.grip())))
       checks+=1;worst=minf(worst,clearance);maximum_gap=maxf(maximum_gap,gap)
       if clearance<.007 or gap>.001:
        fails+=1
        if fails<=20:print("FAIL ",seat," key ",key," kind ",kind," gait ",gait," tick ",tick," phase ",step," clearance ",clearance," wrist ",gap)
 v.free();print("ALL_CARRY phases=",checks," fails=",fails," min_chest_m=",worst," max_wrist_m=",maximum_gap);quit(0 if fails==0 else 1)
