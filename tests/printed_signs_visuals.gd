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
  assert((mesh.material_override as ShaderMaterial).get_shader_parameter("coverage_map").get_width()<=512)
  count+=1
 assert(count==2)
 var crab := main.trade_island.get_node("CrabBureau/CrabBureauEnamel") as Label3D
 assert(crab.text.begins_with("КРАБОВАЯ ИНСПЕКЦИЯ") and crab.layers == 0)
 var crab_face := crab.get_node("PrintedEnamel") as MeshInstance3D
 assert(is_equal_approx(crab_face.mesh.get_aabb().size.x, 1.02))
 assert(is_equal_approx(crab_face.mesh.get_aabb().size.y, 0.51) and crab.rotation.x < 0.0)
 var crab_paint := crab_face.material_override as ShaderMaterial
 var crab_art := crab_paint.get_shader_parameter("ink_map") as Texture2D
 assert(crab_art.get_width() == 768 and crab_art.get_height() == 384)
 assert(crab_art.get_image().has_mipmaps())
 assert(not crab_paint.get_shader_parameter("letter_mask"))
 for tier in 10:
  stage.set_stall_level(tier)
  assert(is_instance_valid(banner))
 assert(main.trade_island.find_children("PrintedEnamel","MeshInstance3D",true,false).size()>30)
 print("PRINTED SIGNS PASS; tier 0..9; printed=", main.trade_island.find_children("PrintedEnamel","MeshInstance3D",true,false).size())
 main.session.close("")
 quit()
