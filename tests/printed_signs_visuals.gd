extends SceneTree

func _initialize() -> void:
 call_deferred("run")

func run() -> void:
 var main := load("res://Main.tscn").instantiate() as Node3D
 root.add_child(main)
 await process_frame
 main.lobby.create_requested.emit(0,1,28968)
 await process_frame
 assert(main.trade_active)
 var stage = main.trade_island.checkout_dressing
 var banner: MeshInstance3D=stage.get_node("PrintedCashierBanner")
 assert(banner.mesh.get_aabb().size.x > 1.8)
 var path = main.trade_island.find_child("StarterUplandFork",true,false)
 assert(path)
 var count := 0
 for marker in path.find_children("*","Label3D",true,false):
  var mesh=marker.get_node_or_null("PrintedEnamel") as MeshInstance3D
  assert(mesh and marker.layers==0 and mesh.mesh.get_aabb().size.z>0)
  assert((mesh.material_override as ShaderMaterial).get_shader_parameter("ink_map").get_width()<=512)
  count+=1
 assert(count==2)
 for tier in 10:
  stage.set_stall_level(tier)
  assert(is_instance_valid(banner))
 assert(main.trade_island.find_children("PrintedEnamel","MeshInstance3D",true,false).size()>30)
 print("PRINTED SIGNS PASS; tier 0..9; printed=", main.trade_island.find_children("PrintedEnamel","MeshInstance3D",true,false).size())
 main.session.close("")
 quit()
