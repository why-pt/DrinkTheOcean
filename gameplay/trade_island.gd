extends Node3D
## Standalone presentation for the Efim trade prototype; never mutates Session.
const OpenMap = preload("res://gameplay/open_map.gd")
const SeaLevel = preload("res://economy/isle_sea_level.gd")
const OpenTerrain = preload("res://gameplay/open_terrain.gd")
const OpenTrails = preload("res://gameplay/open_trails.gd")
const FarWalks = preload("res://gameplay/far_walk_dressing.gd")
const OpenLandmarks = preload("res://gameplay/open_landmark_dressing.gd")
const OpenEventVisuals = preload("res://gameplay/open_event_visuals.gd")
const Balance = preload("res://economy/balance.gd")
const Surfaces = preload("res://gameplay/coast_surfaces.gd")
const Tidepool = preload("res://gameplay/coast_tidepool.gd")
const InlandTerraces = preload("res://gameplay/inland_terraces.gd")
const ROCK_FINISH = preload("res://gameplay/coast_surface_stone.gdshader")
const EastShoreReef = preload("res://gameplay/east_shore_reef_art.gd")
const HeadlandArt = preload("res://gameplay/harbor_headland_art.gd")
const Joinery = preload("res://gameplay/harbor_joinery.gd")
const HarborCanvas = preload("res://gameplay/harbor_canvas.gd")
const LighthousePlaster = preload("res://gameplay/lighthouse_plaster.gdshader")
const WorkshopFinish = preload("res://gameplay/workshop_prop_finish.gdshader")
const RopeFinish = preload("res://gameplay/rope_finish.gdshader")
const TankMetal = preload("res://gameplay/coast_metal_next.gdshader")
const CoastShrubs = preload("res://gameplay/coast_shrubs.gd")
const DunePlants = preload("res://gameplay/coast_dune_plants.gd")
const TerrainProps = preload("res://gameplay/coast_terrain_props.gd")
const Water = preload("res://gameplay/coast_water.gdshader")
const Tourist = preload("res://gameplay/trade_tourist.gd")
const Gait = preload("res://gameplay/buyer_gait.gd")
const BuyerWalk = preload("res://gameplay/buyer_walk_route.gd")
const LightProfile = preload("res://gameplay/coast_light_profile.gd")
const CheckoutDressing = preload("res://gameplay/checkout_dressing.gd")
const MarketPipeArt = preload("res://gameplay/market_pipe_art.gd")
const MarketCourtyardArt = preload("res://gameplay/market_courtyard_art.gd")
const MarketPromoArt = preload("res://gameplay/market_promo_art.gd")
const Northland = preload("res://gameplay/northland_dressing.gd")
const NorthBiomes = preload("res://gameplay/north_biomes.gd")
const IsleTrails = preload("res://gameplay/isle_trails.gd")
const WestRing = preload("res://gameplay/isle_west_ring.gd")
const RouteBoard = preload("res://gameplay/northland_route_board.gd")
const IsleWayfinding = preload("res://gameplay/isle_wayfinding.gd")
const IsleWaymarks = preload("res://gameplay/isle_waymarks.gd")
const IsleFarBay = preload("res://gameplay/isle_far_bay.gd")
const IsleTrailCart = preload("res://gameplay/isle_trail_cart.gd")
const IsleDuneOutpost = preload("res://gameplay/isle_dune_outpost.gd")
const IsleOldQuarry = preload("res://gameplay/isle_old_quarry.gd")
const IsleGrassCover = preload("res://gameplay/isle_grass_cover.gd")
const VillageStop = preload("res://gameplay/village_stop.gd")
const MainlandLots = preload("res://gameplay/mainland_plot_dressing.gd")
const IsleGrassObjects = preload("res://gameplay/isle_grass_objects.gd")
const IsleDenseGrass = preload("res://gameplay/isle_dense_grass.gd")
const IsleTourismShore = preload("res://gameplay/isle_tourism_shore.gd")
const HarborArrivalArt = preload("res://gameplay/harbor_arrival_art.gd")
const IsleTourismCabins = preload("res://gameplay/isle_tourism_cabins.gd")
const IslePromoLaptop = preload("res://gameplay/isle_promo_laptop.gd")
const ResortWorks = preload("res://gameplay/isle_resort_works.gd")
const OddOrderArt = preload("res://gameplay/isle_odd_order_art.gd")
const AttractionArt = preload("res://gameplay/isle_attraction_art.gd")
const ResidentWalkers = preload("res://gameplay/isle_resident_walkers.gd")
const SouthTerraceArt = preload("res://gameplay/south_terrace_art.gd")
const FerryPassengers = preload("res://gameplay/isle_ferry_passengers.gd")
const SpicyFoodArt = preload("res://gameplay/isle_spicy_food_art.gd")
const ActivityArt = preload("res://gameplay/island_activity_art.gd")
const Growth = preload("res://economy/market_growth.gd")
const TankDressing = preload("res://gameplay/tank_dressing.gd")
const TradeRules = preload("res://economy/trade_rules.gd")
const CoastLandmarks = preload("res://gameplay/coast_landmarks.gd")
const WorkshopDressing = preload("res://gameplay/workshop_dressing.gd")
const OceanGoalBoard = preload("res://gameplay/ocean_goal_board.gd")
const LightPath = preload("res://gameplay/lighthouse_path_dressing.gd")
const ScientistProp = preload("res://gameplay/scientist_counter_prop.gd")
const ShoreCrabs = preload("res://gameplay/shore_crabs.gd")
const CoastGulls = preload("res://gameplay/coast_gulls.gd")
const SeaFaunaMotion = preload("res://gameplay/sea_fauna_motion.gd")
const SeaDepth = preload("res://gameplay/sea_depth_markers.gd")
const ShoalRay = preload("res://gameplay/coast_ray.gd")
const CoastFish = preload("res://gameplay/coast_fish.gd")
const CoastClouds = preload("res://gameplay/coast_clouds.gd")
const PalmSites = preload("res://gameplay/coast_palm_layout.gd")
const CoastPalms = preload("res://gameplay/coast_palms.gd")
const CoastWayfinding = preload("res://gameplay/coast_wayfinding.gd")
const ShoreIntakeWaymark = preload("res://gameplay/shore_intake_waymark.gd")
const DockDetails = preload("res://gameplay/coast_dock_details.gd")
const DockPosts = preload("res://gameplay/coast_dock_posts.gdshader")
const CoastSkiff = preload("res://gameplay/coast_skiff.gd")
const WorkbenchProps = preload("res://gameplay/coast_workbench_props.gd")
const LighthouseRocks = preload("res://gameplay/coast_lighthouse_rocks.gd")
const ShoreReveals = preload("res://gameplay/shore_reveals.gd")
const QUEUE_SIZE := 3
const TradeBase = Balance.TradeBase
const BUYER_WALK_SPEED := BuyerWalk.SPEED
const BUYER_GAME_SCALE := 0.80
const QUEUE_FACING := TradeBase.QUEUE_FACING
const CHECKOUT_ACK_SECONDS := 0.30
const BUYER_ENTRY_CLEARANCE := 0.72
var finished_timber := {}
var sea: MeshInstance3D
var sea_material := ShaderMaterial.new()
var reef_finish := ShaderMaterial.new()
var post_material := ShaderMaterial.new()
var beach_environment := Environment.new()
var day_clouds := CoastClouds.new()
var coast_landmarks := CoastLandmarks.new()
var tank_water: MeshInstance3D
var visitors: Node3D
var queue_anchor: Vector3
var tourism_port_level := 0
var tourism_cabins_rank := 0
var tourism_shore: Node3D
var harbor_arrival: Node3D
var mainland_lot_layer: Node3D
var tourism_cabins: Node3D
var promo_laptop: Node3D
var resort_works: Node3D
var checkout_dressing := CheckoutDressing.new()
var pipeline := MarketPipeArt.new()
var tank_dressing := TankDressing.new()
var workshop_dressing := WorkshopDressing.new()
var _last_harbor_transactions: Dictionary = {}
var market_courtyard: Node3D
var market_promo: Node3D
var isle_activity_art := ActivityArt.new()
var odd_order_art: Node3D
var attraction_art: Node3D
var resident_walkers: Node3D
var ferry_passengers: Node3D
var _ferry_handled: Dictionary = {}
var _resident_handoffs: Dictionary = {}
var _resident_market_orders: Dictionary = {}
var spicy_food_art: Node3D
var ocean_goal_board := OceanGoalBoard.new()
var south_terrace: Node3D
var scientist_prop := ScientistProp.new()
var fish := CoastFish.new()
var ray := ShoalRay.new()
var sea_motion := SeaFaunaMotion.new()
var sea_depth := SeaDepth.new()
var school_id := 0
var ray_id := 0
var palms := CoastPalms.new()
var wet_bank: ShaderMaterial
var skiff := CoastSkiff.new()
var tidepool := Tidepool.new()
var open_event := OpenEventVisuals.new()
var shore_reveals := ShoreReveals.new()
var last_intro := true
var last_visible := QUEUE_SIZE
var last_served := -1
var waiting := {}
var walking_in := {}
var walking_out := {}
var gift_ticket := -1
var offer_guest: Node3D
const GIFT_WAIT_SPOT := Vector3(0.47, 0.0, 0.28)

func _ready() -> void:
	_prepare_beach_environment()
	LightProfile.configure(beach_environment)
	wet_bank = Surfaces.sand(true).duplicate() as ShaderMaterial
	# Colour an unbroken grass layer on the terrain; draw only the nearby
	# blade clumps. Both read the very same world drainage/trail mask.
	var grass_layout: Image = IsleGrassCover.build()
	if not grass_layout.has_mipmaps():
		grass_layout.generate_mipmaps()
	wet_bank.set_shader_parameter("grass_coverage", ImageTexture.create_from_image(grass_layout))
	wet_bank.set_shader_parameter("grass_min", IsleGrassCover.MIN)
	wet_bank.set_shader_parameter("grass_max", IsleGrassCover.MAX)
	wet_bank.set_shader_parameter("grass_enabled", 1.0)

	var board := Surfaces.wood()
	# Preserve the legacy tide anchor: every coast prop reads sea.position.y + SeaLevel.SHEET_LIFT.
	var water_sheet := PlaneMesh.new()
	water_sheet.size = Vector2(24576.0, 24576.0)
	water_sheet.subdivide_width = 0
	water_sheet.subdivide_depth = 0
	water_sheet.center_offset = Vector3(0.0, SeaLevel.SHEET_LIFT, 0.0)
	sea = _mesh(self, Vector3(0, SeaLevel.FULL_SURFACE - SeaLevel.SHEET_LIFT, 0), water_sheet, sea_material)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea_material.set_shader_parameter("terrain_distance", OpenMap.coast_texture())
	sea_material.set_shader_parameter("terrain_min", OpenMap.VIEW_MIN)
	sea_material.set_shader_parameter("terrain_max", OpenMap.VIEW_MAX)
	var terrain := OpenTerrain.new()
	add_child(terrain)
	terrain.build(wet_bank)
	var trails := OpenTrails.new()
	var height_at := func(at: Vector2) -> float: return OpenMap.ground_y(at)
	trails.height_at = height_at
	add_child(trails)
	FarWalks.populate(self,trails)
	add_child(Northland.new())
	var northern_plants := NorthBiomes.new()
	# Keep authored sightlines and approach space clear of new vegetation.
	northern_plants.activity_exclusions = IsleGrassCover.DEFAULT_SITES
	add_child(northern_plants)
	IsleGrassObjects.populate(self, grass_layout, height_at)
	mainland_lot_layer = MainlandLots.populate(self)
	VillageStop.populate(self, height_at)
	south_terrace = SouthTerraceArt.populate(self)
	IsleDenseGrass.populate(self, grass_layout)
	tourism_shore = IsleTourismShore.populate(self, height_at)
	harbor_arrival = HarborArrivalArt.populate(self)
	tourism_cabins = IsleTourismCabins.populate(self, height_at)
	promo_laptop = IslePromoLaptop.populate(self, height_at)
	resort_works = ResortWorks.populate(self, height_at)
	IsleTrails.populate(self, height_at)
	WestRing.populate(self)
	IsleWayfinding.populate(self, height_at)
	RouteBoard.populate(self)
	IsleWaymarks.populate(self, height_at)
	IsleFarBay.populate(self, height_at)
	IsleTrailCart.populate(self, height_at)
	IsleDuneOutpost.populate(self, height_at)
	IsleOldQuarry.populate(self, height_at)
	add_child(isle_activity_art)
	odd_order_art = OddOrderArt.populate(self, height_at)
	attraction_art = AttractionArt.populate(self, height_at)
	resident_walkers = ResidentWalkers.populate(self)
	ferry_passengers = FerryPassengers.populate(self)
	spicy_food_art = SpicyFoodArt.populate(self, height_at)
	_build_inland_guide()
	var outer := OpenLandmarks.new()
	add_child(outer)
	outer.build(func(at: Vector2) -> float: return OpenMap.ground_y(at))
	add_child(open_event)
	post_material.shader = DockPosts
	post_material.set_shader_parameter("tide", sea.global_position.y + SeaLevel.SHEET_LIFT)
	_build_pier(board)
	add_child(DockDetails.new())
	var bench := TradeBase.WORKSHOP_FRAME
	# WorkshopDressing builds the complete maintenance pavilion and bench.
	_build_tank(TankDressing.site())
	checkout_dressing.position.y = OpenMap.ground_y(TradeBase.CHECKOUT_FRAME)
	add_child(checkout_dressing)
	add_child(pipeline)
	var routes := []
	for route in Growth.ROUTES:
		var points := PackedVector3Array()
		for at: Vector2 in route:
			points.append(Vector3(at.x, OpenMap.ground_y(at) + 0.16, at.y))
		routes.append(points)
	pipeline.configure_routes(routes)
	add_child(tank_dressing)
	add_child(workshop_dressing)
	market_courtyard = MarketCourtyardArt.populate(self, height_at)
	market_promo = MarketPromoArt.populate(self, height_at)
	var tools := WorkbenchProps.new()
	tools.position = Vector3(TradeBase.WORKSHOP.x + 0.035, OpenMap.ground_y(bench) + 0.818, TradeBase.WORKSHOP.y + 0.538)
	add_child(tools)
	add_child(LightPath.new())
	add_child(scientist_prop)
	scientist_prop.position = Vector3(TradeBase.REGISTER.x + 0.98, checkout_dressing.position.y + 0.818, TradeBase.REGISTER.y - 0.44)
	add_child(ocean_goal_board)
	add_child(coast_landmarks)
	add_child(shore_reveals)
	add_child(tidepool)
	tidepool.set_water_surface_y(sea.position.y + SeaLevel.SHEET_LIFT)
	var shore_crabs := ShoreCrabs.new()
	add_child(shore_crabs)
	shore_crabs.position.x = 0.53
	add_child(CoastGulls.new())
	add_child(fish)
	add_child(ray)
	fish.external_motion = true
	ray.external_motion = true
	sea_motion.configure(func(at: Vector2) -> float: return OpenMap.ground_y(at), sea.position.y + SeaLevel.SHEET_LIFT)
	school_id = sea_motion.add_school(Vector2(-0.1, -5.7), fish.COUNT, 45)
	ray_id = sea_motion.add_ray(Vector2(-2.51, -5.76), 72)
	sea_depth.height_at = func(at: Vector2) -> float: return OpenMap.ground_y(at)
	sea_depth.coast_distance = func(at: Vector2) -> float: return OpenMap.coast_distance(at)
	add_child(sea_depth)
	sea_depth.set_water_surface_y(sea.position.y + SeaLevel.SHEET_LIFT)
	_build_crab_bureau()
	add_child(day_clouds)
	add_child(CoastWayfinding.new())
	add_child(ShoreIntakeWaymark.new())
	add_child(preload("res://gameplay/trade_junction_waymark.gd").new())
	add_child(palms)
	_build_lighthouse(Vector3(OpenMap.LIGHTHOUSE.x, OpenMap.ground_y(OpenMap.LIGHTHOUSE), OpenMap.LIGHTHOUSE.y))
	var headland := HeadlandArt.new()
	headland.height_at = func(at: Vector2) -> float: return OpenMap.ground_y(at)
	add_child(headland)
	var terraces := InlandTerraces.new()
	terraces.height_at = func(at: Vector2) -> float: return OpenMap.ground_y(at)
	add_child(terraces)
	var reef := EastShoreReef.new()
	reef_finish.shader = ROCK_FINISH
	reef_finish.set_shader_parameter("vertex_tint", true)
	reef_finish.set_shader_parameter("coastal_finish", true)
	reef_finish.set_shader_parameter("water_surface_y", sea.global_position.y + SeaLevel.SHEET_LIFT)
	reef.set_stone_material(reef_finish)
	add_child(reef)
	reef.build(func(at: Vector2) -> float: return OpenMap.ground_y(at),
		func(at: Vector2) -> float: return OpenMap.coast_distance(at))
	skiff.position = Vector3(5.1, -0.19, -5.05)
	add_child(skiff)
	skiff.set_water_surface_y(sea.position.y + SeaLevel.SHEET_LIFT)
	_dress_landscape(board)
	_dress_exterior()
	visitors = Node3D.new()
	add_child(visitors)
	queue_anchor = Vector3(TradeBase.QUEUE_HEAD.x, 0.0, TradeBase.QUEUE_HEAD.y)
	visitors.position = queue_anchor

func update_state(remaining: int, total: int, units: int, capacity: int, served: int, intro_enabled := true, completed_ml := 0, visible_count := QUEUE_SIZE, local_tide := 0.0, walking_market := false, shared_surface_y := NAN) -> void:
	if not is_instance_valid(sea):
		return
	var surface := shared_surface_y if is_finite(shared_surface_y) else SeaLevel.legacy_preview_surface_y(remaining,total,local_tide)
	sea.position.y = surface - SeaLevel.SHEET_LIFT
	sea_material.set_shader_parameter("tide", sea.position.y)
	var global_surface := sea.global_position.y + SeaLevel.SHEET_LIFT
	tourism_shore.call(&"set_water_height",surface)
	post_material.set_shader_parameter("tide", global_surface)
	sea_motion.set_water_height(surface)
	sea_depth.set_water_surface_y(surface)
	reef_finish.set_shader_parameter("water_surface_y", global_surface)
	wet_bank.set_shader_parameter("water_surface_y", surface)
	tidepool.set_water_surface_y(surface)
	skiff.set_water_surface_y(surface)
	shore_reveals.update_reveal(completed_ml, total)
	var ratio := clampf(float(units) / maxf(capacity, 1.0), 0.0, 1.0)
	tank_water.visible = units > 0
	tank_water.scale.y = maxf(ratio, 0.001)
	tank_water.position.y = tank_dressing.position.y + 0.265 + 0.465 * ratio
	tank_dressing.update_fill(units, capacity)
	if served != last_served or intro_enabled != last_intro or visible_count != last_visible:
		if intro_enabled != last_intro:
			for old_model in waiting.values():
				visitors.remove_child(old_model)
				old_model.queue_free()
			waiting.clear()
			walking_in.clear()
			last_served = -1
		last_intro = intro_enabled
		_update_queue(served, clampi(visible_count, 0, QUEUE_SIZE), walking_market)

func update_scientist_prop(active: bool) -> void:
	scientist_prop.set_active(active)

func update_ocean_progress_label(text: String) -> void:
	ocean_goal_board.update_measurement_label(text)

func update_isle_activities(surveyed: int, delivered: int, active: bool) -> void:
	isle_activity_art.update_state(surveyed, delivered, active)

func update_tourism(state: Dictionary, ad_level: int) -> void:
	tourism_port_level = int(state.port)
	tourism_cabins_rank = int(state.cabins)
	var beach_rank := int(state.beach)
	tourism_shore.call(&"set_levels",tourism_port_level,beach_rank)
	harbor_arrival.call(&"set_port_rank",tourism_port_level)
	south_terrace.call(&"set_level",beach_rank)
	resident_walkers.call(&"set_south_rest_rank",beach_rank)
	tourism_cabins.call(&"set_level",int(state.cabins))
	promo_laptop.call(&"set_ad_level",ad_level)

func update_resort(state: Dictionary) -> void:
	resort_works.call(&"set_levels", int(state.roads), int(state.power), int(state.services))

func update_odd_orders(state: Dictionary, remaining: int) -> void:
	odd_order_art.call(&"set_state", int(state.bulk_ml), bool(state.timed_done), remaining)

func update_inhabitants(places: Dictionary, styles: Array, ship: int, voyage: int, food: int) -> void:
	attraction_art.call(&"set_levels",places)
	resident_walkers.call(&"set_population",styles,places,tourism_cabins_rank,_resident_handoffs)
	for index in _resident_handoffs.keys():
		if int(index) < styles.size():
			_resident_handoffs.erase(index)
	tourism_shore.call(&"set_resident_ferry",ship,voyage)
	spicy_food_art.call(&"set_level",food)

func update_resident_market(tracks: Dictionary, tickets: Dictionary) -> void:
	_resident_market_orders = tickets.duplicate(false)
	resident_walkers.set_market_tracks(tracks)

func resident_market_point(id: int) -> Vector2:
	return resident_walkers.resident_world_point(id)

func update_ferry_snapshot(state: Dictionary, settled: Array) -> void:
	tourism_shore.set_ferry_cycle(state)
	for entry in settled:
		var id := int(entry.ticket)
		if _ferry_handled.has(id):
			continue
		_ferry_handled[id] = true
		_resident_handoffs[int(entry.resident)] = ferry_passengers.release_pose(id)
	ferry_passengers.update_cycle(state, tourism_shore.ferry_art())

func reset_ferry_scene() -> void:
	_ferry_handled.clear()
	_resident_handoffs.clear()
	_resident_market_orders.clear()
	if is_instance_valid(resident_walkers):
		resident_walkers.set_market_tracks({})
	if is_instance_valid(ferry_passengers):
		ferry_passengers.clear()

func update_market(state: Dictionary) -> void:
	checkout_dressing.set_stall_level(int(state.stall))
	market_courtyard.call(&"set_level", int(state.stall))
	market_promo.call(&"set_level", int(state.ad))
	pipeline.update_route(int(state.route), int(state.built), int(state.filter), int(state.pressure))

func observe_harbor_transactions(till: int, wallet: int, served: int, tank: int) -> void:
	var previous := _last_harbor_transactions
	_last_harbor_transactions = {"till": till, "wallet": wallet, "served": served, "tank": tank}
	var sale := not previous.is_empty() and served > int(previous.served)
	var collect := not previous.is_empty() and till < int(previous.till) and wallet > int(previous.wallet)
	checkout_dressing.update_till_art(till, sale, collect)
	if not previous.is_empty() and tank > int(previous.tank):
		tank_dressing.play_fill_accepted()

func set_harbor_work_surface(place: StringName) -> void:
	if is_instance_valid(promo_laptop):
		promo_laptop.call(&"set_interaction_active", place == &"laptop")
	workshop_dressing.set_interaction_active(place == &"workshop")

func reset_harbor_transactions() -> void:
	_last_harbor_transactions.clear()
	checkout_dressing.reset_interaction_motion()
	tank_dressing.reset_interaction_motion()
	pipeline.reset_interaction_motion()
	set_harbor_work_surface(&"")

func update_plot_lots(stages: Array, survey_mask: int) -> void:
	if is_instance_valid(mainland_lot_layer):
		mainland_lot_layer.call(&"set_plot_state", stages, survey_mask)

func update_equipment_levels(tank_level: int, register_level: int) -> void:
	tank_dressing.set_level(tank_level)
	checkout_dressing.set_register_level(register_level)

# Simulation remains in Session. Sample authority-derived display values only.
func observe_market_buffer(ready_ml: int, served: int) -> void:
	pipeline.update_flow(ready_ml, served)

func reset_market_buffer_observation() -> void:
	pipeline.reset_flow_observation()

func update_checkout(order_name: String, volume_text: String, till_text: String, at_capacity: bool) -> void:
	checkout_dressing.update_display(order_name, volume_text, till_text, at_capacity)

func update_gift_prompt(visible_offer: bool) -> void:
	checkout_dressing.update_event_prompt("Подарок · G" if visible_offer else "")

func update_photo_status(active: bool, participants: int) -> void:
	checkout_dressing.set_photo_markers(active)
	if active:
		checkout_dressing.update_event_prompt("В кадр · R" if participants == 0 else "В кадре %d/2" % participants)

func tourist_photo_flash_position() -> Vector3:
	if is_instance_valid(offer_guest):
		return offer_guest.to_global(Vector3(0, 0.97, 0.50))
	return checkout_world_point(Vector3(0.55, 1.24, 0.37))

func checkout_world_point(offset: Vector3) -> Vector3:
	return to_global(Vector3(TradeBase.REGISTER.x, checkout_dressing.position.y, TradeBase.REGISTER.y) + offset)

# Per-actor visual state, never authoritative ticket or save state. Earlier builds
# used a numeric exit timer. Never send an unchecked legacy/missing route into
# packed-array accessors; a broken visual must not interrupt a settled sale.
static func _valid_buyer_plan(record: Variant) -> bool:
	if not record is Dictionary:
		return false
	var points: Variant = record.get("route")
	var cursor: Variant = record.get("index")
	if not points is PackedVector2Array or not cursor is int:
		return false
	var route: PackedVector2Array = points
	return not route.is_empty() and cursor >= 0 and cursor <= route.size()

func _buyer_departure(ack := 0.0) -> Dictionary:
	return {"route": BuyerWalk.to_local(BuyerWalk.departure(), _queue_origin()), "index": 0, "ack_left": ack}

func set_event_guest(order_id: int, kind: int) -> void:
	if order_id == gift_ticket:
		return
	if is_instance_valid(offer_guest):
		walking_out[offer_guest] = _buyer_departure()
		offer_guest = null
	gift_ticket = order_id
	if order_id >= 0 and not waiting.has(order_id) and not _resident_market_orders.has(order_id):
		# A just-connected guest can enter after the host has already sold the water.
		offer_guest = Tourist.make(0 if kind == 1 else 8)
		offer_guest.name = "EventGuest_%d" % order_id
		offer_guest.scale = Vector3.ONE * BUYER_GAME_SCALE
		visitors.add_child(offer_guest)
		_place_buyer(offer_guest, Vector2(GIFT_WAIT_SPOT.x, GIFT_WAIT_SPOT.z))
		offer_guest.rotation.y = QUEUE_FACING

func _update_queue(served: int, amount: int, walking_market: bool) -> void:
	var advancing := last_served >= 0 and served == last_served + 1 and visible
	var continuous := last_served >= 0 and (served == last_served or advancing) and visible
	if not continuous:
		for old_model in walking_out:
			visitors.remove_child(old_model)
			old_model.queue_free()
		walking_out.clear()
		walking_in.clear()
	for ticket in waiting.keys():
		if _resident_market_orders.has(ticket):
			var duplicate: Node3D = waiting[ticket]
			waiting.erase(ticket)
			walking_in.erase(ticket)
			duplicate.hide()
			duplicate.queue_free()
			continue
		if ticket >= served and ticket < served + amount:
			if not continuous:
				_place_buyer(waiting[ticket], _queue_slot(ticket - served))
				waiting[ticket].show()
			continue
		var guest: Node3D = waiting[ticket]
		waiting.erase(ticket)
		walking_in.erase(ticket)
		if ticket == gift_ticket:
			offer_guest = guest
			guest.show()
		elif advancing and ticket == last_served and guest.visible:
			# Only an actual service at the physical head gets this tiny beat.
			# Fast/late snapshots must not stop a still-approaching customer.
			var at_head := _buyer_position(guest).distance_to(_queue_slot(0)) < .42
			walking_out[guest] = _buyer_departure(CHECKOUT_ACK_SECONDS if at_head else 0.0)
		else:
			visitors.remove_child(guest)
			guest.queue_free()
	for i in amount:
		var ticket := served + i
		if waiting.has(ticket) or _resident_market_orders.has(ticket):
			continue
		var style := TradeRules.buyer_index(ticket, last_intro)
		var model := Tourist.make(style)
		model.scale = Vector3.ONE * BUYER_GAME_SCALE
		model.name = "Tourist_%d" % ticket
		model.set_meta("queue_ticket", ticket)
		visitors.add_child(model)
		if continuous and (i > 0 or walking_market or tourism_port_level > 0):
			var route := BuyerWalk.harbor_entrance() if tourism_port_level > 0 else BuyerWalk.entrance(ticket, walking_market)
			var points := BuyerWalk.to_local(route, _queue_origin())
			_place_buyer(model, points[0])
			# Closely spaced sales can request the same path mouth. Don't
			# show two bodies on the same spot before either stride starts.
			model.hide()
			walking_in[ticket] = {"route": points, "index": 1, "pending": true}
		else:
			_place_buyer(model, _queue_slot(i))
		model.rotation.y = QUEUE_FACING
		waiting[ticket] = model
	last_served = served
	last_visible = amount

func _queue_origin() -> Vector2:
	return Vector2(queue_anchor.x, queue_anchor.z)

func _queue_slot(index: int) -> Vector2:
	return TradeBase.queue_slot(index) - _queue_origin()

func _buyer_position(model: Node3D) -> Vector2:
	return Vector2(model.position.x, model.position.z)

func _buyer_floor(at: Vector2) -> float:
	return OpenMap.foot_y(at + _queue_origin()) - queue_anchor.y

func _place_buyer(model: Node3D, at: Vector2) -> void:
	model.position = Vector3(at.x, _buyer_floor(at), at.y)

func _buyer_entry_clear(model: Node3D) -> bool:
	var start := _buyer_position(model)
	for other: Node3D in waiting.values():
		if other != model and other.visible and start.distance_to(_buyer_position(other)) < BUYER_ENTRY_CLEARANCE:
			return false
	return true

func _pose_walking_buyer(model: Node3D, from: Vector2, at: Vector2, delta: float) -> void:
	var motion := at - from
	var moving := motion.length_squared() > 0.00000001
	var angle := atan2(motion.x, motion.y) if moving else QUEUE_FACING
	var turn := absf(angle_difference(model.rotation.y,angle))
	var response := lerpf(14.0,26.0,smoothstep(.55,1.65,turn)) if moving else 14.0
	model.rotation.y = lerp_angle(model.rotation.y,angle,1.0-exp(-response*delta))
	_place_buyer(model, at)
	Gait.update(model, motion, delta, _buyer_floor)

func _process(delta: float) -> void:
	if not visible:
		return
	sea_motion.advance(delta)
	for i in fish.COUNT:
		fish.apply_motion(i, sea_motion.sample(school_id + i))
	ray.apply_motion(sea_motion.sample(ray_id))
	if is_instance_valid(offer_guest):
		var from := _buyer_position(offer_guest)
		var at := from.move_toward(Vector2(GIFT_WAIT_SPOT.x, GIFT_WAIT_SPOT.z), delta * 1.45)
		_pose_walking_buyer(offer_guest, from, at, delta)
	var service_occupied := false
	for record: Variant in walking_out.values():
		if record is Dictionary and record.get("ack_left") is float and record.ack_left > 0.0:
			service_occupied = true
			break
	for ticket in waiting:
		var model: Node3D = waiting[ticket]
		var from := _buyer_position(model)
		var at := from
		var budget := delta * BUYER_WALK_SPEED
		if walking_in.has(ticket):
			var raw: Variant = walking_in[ticket]
			if not _valid_buyer_plan(raw):
				# Keep the real queued actor and ticket; only its optional entrance was lost.
				walking_in.erase(ticket)
				_place_buyer(model, _queue_slot(ticket - last_served))
				model.show()
				continue
			var entry: Dictionary = raw
			if bool(entry.get("pending",false)):
				if not _buyer_entry_clear(model):
					continue
				entry.pending = false
				model.show()
			var route: PackedVector2Array = entry.route
			var step := BuyerWalk.step(at, route, entry.index, budget)
			at = step.point
			entry.index = step.index
			budget = step.remaining
			if entry.index >= route.size():
				walking_in.erase(ticket)
		if not walking_in.has(ticket) and not service_occupied:
			at = at.move_toward(_queue_slot(ticket - last_served), budget)
		_pose_walking_buyer(model, from, at, delta)
	for model in walking_out.keys():
		var raw: Variant = walking_out[model]
		if not _valid_buyer_plan(raw):
			# Rebuild only this cosmetic exit. Do not retry the sale or spawn a second model.
			raw = _buyer_departure()
			walking_out[model] = raw
		var leave: Dictionary = raw
		var remaining := float(leave.ack_left) if leave.get("ack_left") is float else 0.0
		if remaining > 0.0:
			remaining = maxf(0.0,remaining-delta)
			leave.ack_left = remaining
			var gesture := sin(PI*(1.0-remaining/CHECKOUT_ACK_SECONDS))
			Gait.update(model,Vector2.ZERO,delta,_buyer_floor,gesture)
			continue
		var route: PackedVector2Array = leave.route
		var from := _buyer_position(model)
		var step := BuyerWalk.step(from, route, leave.index, delta * BUYER_WALK_SPEED)
		if step.index >= route.size():
			walking_out.erase(model)
			visitors.remove_child(model)
			model.queue_free()
		else:
			leave.index = step.index
			_pose_walking_buyer(model, from, step.point, delta)

func _prepare_beach_environment() -> void:
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#38a1de")
	sky_material.sky_horizon_color = Color("#cedfea")
	sky_material.ground_bottom_color = Color("#72b1c6")
	sky_material.ground_horizon_color = Color("#c4dbe8")
	sky.sky_material = sky_material
	beach_environment.background_mode = Environment.BG_SKY
	beach_environment.sky = sky
	beach_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	beach_environment.ambient_light_color = Color("#c8dff8")
	beach_environment.ambient_light_energy = 0.31
	sea_material.shader = Water

func update_sun(direction: Vector3) -> void:
	sea_material.set_shader_parameter("harbor_sun_direction", direction.normalized())

func update_open_event(snapshot: Dictionary, observer: Vector2) -> void:
	if snapshot.is_empty():
		open_event.hide_event()
	else:
		var at: Vector2 = snapshot.xz
		open_event.show_event(int(snapshot.kind), at, OpenMap.ground_y(at))
		open_event.set_observer(observer)

func _build_inland_guide() -> void:
	var point := Vector2(2.94, 2.95)
	var origin := Vector3(point.x, OpenMap.ground_y(point), point.y)
	var wood := Surfaces.wood()
	_box(self, Vector3(0.055, 1.21, 0.055), origin + Vector3(0.0,0.605,0.0), wood)
	for i in 2:
		var y := 1.19 - i * 0.18
		var board := _material(Color("#486858") if i == 0 else Color("#385d66"))
		_box(self, Vector3(0.72, 0.135, 0.062), origin + Vector3(0.02,y,0.0), board)
		var writing := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
		writing.text = "↑ ХОЛМ" if i == 0 else "→ БУХТА"
		writing.position = origin + Vector3(0.02,y,-0.035)
		writing.rotation.y = PI
		writing.modulate = Color("#fff1d2")
		writing.font_size = 27
		writing.pixel_size = 0.0026
		writing.outline_size = 0
		add_child(writing)

func _dress_exterior() -> void:
	## East-cove palms stand inland of the full cabin and porch footprints.
	for i in PalmSites.COAST.size():
		var at: Vector2 = PalmSites.COAST[i]
		palms.add_palm(Vector3(at.x, OpenMap.ground_y(at), at.y), 701 + i * 41)
	var rock := _material(Color("#8d7b69"))
	for at: Vector2 in [Vector2(-16.1, -3.2), Vector2(-15.9, 1.7), Vector2(-8.1, 11.6),
			Vector2(13.3, 7.9), Vector2(14.8, 3.9), Vector2(8.7, 11.7)]:
		var boulder := _ball(self, Vector3(at.x, OpenMap.ground_y(at) + 0.13, at.y), 0.48, rock)
		boulder.scale = Vector3(1.43, 0.58, 0.88)
		boulder.rotation.y = at.x * 0.28

func _beam(from: Vector3, to: Vector3, width: float, thickness: float, mat: Material) -> void:
	var axis := to - from
	var node := _box(self, Vector3(axis.length(), thickness, width), (from + to) * 0.5, mat)
	node.basis = Basis.looking_at(axis.normalized(), Vector3.FORWARD) * Basis(Vector3.UP, PI * 0.5) if absf(axis.normalized().y) > 0.92 else Basis.looking_at(axis.normalized()) * Basis(Vector3.UP, PI * 0.5)

func _joined_box(size: Vector3, at: Vector3, material: Material, bevel: float = 0.012) -> MeshInstance3D:
	var display := MeshInstance3D.new()
	display.mesh = Joinery.make(size, bevel)
	display.material_override = _piece_finish(material, size)
	display.position = at
	add_child(display)
	return display

func _piece_finish(material: Material, size: Vector3) -> Material:
	if not material is ShaderMaterial:
		return material
	var key := [material, size]
	if not finished_timber.has(key):
		var finish := material.duplicate() as ShaderMaterial
		finish.set_shader_parameter("half_size", size * 0.5)
		finished_timber[key] = finish
	return finished_timber[key]

func _joined_beam(start: Vector3, end: Vector3, width: float, thickness: float, material: Material) -> void:
	var vector := end - start
	var display := _joined_box(Vector3(vector.length(), thickness, width), (start + end) / 2.0, material)
	var up := Vector3.FORWARD if absf(vector.normalized().y) > 0.92 else Vector3.UP
	display.basis = Basis.looking_at(vector.normalized(), up) * Basis(Vector3.UP, PI * 0.5)

func _build_pier(board: Material) -> void:
	var steel := _material(Color("#53636a"), 0.62, 0.56)
	var rope := ShaderMaterial.new()
	rope.shader = RopeFinish
	var bindings := rope.duplicate() as ShaderMaterial
	bindings.set_shader_parameter("wrap_band", true)
	var nail := CylinderMesh.new()
	nail.radial_segments = 8
	nail.rings = 0
	nail.height = 0.007
	nail.top_radius = 0.014
	nail.bottom_radius = 0.014
	var nails := MultiMesh.new()
	nails.transform_format = MultiMesh.TRANSFORM_3D
	nails.mesh = nail
	nails.instance_count = 44
	for i in 22:
		var z := -3.08 - float(i) * 0.168
		var variation := sin(float(i) * 5.29)
		var plank := _joined_box(Vector3(1.09 + absf(variation) * 0.06, 0.095, 0.157), Vector3(3.92 + variation * 0.014, 0.103, z), board, 0.006)
		plank.rotation.y = variation * 0.018
		nails.set_instance_transform(i * 2, Transform3D(Basis.IDENTITY, Vector3(3.51, 0.153, z)))
		nails.set_instance_transform(i * 2 + 1, Transform3D(Basis.IDENTITY, Vector3(4.33, 0.153, z)))
	var nail_group := MultiMeshInstance3D.new()
	nail_group.multimesh = nails
	nail_group.material_override = steel
	nail_group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(nail_group)
	for x in [3.54, 4.30]:
		_beam(Vector3(x, 0.012, -2.96), Vector3(x, 0.012, -6.69), 0.14, 0.16, board)
	for z in [-3.23, -4.81, -6.44]:
		for x in [3.41, 4.43]:
			if x < 4.0 and z < -6.0:
				continue # No pile through the low-water gangway.
			_cylinder(self, Vector3(x, -0.10, z), 0.102, 0.12, 1.54, post_material)
			for i in 3:
				_cylinder(self, Vector3(x, 0.37 + float(i) * 0.025, z), 0.107, 0.107, 0.018, bindings)
	for x in [3.41, 4.43]:
		for z in [-3.23, -4.81]:
			var last := Vector3(x, 0.43, z)
			var span := 0.84 if x < 4.0 and z < -4.0 else 1.6
			for i in range(1, 7):
				var t := float(i) / 6.0
				var next := Vector3(x, 0.43 - sin(PI * t) * 0.17, z - span * t)
				_beam(last, next, 0.028, 0.028, rope)
				last = next

func _dress_landscape(board: Material) -> void:
	for i in PalmSites.HARBOR.size():
		var at: Vector2 = PalmSites.HARBOR[i]
		palms.add_palm(Vector3(at.x, 0.0, at.y), 430 + i * 19)
	add_child(TerrainProps.new())
	add_child(DunePlants.new())
	add_child(CoastShrubs.new())
	# A few set pieces, kept outside the two-player trading route.
	for base in [Vector3(4.82, 0, 0.37), Vector3(-4.57, 0, 1.68), Vector3(-4.08, 0, 2.02)]:
		var slat := _prop_finish(Color("#a6794c"), 0, Vector3.RIGHT)
		for i in 5:
			_box(self, Vector3(0.44, 0.075, 0.39), base + Vector3(0, 0.042 + float(i) * 0.085, 0), slat if i % 2 == 0 else board)
		for x in [-0.16, 0.16]:
			_box(self, Vector3(0.046, 0.46, 0.024), base + Vector3(x, 0.23, 0.20), board)

func _kiosk(p: Vector3, board: Material, trim: Color, cashier: bool) -> void:
	var cream := _material(Color("#f7d8a6"))
	var timber_dark := _prop_finish(Color("#69503c"), 1, Vector3.RIGHT)
	var metal := _material(Color("#59656a"),0.54,0.42)
	for x in [-0.65, 0.65]:
		for z in [-0.36, 0.36]:
			_joined_beam(p + Vector3(x, 0.03, z), p + Vector3(x, 1.83, z), 0.108, 0.108, board)
			var steel_socket := Surfaces.harbor_steel()
			_joined_box(Vector3(0.128, 0.115, 0.128), p + Vector3(x, 0.11, z), steel_socket, 0.006)
	for i in 9:
		var x := -0.624 + float(i) * 0.155
		_joined_beam(p + Vector3(x, 0.08, 0.37),p + Vector3(x,0.72,0.37),0.083,0.144,board)
	_joined_box(Vector3(1.48, 0.095, 0.72), p + Vector3(0, 0.77, 0.045), board)
	_box(self, Vector3(1.48, 0.047, 0.031), p + Vector3(0, 0.76, 0.421), timber_dark)
	for z in [-0.35, 0.35]:
		_joined_box(Vector3(1.51, 0.125, 0.088), p + Vector3(0, 1.76, z), board)
	for x in [-0.65, 0.65]:
		for sign_z in [-1.0, 1.0]:
			_beam(p+Vector3(x,1.42,0.36*sign_z),p+Vector3(x,1.74,0.12*sign_z),0.065,0.072,board)
	var canvas := HarborCanvas.new()
	canvas.position = p
	add_child(canvas)
	canvas.build(trim, cashier)
	if cashier:
		var dark := _material(Color("#244651"))
		var screen := _material(Color("#80c9a4"),0.33)
		_box(self, Vector3(0.33, 0.085, 0.27), p + Vector3(-0.31, 0.858, 0.17), dark)
		var display := _box(self, Vector3(0.28, 0.105, 0.036), p + Vector3(-0.31, 0.929, 0.10), dark)
		display.rotation_degrees.x = -12
		_box(self, Vector3(0.205, 0.047, 0.012), p + Vector3(-0.31, 0.939, 0.122), screen)
		for r in 3:
			for c in 4:
				_box(self,Vector3(0.029,0.014,0.021),p+Vector3(-0.381+float(c)*0.043,0.909,0.173+float(r)*0.035),cream if c<3 else screen)
		_cylinder(self,p+Vector3(0.33,0.83,0.16),0.115,0.085,0.052,metal)
	else:
		var toolsteel := _material(Color("#a0a9ab"),0.56,0.45)
		_box(self, Vector3(0.46, 0.07, 0.32), p + Vector3(0.27, 0.85, 0.05), timber_dark)
		_beam(p+Vector3(-0.52,0.85,0.14),p+Vector3(-0.07,0.85,0.15),0.04,0.04,toolsteel)
		_box(self,Vector3(0.082,0.055,0.18),p+Vector3(-0.505,0.86,0.147),toolsteel)
		_cylinder(self,p+Vector3(0.39,0.92,0.035),0.12,0.10,0.11,metal)

func _build_crab_bureau() -> void:
	# Quiet aside at the edge of the path, not a financial or interaction station.
	var layout = preload("res://gameplay/boardwalk_print/crab_bureau_layout.gd")
	var p := Vector3(layout.BASE.x, OpenMap.ground_y(layout.BASE), layout.BASE.y)
	var bureau := Node3D.new()
	bureau.name = "CrabBureau"
	add_child(bureau)
	bureau.position = p
	bureau.rotation.y = layout.YAW
	var warm := _material(Color("#cf984d"), 0.64)
	var wood := Surfaces.wood()
	for x: float in [-0.355, 0.355]:
		_box(bureau, Vector3(0.13, 0.078, 0.16), Vector3(x, 0.035, -0.01), wood)
		_box(bureau, Vector3(0.065, 0.85, 0.071), Vector3(x, 0.424, -0.029), wood)
		_box(bureau, Vector3(0.10, 0.066, 0.085), Vector3(x, 0.77, 0.012), wood)
	var notice := preload("res://gameplay/boardwalk_print/printed_sign.gd").new()
	notice.name = "CrabBureauEnamel"
	notice.text = "КРАБОВАЯ ИНСПЕКЦИЯ
Взнос: одна ракушка"
	notice.painted_face_art = preload("res://gameplay/boardwalk_print/crab_bureau_enamel.png")
	notice.painted_face_size = layout.FACE
	notice.painted_face_depth = layout.DEPTH
	notice.position = Vector3(0, layout.FACE_Y, layout.FACE_Z)
	notice.rotation.x = layout.PITCH
	bureau.add_child(notice)
	for i in 3:
		var shell := _ball(bureau, Vector3(0.32 + 0.061 * float(i), 0.032, 0.12 - float(i) * 0.048), 0.04, warm)
		shell.scale = Vector3(1.0, 0.49, 0.77)

func _build_tank(p: Vector3) -> void:
	var teal := ShaderMaterial.new()
	teal.shader = TankMetal
	teal.set_shader_parameter("microdetail", Surfaces.MICRODETAIL)
	var shadow_teal := teal.duplicate() as ShaderMaterial
	shadow_teal.set_shader_parameter("cap_style", true)
	shadow_teal.set_shader_parameter("shell_height", 0.085)
	shadow_teal.set_shader_parameter("paint_color", Color("#2b6167"))
	var rim := _material(Color("#53636a"), 0.47, 0.54)
	var brass := _material(Color("#ba8543"), 0.43, 0.38)
	var glass_dark := _material(Color("#193943"),0.30,0.13)
	var gauge := _material(Color("#59e0d8"),0.31,0.07)
	var frame := _material(Color("#794c35"))
	for x in [-0.47,0.47]:
		_box(self,Vector3(0.13,0.15,1.03),p+Vector3(x,0.076,0),frame)
	_cylinder(self,p+Vector3(0,0.68,0),0.465,0.465,1.05,teal)
	_cylinder(self,p+Vector3(0,1.242,0),0.375,0.467,0.085,shadow_teal)
	_cylinder(self,p+Vector3(0,1.30,0),0.159,0.162,0.042,rim)
	for y in [0.20,0.45,1.07,1.20]:
		_cylinder(self,p+Vector3(0,y,0),0.483,0.483,0.048,rim)
		for i in 10:
			var a := TAU*float(i)/10.0
			_ball(self,p+Vector3(cos(a)*0.48,y,sin(a)*0.48),0.021,brass)
	_box(self,Vector3(0.15,1.02,0.045),p+Vector3(0,0.73,0.488),rim)
	_box(self,Vector3(0.093,0.94,0.03),p+Vector3(0,0.73,0.515),glass_dark)
	tank_water = _box(self,Vector3(0.060,0.93,0.021),p+Vector3(0,0.73,0.539),gauge)
	for i in 7:
		_box(self,Vector3(0.027+0.013*float(i%2),0.012,0.014),p+Vector3(0.09,0.29+float(i)*0.14,0.528),brass)
	_beam(p+Vector3(0.23,0.35,0.44),p+Vector3(0.23,0.35,0.64),0.065,0.065,brass)
	_cylinder(self,p+Vector3(0.23,0.288,0.64),0.052,0.059,0.145,brass)
	_beam(p+Vector3(0.14,0.435,0.61),p+Vector3(0.32,0.435,0.61),0.046,0.046,rim)

func _prop_finish(color: Color, treatment: int, axis: Vector3) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = WorkshopFinish
	material.set_shader_parameter("pigment", color)
	material.set_shader_parameter("preset", treatment)
	material.set_shader_parameter("grain_axis", axis)
	return material

func _plaster(color: Color, origin: Vector3) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = LighthousePlaster
	material.set_shader_parameter("paint_color", color)
	material.set_shader_parameter("tower_origin", origin)
	return material

func _build_lighthouse(p: Vector3) -> void:
	var ivory := _material(Color("#fff0d3"))
	var vermilion := _material(Color("#cd5547"))
	var rocks := LighthouseRocks.new()
	rocks.position = p
	add_child(rocks)
	var pale_wall := _plaster(Color("#fff0d3"), p)
	var red_wall := _plaster(Color("#cd5547"), p)
	for i in 5:
		var lower := 0.62 - float(i) * 0.045
		_cylinder(self, p + Vector3(0, 0.82 + 0.63 * (float(i) + 0.5), 0), lower - 0.045, lower, 0.63, red_wall if i % 2 == 0 else pale_wall)
	_build_lantern(p + Vector3(0, 3.98, 0), ivory, vermilion)

func _build_lantern(deck: Vector3, ivory: Material, red: Material) -> void:
	var bronze := _material(Color("#604d49"), 0.64, 0.22)
	bronze.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lens := ShaderMaterial.new()
	lens.shader = preload("res://gameplay/beacon_lens_finish.gdshader")
	_cylinder(self, deck + Vector3(0, 0.020, 0), 0.50, 0.43, 0.060, ivory)
	_cylinder(self, deck + Vector3(0, 0.210, 0), 0.312, 0.334, 0.38, lens)
	_cylinder(self, deck + Vector3(0, 0.403, 0), 0.47, 0.47, 0.050, ivory)
	_cylinder(self, deck + Vector3(0, 0.532, 0), 0.085, 0.48, 0.205, red)
	_ball(self, deck + Vector3(0, 0.652, 0), 0.048, bronze)
	var gallery := SurfaceTool.new()
	gallery.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var angle := TAU * float(i) / 8.0
		var next := TAU * float(i + 1) / 8.0
		var radial := Vector3(cos(angle), 0, sin(angle))
		var following := Vector3(cos(next), 0, sin(next))
		_lantern_rail(gallery, deck + radial * 0.46 + Vector3.UP * 0.13,
			deck + following * 0.46 + Vector3.UP * 0.13, 0.018)
		_lantern_rail(gallery, deck + radial * 0.46 + Vector3.UP * 0.040,
			deck + radial * 0.46 + Vector3.UP * 0.145, 0.021)
		if i % 2 == 0:
			_lantern_rail(gallery, deck + radial * 0.327 + Vector3.UP * 0.05,
				deck + radial * 0.307 + Vector3.UP * 0.385, 0.031)
	gallery.generate_normals()
	var bars := MeshInstance3D.new()
	bars.mesh = gallery.commit()
	bars.material_override = bronze
	add_child(bars)

func _lantern_rail(mesh: SurfaceTool, start: Vector3, end: Vector3, width: float) -> void:
	var axis := (end - start).normalized()
	var right := axis.cross(Vector3.UP).normalized()
	if right.length_squared() < 0.1:
		right = Vector3.RIGHT
	var top := axis.cross(right).normalized()
	var corners: Array[Vector3] = [right + top, right - top, -right - top, -right + top]
	for i in 4:
		var a := corners[i] * width * 0.5
		var b := corners[(i + 1) % 4] * width * 0.5
		for point in [start + a, start + b, end + b, start + a, end + b, end + a]:
			mesh.add_vertex(point)

func _material(color: Color, rough := 0.83, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

func _mesh(parent: Node3D, p: Vector3, shape: PrimitiveMesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	shape.material = mat
	n.mesh = shape
	parent.add_child(n)
	n.position = p
	return n

func _box(parent: Node3D, size: Vector3, p: Vector3, mat: Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _mesh(parent, p, shape, mat)

func _ball(parent: Node3D, p: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius * 2
	shape.radial_segments = 10
	shape.rings = 5
	return _mesh(parent, p, shape, mat)

func _cylinder(parent: Node3D, p: Vector3, top: float, bottom: float, height: float, mat: Material) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = 20
	return _mesh(parent, p, shape, mat)
