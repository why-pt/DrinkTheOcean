extends SceneTree
const Vessel=preload("res://gameplay/trade_vessel.gd")
const Gear=preload("res://gameplay/remote_crew_gear.gd")
func _initialize()->void: go.call_deferred()
func tri(m:Mesh)->int:
 var count:=0
 for j in m.get_surface_count():
  var arr:=m.surface_get_arrays(j)
  var idx=arr[Mesh.ARRAY_INDEX]
  count+=(idx.size() if idx!=null and not idx.is_empty() else arr[Mesh.ARRAY_VERTEX].size())/3
 return count
func deep(n:Node3D,skip:Array)->int:
 if n in skip:return 0
 var count:=tri(n.mesh) if n is MeshInstance3D and n.mesh else 0
 for c in n.get_children():
  if c is Node3D:count+=deep(c,skip)
 return count
func go():
 var failures:=0
 for idx in range(13):
  var tier:=idx if idx<10 else 1
  var kit:=0 if idx<10 else idx-9
  var src:=Vessel.new()
  for n in [src.coconut,src.bucket,src.jerrycan,src.field_tank,src._hands]:src.add_child(n)
  var model:Node3D;var moving:Array=[]
  if kit>0:
   src._make_kit(kit);model=src._kit_models[kit];moving.append(src._kit_gauges[kit].bar)
   if kit==1:moving.append(src._kit_surface)
   if kit==3:moving.append(src._bladder_fill)
  elif tier>=4:
   src._make_advanced_tool(tier);model=src._advanced_tools[tier];moving.append(src._advanced_fills[tier])
  else:
   match tier:
    0:src._make_coconut();model=src.coconut;moving.append(src.coconut_water)
    1:src._make_bucket();model=src.bucket;moving.append(src.bucket_water)
    2:src._make_jerrycan();model=src.jerrycan;moving.append(src.jerrycan_fill)
    3:src._make_field_tank();model=src.field_tank;moving.append(src.field_tank_fill)
  var raw:=deep(model,moving)
  var batch:Dictionary=Gear._build(tier,kit)
  var actual:=tri(batch.body)
  print("BODY ",idx," raw ",raw," baked ",actual," surfaces ",batch.body.get_surface_count())
  if raw!=actual:failures+=1
  for i in moving.size():
   var m:=deep(moving[i],[]);var n:=tri(batch.moving[i].mesh)
   print("MOVING ",idx,"/",i," raw ",m," baked ",n)
   if m!=n:failures+=1
  src.free()
 print("TRIANGLE CONSERVATION failed ",failures);quit(failures)
