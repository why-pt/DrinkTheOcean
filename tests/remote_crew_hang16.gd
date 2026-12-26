extends SceneTree
const Hero=preload("res://gameplay/trade_avatar.gd")
var free_left_min:=999.;var palm_attachment:=0.
var checks:=0;var fails:=0;var max_overlap:=0.;var wrist_gap:=0.;var idle_angle:=0.;var idle_max_y:=0.;var max_jump:=0.;var hand_support:=0.;var bad_phase:=""
func _initialize()->void: go.call_deferred()
func separation(a:MeshInstance3D,b:MeshInstance3D)->float:
 var ba:=a.get_aabb();var bb:=b.get_aabb();var ta:=a.global_transform;var tb:=b.global_transform
 var ca:=ta*ba.get_center();var cb:=tb*bb.get_center()
 var axes:Array[Vector3]=[ta.basis.x.normalized(),ta.basis.y.normalized(),ta.basis.z.normalized(),tb.basis.x.normalized(),tb.basis.y.normalized(),tb.basis.z.normalized()]
 for i in 3:
  for j in range(3,6):
   var axis:=axes[i].cross(axes[j]);if axis.length_squared()>1e-8:axes.append(axis.normalized())
 var best:=-1e3
 for axis in axes:
  var ra:float=(ta.basis.transposed()*axis).abs().dot(ba.size*.5)
  var rb:float=(tb.basis.transposed()*axis).abs().dot(bb.size*.5)
  best=maxf(best,absf((ca-cb).dot(axis))-ra-rb)
 return best
func go()->void:
 var v:=Hero.new();root.add_child(v)
 for seat in 2:
  v.set_crew_slot(seat)
  for key in [1,2]:
   v.set_remote_tool(key,0,500,700)
   var bodies:Array[MeshInstance3D]=[v._torso,v._hips,v._thighs[0],v._thighs[1],v._shins[0],v._shins[1]]
   for kind in range(7):
    for gait in range(7):
     for step in range(12):
      var prev:=Vector3.INF
      for tick in range(49):
       v._weight=0. if gait in [0,3] else (0.45 if gait==5 else 1.)
       v._jump=1. if gait==3 else (.45 if gait==6 else 0.)
       v._landing=1. if gait==4 else (.55 if gait==5 else 0.)
       v._speed_weight=1. if gait in [2,4,6] else 0.
       v._phase=float(step)/12.
       v._action=kind
       v._action_age=float(tick)/48.*(.66 if kind==1 else .78)
       v._pose()
       var item:=v._carry._body as MeshInstance3D
       var box:AABB=v.global_transform.affine_inverse()*item.global_transform*item.get_aabb()
       var clash:=0.;var who:=""
       for part in bodies:
        var depth:float=maxf(0.,-separation(part,item))
        if depth>clash:clash=depth;who=part.name
       var hand:Vector3=v._hand_world(1)
       var gap:=hand.distance_to(v._carry.to_global(v._carry.grip()))
       var remote_palm:=v._carry._palms[0] as MeshInstance3D
       var cuff:Vector3=remote_palm.global_transform*v._carry._left_wrist
       palm_attachment=maxf(palm_attachment,cuff.distance_to(v._hand_world(0)))
       var idle:=v._gesture()<.01 or kind==0 or kind>=3
       if idle:
        if kind in [0,1] or (kind==2 and (tick<2 or tick>46)):
         free_left_min=minf(free_left_min,v._hand_world(0).distance_to(v._carry.to_global(v._carry.support())))
        var center:Vector3=v._carry.to_global(preload("res://gameplay/crew_hands.gd").BAIL_CENTER if key==1 else Vector3(-.029,.092,0.))
        var angle:=rad_to_deg((hand-center).angle_to(v._forearms[1].global_position-hand))
        idle_angle=maxf(idle_angle,angle);idle_max_y=maxf(idle_max_y,box.end.y)
       if prev.is_finite() and max_jump<prev.distance_to(v._carry.position):
        max_jump=prev.distance_to(v._carry.position);bad_phase=str([seat,key,kind,gait,step,tick,v._gesture(),prev,v._carry.position])
       if v._carry.two_hands():hand_support=maxf(hand_support,v._hand_world(0).distance_to(v._carry.to_global(v._carry.support())))
       prev=v._carry.position
       checks+=1;max_overlap=maxf(max_overlap,clash);wrist_gap=maxf(wrist_gap,gap)
       if clash>.005 or gap>.001:
        fails+=1
        if fails<=20:print("FAIL ",seat," k",key," action",kind," gait",gait," tick",tick," phase",step," overl ",clash," part ",who," box ",box," wrist ",gap)
 v.free();print("HANG phases ",checks," fails ",fails," max_clash ",max_overlap," max_wrist_m ",wrist_gap," idle_angle ",idle_angle," idle_top_y ",idle_max_y," max_step ",max_jump," largest_step ",bad_phase," contact_left ",hand_support," free_left_min ",free_left_min," palm_attachment ",palm_attachment);quit(0 if fails==0 and hand_support<.001 and max_jump<.09 and idle_max_y<.82 and idle_angle<50. and free_left_min>.20 and palm_attachment<.001 else 1)
