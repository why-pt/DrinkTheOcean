# Graph Report - project  (2026-12-22)

## Corpus Check
- 316 files · ~205,134 words
- Verdict: corpus is large enough that graph structure adds value.

## Summary
- 2917 nodes · 7469 edges · 154 communities (141 shown, 13 thin omitted)
- Extraction: 48% EXTRACTED · 52% INFERRED · 0% AMBIGUOUS · INFERRED: 3873 edges (avg confidence: 0.8)
- Token cost: 0 input · 0 output

## Community Hubs (Navigation)
- economy/isle_build_lots.gd
- saves/world_store.gd
- economy/balance.gd
- gameplay/boardwalk_print/printed_sign.gd
- economy/isle_scoop_gear.gd
- gameplay/trade_vessel.gd
- network/session.gd
- gameplay/village_stop.gd
- make_first_person_grips.py
- gameplay/island_ferry_art.gd
- gameplay/island_lobby_v2.gd
- economy/resident_market_demand.gd
- gameplay/trade_island.gd
- gameplay/trade_hud_v2.gd
- gameplay/isle_odd_order_art.gd
- gameplay/checkout_dressing.gd
- tests/remote_crew_shoreline_enet.gd
- gameplay/workshop_v2.gd
- gameplay/isle_settings_panel.gd
- gameplay/market_pipe_art.gd
- gameplay/isle_dense_grass.gd
- gameplay/crew_hands.gd
- gameplay/land_plot_panel.gd
- _send_world
- gameplay/isle_housing_layout.gd
- gameplay/main.gd
- close
- gameplay/trade_shop.gd
- network/day_clock_channel.gd
- Main.tscn
- _commit_trade_sale
- gameplay/isle_west_ring.gd
- gameplay/isle_game_settings.gd
- gameplay/isle_resident_walkers.gd
- gameplay/coast_skiff.gd
- foot_y
- tests/tourist_photo_event.gd
- gameplay/coast_palms.gd
- gameplay/isle_attraction_art.gd
- update
- _ready
- gameplay/coast_landmarks.gd
- ground_y
- gameplay/harbor_arrival_art.gd
- tests/isle_attraction_residents_coop.gd
- economy/isle_spicy_food.gd
- gameplay/isle_promo_laptop.gd
- tests/isle_grass_layers.gd
- gameplay/open_landmark_dressing.gd
- gameplay/open_event_visuals.gd
- gameplay/scientist_meter.gd
- _refresh_trade
- gameplay/open_map.gd
- gameplay/resort_obstacles.gd
- network/resident_motion_v1.gd
- tests/ebb_network.gd
- gameplay/compass_targets.gd
- gameplay/north_biomes.gd
- gameplay/coast_shrubs.gd
- gameplay/coast_terrain_props.gd
- tests/mainland_wayfinding_integration.gd
- _ready
- network/room_tunnel.gd
- walkable
- _update_queue
- _trade_modal_open
- economy/isle_infrastructure.gd
- gameplay/actor_contact.gd
- gameplay/sea_fauna_motion.gd
- gameplay/shore_reveals.gd
- tests/named_island_lobby.gd
- tests/isle_resort_coop.gd
- tests/qa_hand_slots_enet.gd
- economy/hand_loadout.gd
- economy/isle_photo_postcard.gd
- gameplay/east_shore_reef_art.gd
- gameplay/postcard_hud.gd
- tests/isle_photo_postcard.gd
- economy/island_tourism.gd
- gameplay/trade_tourist.gd
- gameplay/coast_workbench_props.gd
- gameplay/market_courtyard_art.gd
- gameplay/northland_route_board.gd
- gameplay/buyer_gift_fx.gd
- gameplay/isle_waymarks.gd
- gameplay/postcard_island_markers.gd
- gameplay/shore_crabs.gd
- tests/full_progression_coop.gd
- tests/workyard_landmarks.gd
- economy/isle_activities.gd
- economy/market_growth.gd
- gameplay/coast_tidepool.gd
- gameplay/far_walk_dressing.gd
- gameplay/isle_spicy_food_art.gd
- gameplay/scientist_counter_prop.gd
- tests/island_hud_main.gd
- tests/isle_life_coop.gd
- tests/market_growth_coop.gd
- tests/resident_village_shade.gd
- tests/work_island_layout.gd
- tools/postcard_qa/capture_postcard_visual.gd
- _refresh
- gameplay/coast_fish.gd
- gameplay/coast_gulls.gd
- gameplay/coast_ray.gd
- gameplay/isle_far_bay.gd
- gameplay/isle_old_quarry.gd
- gameplay/isle_trail_cart.gd
- gameplay/sea_depth_markers.gd
- gameplay/south_terrace_art.gd
- tests/hand_rapid_main_keys.gd
- tests/trade_market.gd
- economy/isle_attractions.gd
- gameplay/isle_trails.gd
- tests/harbor_world_action_keys.gd
- tests/qa_cashier_pipe_sequence.gd
- tests/qa_guest_motion_rejoin.gd
- tests/tool_progression_coop.gd
- gameplay/coast_dune_plants.gd
- gameplay/inland_terraces.gd
- tests/intro_sales_route.gd
- tests/isle_photo_postcard_coop.gd
- tests/qa_merged_postcard_coop.gd
- tests/qa_work_island_wire.gd
- tests/scientist_pour.gd
- tests/trade_player_jump.gd
- tests/workisle_water_service_loop.gd
- tests/grip_capture.gd
- tests/hand_compass_main.gd
- tests/isle_photo_postcard_main.gd
- tests/qa_merged_postcard_main.gd
- gameplay/coast_lighthouse_rocks.gd
- gameplay/first_water_shift.gd
- gameplay/island_events.gd
- gameplay/island_region_logic.gd
- gameplay/open_trails.gd
- tests/hand_rapid_selection.gd
- tests/isle_ferry_authority.gd
- tests/room_code_e2e.gd
- tests/trade_jump_input.gd
- tests/trade_jump_visible_guest.gd
- tests/trade_water_invariants.gd
- tools/postcard_qa/postcard_downgrade_fixture.gd
- gameplay/tourist_photo_fx.gd
- tests/trade_arrival_timing.gd
- tests/world_ocean.gd
- tests/world_save.gd

## God Nodes (most connected - your core abstractions)
1. `ground_y()` - 70 edges
2. `_ready()` - 60 edges
3. `foot_y()` - 51 edges
4. `walkable()` - 36 edges
5. `_send_world()` - 29 edges
6. `_refresh()` - 27 edges
7. `_refresh()` - 24 edges
8. `_read()` - 24 edges
9. `_refresh_trade()` - 22 edges
10. `walk()` - 22 edges

## Surprising Connections (you probably didn't know these)
- `_refresh_trade()` --calls--> `survey_count()`  [INFERRED]
  gameplay/main.gd → economy/isle_activities.gd
- `_tick_island()` --calls--> `pick_event_anchor()`  [INFERRED]
  network/session.gd → gameplay/island_region_logic.gd
- `_commit_trade_sale()` --calls--> `after_sale()`  [INFERRED]
  network/session.gd → economy/buyer_arrival_rules.gd
- `building_shapes()` --calls--> `collision_descriptors()`  [INFERRED]
  economy/isle_build_lots.gd → gameplay/plot_building_art.gd
- `target()` --calls--> `ground_y()`  [INFERRED]
  economy/isle_photo_postcard.gd → gameplay/open_map.gd

## Import Cycles
- None detected.

## Communities (154 total, 13 thin omitted)

### Community 0 - "economy/isle_build_lots.gd"
Cohesion: 0.05
Nodes (91): action_cost(), action_issue(), arrival_bonus_percent(), blocks_new_build(), building_for(), building_shapes(), footprint(), in_reserved_footprint() (+83 more)

### Community 1 - "saves/world_store.gd"
Cohesion: 0.06
Nodes (70): _check_in(), _dispatch(), _next(), _set_phase(), _unload_duration(), _valid_clock(), _valid_ticket(), decode_state() (+62 more)

### Community 2 - "economy/balance.gd"
Cohesion: 0.05
Nodes (57): initial(), departure(), entrance(), harbor_entrance(), _part(), obstacles(), _add_beach(), _box() (+49 more)

### Community 3 - "gameplay/boardwalk_print/printed_sign.gd"
Cohesion: 0.06
Nodes (65): _apply_ink(), _process(), _ready(), sync(), _at_location(), _box(), _build_post(), _build_survey() (+57 more)

### Community 4 - "economy/isle_scoop_gear.gd"
Cohesion: 0.06
Nodes (65): _nonnegative_integer(), bit(), can_buy(), can_equip(), capacity_for_tier(), capacity_ml(), is_valid(), normalize_equipped() (+57 more)

### Community 5 - "gameplay/trade_vessel.gd"
Cohesion: 0.07
Nodes (55): index_for(), _fit_tool_reach(), _gesture(), _hand_point(), _hand_world(), _hold_tool(), _land(), _pose() (+47 more)

### Community 6 - "network/session.gd"
Cohesion: 0.04
Nodes (50): cancel(), preview_removed_ml(), _buyer_gift_effect(), _change_trade_ocean_used(), _gift_choice(), _gift_local_choice(), _isle_interact(), _isle_pay() (+42 more)

### Community 7 - "gameplay/village_stop.gd"
Cohesion: 0.06
Nodes (53): _quad(), _tri(), make(), _disc(), _mat(), _mesh(), _ready(), _ring() (+45 more)

### Community 8 - "make_first_person_grips.py"
Cohesion: 0.07
Nodes (25): ellipse(), font(), line(), rr(), words(), xy(), coords(), crab() (+17 more)

### Community 9 - "gameplay/island_ferry_art.gd"
Cohesion: 0.09
Nodes (49): _box(), _build(), _canopy(), _cylinder(), _fittings(), _hull(), _ink(), _mast() (+41 more)

### Community 10 - "gameplay/island_lobby_v2.gd"
Cohesion: 0.09
Nodes (49): Postcard, Postcard._caption(), Postcard._draw(), Postcard._p(), Postcard._poly(), _action(), _begin(), _build_room() (+41 more)

### Community 11 - "economy/resident_market_demand.gd"
Cohesion: 0.09
Nodes (43): _home(), _in_flight(), _retry(), _threshold(), add_settled(), advance(), arrive_at_market(), cancel_route() (+35 more)

### Community 12 - "gameplay/trade_island.gd"
Cohesion: 0.06
Nodes (18): _ball(), _beam(), _box(), _build_crab_bureau(), _build_pier(), _cylinder(), _dress_exterior(), _dress_landscape() (+10 more)

### Community 13 - "gameplay/trade_hud_v2.gd"
Cohesion: 0.08
Nodes (41): texture(), title(), _fit(), _paint(), _ready(), present(), EdgeFace, box() (+33 more)

### Community 14 - "gameplay/isle_odd_order_art.gd"
Cohesion: 0.10
Nodes (41): bulk_complete(), bulk_remaining_ml(), bulk_take_ml(), can_deliver(), can_start_timed(), has_bucket(), initial(), normalize() (+33 more)

### Community 15 - "gameplay/checkout_dressing.gd"
Cohesion: 0.14
Nodes (41): _draw(), _line(), _advanced_stage(), _box(), _brace(), _build_photo_markers(), _build_register_tier(), _build_stall() (+33 more)

### Community 16 - "tests/remote_crew_shoreline_enet.gd"
Cohesion: 0.10
Nodes (33): configure(), configure_sun(), _run(), _run(), at_surface(), _run(), _avatar(), _barrier() (+25 more)

### Community 17 - "gameplay/workshop_v2.gd"
Cohesion: 0.10
Nodes (30): _background(), _figure(), _label(), _ready(), estimate_data(), _add_card(), _build_laptop(), _build_laptop_navigation() (+22 more)

### Community 18 - "gameplay/isle_settings_panel.gd"
Cohesion: 0.12
Nodes (35): _box(), _build(), _button(), _cancel_trial(), _cycle_focus(), _draft(), _enter(), _feedback() (+27 more)

### Community 19 - "gameplay/market_pipe_art.gd"
Cohesion: 0.14
Nodes (29): _advanced_filter_finish(), _box(), _branch_position(), _build_filter(), _build_sight_glass(), _build_terminal(), _clear_art(), _cylinder() (+21 more)

### Community 20 - "gameplay/isle_dense_grass.gd"
Cohesion: 0.12
Nodes (28): _build_tile(), _clear_for_remote_camera(), _commit_roots(), _process(), _publish_counts(), _ready(), _remove_tile(), _schedule() (+20 more)

### Community 21 - "gameplay/crew_hands.gd"
Cohesion: 0.08
Nodes (19): _anchor(), _commit_piece(), _commit_tube(), _fitted_mesh(), _ready(), _sculpt(), grip_anchors(), set_crew_slot() (+11 more)

### Community 22 - "gameplay/land_plot_panel.gd"
Cohesion: 0.14
Nodes (32): PlotMark, PlotMark._draw(), PlotMark._stroke(), _button(), _cancel_draft(), _card(), _fit(), _fit_offer() (+24 more)

### Community 23 - "_send_world"
Cohesion: 0.10
Nodes (33): _bucket_action(), _drink(), _hand_local(), _hand_quick_select(), _hand_request(), _interact(), _join_photo(), _postcard_save_failed() (+25 more)

### Community 24 - "gameplay/isle_housing_layout.gd"
Cohesion: 0.14
Nodes (23): _safe(), _clear_disk(), _clear_rect(), _clear_route(), _hash(), _make_ground(), _noise(), build() (+15 more)

### Community 25 - "gameplay/main.gd"
Cohesion: 0.12
Nodes (21): _build_session_ui(), _cancel_code_room(), _code_room_closed(), _code_room_ready(), _create_code_room(), _create_from_lobby(), _dispatch_hand_key(), _join_code_room() (+13 more)

### Community 26 - "close"
Cohesion: 0.09
Nodes (26): advance(), after_sale(), initial(), photo_completed(), weather_id(), ad_arrival_percent(), initial(), _clear_gift() (+18 more)

### Community 27 - "gameplay/trade_shop.gd"
Cohesion: 0.17
Nodes (27): _assign_hand(), _attraction_offer(), _ferry_offer(), _fixed(), _gear_offer(), _input(), _laptop_status(), _litres() (+19 more)

### Community 28 - "network/day_clock_channel.gd"
Cohesion: 0.13
Nodes (18): initial_ms(), offset(), seconds_configured(), sun_direction(), valid_ms(), wrap_ms(), sample(), update() (+10 more)

### Community 29 - "Main.tscn"
Cohesion: 0.12
Nodes (11): _test(), _run(), expect(), _run(), ck(), go(), run(), shot() (+3 more)

### Community 30 - "_commit_trade_sale"
Cohesion: 0.13
Nodes (24): _bucket(), payout_units(), target_ml(), _commit_trade_sale(), _host_update_market_snapshot(), _reserve_resident_market_order(), _tick_market(), _trade_action() (+16 more)

### Community 31 - "gameplay/isle_west_ring.gd"
Cohesion: 0.19
Nodes (22): _bench(), _bench_shapes(), _box(), _gravel_face(), _gravel_vertex(), _group(), _pad(), _paint() (+14 more)

### Community 32 - "gameplay/isle_game_settings.gd"
Cohesion: 0.20
Nodes (21): _apply_video(), _apply_vsync(), _center_on_screen(), _measure_frame(), _number(), _screen_rect(), _window_rect(), actual_mode() (+13 more)

### Community 33 - "gameplay/isle_resident_walkers.gd"
Cohesion: 0.18
Nodes (22): _clear_shade(), _home(), _market_frame(), _market_stage(), _model(), _process(), _rest_in_shade(), _resume_ambient() (+14 more)

### Community 34 - "gameplay/coast_skiff.gd"
Cohesion: 0.22
Nodes (19): _at(), _bank_y(), _batch_static_parts(), _beam(), _box(), _build_mooring(), _disc(), _finish() (+11 more)

### Community 35 - "foot_y"
Cohesion: 0.19
Nodes (19): _berth_transform(), _process(), _remove_actor(), _show_actor(), _show_unloading(), _show_waiting(), advance_visual(), clear() (+11 more)

### Community 36 - "tests/tourist_photo_event.gd"
Cohesion: 0.16
Nodes (15): _roll_percent(), event_for_order(), kid_gift_outcome(), _maybe_offer_buyer_event(), _require(), _run(), _seed(), _set_fixture_order() (+7 more)

### Community 37 - "gameplay/coast_palms.gd"
Cohesion: 0.21
Nodes (19): _arc(), _collar(), _face(), _frond(), _leaflet(), _nut(), _stem(), _stem_curve() (+11 more)

### Community 38 - "gameplay/isle_attraction_art.gd"
Cohesion: 0.27
Nodes (20): _animate_water(), _batch(), _beam(), _box(), _build_fountain(), _build_statue(), _build_tower(), _ellipsoid() (+12 more)

### Community 39 - "update"
Cohesion: 0.18
Nodes (16): Rig, _bind(), _foot(), update(), _part(), animate_parts(), free_arm_pose(), head_pose() (+8 more)

### Community 40 - "_ready"
Cohesion: 0.14
Nodes (18): _ready(), _wear(), wood(), _box(), _float(), _line(), _material(), populate() (+10 more)

### Community 41 - "gameplay/coast_landmarks.gd"
Cohesion: 0.17
Nodes (15): _begin(), _commit(), _quad(), _ready(), _ridge(), _triangle(), _finish(), _instance() (+7 more)

### Community 42 - "ground_y"
Cohesion: 0.18
Nodes (14): _add_arrow(), _display(), _ready(), _shells(), _stencil_route(), ground_y(), _clear_line(), _refused() (+6 more)

### Community 43 - "gameplay/harbor_arrival_art.gd"
Cohesion: 0.23
Nodes (18): _at(), _at_offset(), _bake(), _box(), _crate(), _cyl(), _flora(), _mat() (+10 more)

### Community 44 - "tests/isle_attraction_residents_coop.gd"
Cohesion: 0.29
Nodes (17): initial(), _buy(), _buy_ship(), _clear_queue_fixture(), _compat_load(), _economic(), _exercise(), _finish_voyage() (+9 more)

### Community 45 - "economy/isle_spicy_food.gd"
Cohesion: 0.19
Nodes (15): price(), price(), arrival_bonus_percent(), can_upgrade(), food_bonus_percent(), normalize_level(), normalize_weather(), price() (+7 more)

### Community 46 - "gameplay/isle_promo_laptop.gd"
Cohesion: 0.15
Nodes (10): harbor_steel(), _quad(), build(), _apply_level(), _box(), _finish(), _label(), _ready() (+2 more)

### Community 47 - "tests/isle_grass_layers.gd"
Cohesion: 0.21
Nodes (13): _tri(), _tuft(), _vertex(), variants(), sample(), _make_batch(), populate(), _check_blades() (+5 more)

### Community 48 - "gameplay/open_landmark_dressing.gd"
Cohesion: 0.31
Nodes (16): _at(), _box(), _commit(), _cuboid(), _face(), _ground(), _lookout(), _painted_sign() (+8 more)

### Community 49 - "gameplay/open_event_visuals.gd"
Cohesion: 0.25
Nodes (16): _add_static(), _beam(), _block(), _box(), _finish(), _make_crate(), _make_flock(), _make_tide_message() (+8 more)

### Community 50 - "gameplay/scientist_meter.gd"
Cohesion: 0.17
Nodes (13): ScaleStrip, _button_box(), _button_style(), _icon(), _label(), _reading(), _ready(), _refresh() (+5 more)

### Community 51 - "_refresh_trade"
Cohesion: 0.22
Nodes (18): _adjust_scientist(), _already_in_photo(), _close_scientist(), _confirm_scientist(), _fixed(), _group_integer(), _kid_gift_block_reason(), _kid_gift_pending() (+10 more)

### Community 52 - "gameplay/open_map.gd"
Cohesion: 0.21
Nodes (13): _accumulate_segment(), _blocked_by_rock(), _can_step(), _distance_for_rim(), _step(), coast_texture(), mound(), terrain_height() (+5 more)

### Community 53 - "gameplay/resort_obstacles.gd"
Cohesion: 0.26
Nodes (14): _cabins(), _disc(), _dune_shed(), _kiosk(), _monuments(), _quarry(), _rect(), obstacles() (+6 more)

### Community 54 - "network/resident_motion_v1.gd"
Cohesion: 0.15
Nodes (5): send_motion(), pack_tracks(), _run(), check(), reject()

### Community 55 - "tests/ebb_network.gd"
Cohesion: 0.23
Nodes (13): _local_m(), drawdown_m(), legacy_preview_surface_y(), surface_y(), update_state(), trade_sea_drawdown_m(), trade_sea_surface_y(), _assert_coast() (+5 more)

### Community 56 - "gameplay/compass_targets.gd"
Cohesion: 0.23
Nodes (13): _clear(), _init_paths(), _result(), _track(), _water(), _waypoint(), resolve(), paths() (+5 more)

### Community 57 - "gameplay/north_biomes.gd"
Cohesion: 0.25
Nodes (14): _cache_routes(), _clears_plant(), _coastal_bands(), _dune_back_bands(), _emit_batches(), _excluded(), _patch(), _ready() (+6 more)

### Community 58 - "gameplay/coast_shrubs.gd"
Cohesion: 0.30
Nodes (13): _add_transition_cover(), _cache_visible_trail(), _cluster(), _finish(), _ground(), _leaf(), _new_batch(), _outside_trail() (+5 more)

### Community 59 - "gameplay/coast_terrain_props.gd"
Cohesion: 0.26
Nodes (12): _ground(), _ready(), _rounded(), _shell(), _soft_triangle(), _stone(), _triangle(), _wrap_sample() (+4 more)

### Community 60 - "tests/mainland_wayfinding_integration.gd"
Cohesion: 0.27
Nodes (10): obstacles(), to_island(), _ck(), _photos(), _route(), _run(), _traverse(), _expect() (+2 more)

### Community 62 - "network/room_tunnel.gd"
Cohesion: 0.24
Nodes (13): _begin(), _control(), _exit_tree(), _fail(), _process(), create_room(), join_room(), room_created (+5 more)

### Community 63 - "walkable"
Cohesion: 0.28
Nodes (11): walkable(), _check_scene(), _require(), _run(), _test_path(), _by_script(), _check_north(), _count_solids() (+3 more)

### Community 64 - "_update_queue"
Cohesion: 0.24
Nodes (15): step(), to_local(), _buyer_departure(), _buyer_entry_clear(), _buyer_floor(), _buyer_position(), _place_buyer(), _pose_walking_buyer() (+7 more)

### Community 65 - "_trade_modal_open"
Cohesion: 0.21
Nodes (15): _build_plot_modal(), _drive_postcard(), _input(), _notification(), _physics_process(), _postcard_site_here(), _refresh_trade_modal_display(), _refresh_trade_session_strip() (+7 more)

### Community 66 - "economy/isle_infrastructure.gd"
Cohesion: 0.32
Nodes (13): _rank(), arrival_bonus_percent(), can_upgrade(), credits_per_sale(), is_open(), normalize(), power_levy(), price() (+5 more)

### Community 67 - "gameplay/actor_contact.gd"
Cohesion: 0.23
Nodes (11): _cast(), _circle_cast(), _distance(), ceiling(), solve(), support(), walk_speed(), _move_trade_actor() (+3 more)

### Community 68 - "gameplay/sea_fauna_motion.gd"
Cohesion: 0.26
Nodes (10): Swimmer, _advance_swimmer(), _clearance(), _find_water(), _floor(), _route(), _seaward_at(), advance() (+2 more)

### Community 69 - "gameplay/shore_reveals.gd"
Cohesion: 0.36
Nodes (13): _box(), _branch(), _coastal_site(), _coral(), _crate(), _ellipsoid(), _finish(), _place() (+5 more)

### Community 70 - "tests/named_island_lobby.gd"
Cohesion: 0.20
Nodes (8): _init(), ck(), run(), _check_bounds(), _require(), _run(), check(), test()

### Community 71 - "tests/isle_resort_coop.gd"
Cohesion: 0.41
Nodes (12): initial(), _buy_tourism(), _compat_load(), _credits(), _exercise(), _near(), _place(), _require() (+4 more)

### Community 72 - "tests/qa_hand_slots_enet.gd"
Cohesion: 0.38
Nodes (12): _run(), barrier(), ck(), keys_of(), mark(), pause_rpc(), place(), seen() (+4 more)

### Community 73 - "economy/hand_loadout.gd"
Cohesion: 0.19
Nodes (7): assign(), from_legacy(), owns(), pack(), hand_item_owned(), ck(), run()

### Community 74 - "economy/isle_photo_postcard.gd"
Cohesion: 0.36
Nodes (12): _terrain_clear(), _valid_site(), capture_count(), focus(), has_shot(), marker_near(), normalize_mask(), progress_for() (+4 more)

### Community 75 - "gameplay/east_shore_reef_art.gd"
Cohesion: 0.31
Nodes (11): _along_east_rim(), _begin(), _finish(), _grass(), _quad(), _rock_vertex(), _sculpt(), _spine() (+3 more)

### Community 76 - "gameplay/postcard_hud.gd"
Cohesion: 0.23
Nodes (9): _draw(), _label(), _layout(), _pointer(), _ready(), _receipt(), present(), _require() (+1 more)

### Community 77 - "tests/isle_photo_postcard.gd"
Cohesion: 0.42
Nodes (12): initial(), _aim(), _check_framing(), _check_reset_and_replay(), _check_routes(), _expect(), _eye(), _focus_at() (+4 more)

### Community 78 - "economy/island_tourism.gd"
Cohesion: 0.27
Nodes (11): unpack(), validate(), _rank(), bonus_percent(), can_upgrade(), capacities(), normalize(), required_port() (+3 more)

### Community 80 - "gameplay/coast_workbench_props.gd"
Cohesion: 0.41
Nodes (10): _box(), _finish(), _mat(), _mesh(), _nail_tray(), _plane(), _ready(), _rod() (+2 more)

### Community 81 - "gameplay/market_courtyard_art.gd"
Cohesion: 0.47
Nodes (11): _at(), _basket(), _box(), _finish(), _queue_edge(), _ready(), _rebuild_tier(), _v() (+3 more)

### Community 82 - "gameplay/northland_route_board.gd"
Cohesion: 0.29
Nodes (7): _box(), _material(), obstacles(), populate(), yaw(), ck(), run()

### Community 83 - "gameplay/buyer_gift_fx.gd"
Cohesion: 0.40
Nodes (8): _disc(), _drop(), _figure(), _finish(), _piece(), _sparks(), _sphere(), play()

### Community 84 - "gameplay/isle_waymarks.gd"
Cohesion: 0.51
Nodes (10): _bar(), _box(), _cape(), _cloth_point(), _cylinder(), _ground(), _mat(), _place() (+2 more)

### Community 85 - "gameplay/postcard_island_markers.gd"
Cohesion: 0.33
Nodes (8): _board(), _box(), _lens(), _mounted_camera(), _print(), _ready(), _ring(), apply_state()

### Community 86 - "gameplay/shore_crabs.gd"
Cohesion: 0.40
Nodes (10): _blob(), _joint(), _make_crab(), _make_seashell(), _material(), _pivot(), _pose(), _process() (+2 more)

### Community 87 - "tests/full_progression_coop.gd"
Cohesion: 0.47
Nodes (9): _buy_line(), _compat_load(), _exercise(), _near(), _place(), _require(), _run(), _tier() (+1 more)

### Community 88 - "tests/workyard_landmarks.gd"
Cohesion: 0.33
Nodes (7): _blockers(), _identity(), _project_sign(), _run(), _view(), capture(), expect()

### Community 89 - "economy/isle_activities.gd"
Cohesion: 0.24
Nodes (8): courier_destination(), direction_hint(), survey_count(), survey_index_near(), format_litres(), format_time(), present(), isle_interaction_at()

### Community 90 - "economy/market_growth.gd"
Cohesion: 0.49
Nodes (8): next_segment_price(), pipe_rate_ml_per_second(), pipe_wear_per_sale(), route_complete(), route_length(), route_total_price(), valid_route(), _growth_offers()

### Community 91 - "gameplay/coast_tidepool.gd"
Cohesion: 0.42
Nodes (8): _bank_y(), _build_patch(), _frond(), _mesh(), _ready(), _stone(), _triangle(), set_water_surface_y()

### Community 92 - "gameplay/far_walk_dressing.gd"
Cohesion: 0.38
Nodes (9): blocks_scatter(), _box(), _install_edge_stones(), _install_sign(), clears_plant(), paths(), photo_path(), populate() (+1 more)

### Community 93 - "gameplay/isle_spicy_food_art.gd"
Cohesion: 0.44
Nodes (9): _box(), _build(), _cylinder(), _mark(), _material(), _mesh(), _stage(), _text() (+1 more)

### Community 94 - "gameplay/scientist_counter_prop.gd"
Cohesion: 0.44
Nodes (8): _box(), _cylinder(), _draw_mesh(), _finish(), _open_tube(), _ready(), _ring(), _rod()

### Community 95 - "tests/island_hud_main.gd"
Cohesion: 0.40
Nodes (8): _ck(), _geometry(), _key(), _key_shown(), _look(), _run(), _settle(), _take()

### Community 96 - "tests/isle_life_coop.gd"
Cohesion: 0.49
Nodes (8): _courier_route_seconds(), _exercise(), _near(), _place(), _reopen(), _require(), _run(), _wait_until()

### Community 97 - "tests/market_growth_coop.gd"
Cohesion: 0.51
Nodes (8): _exercise(), _ledger(), _near(), _place(), _require(), _run(), _verify_pipe(), _wait_until()

### Community 98 - "tests/resident_village_shade.gd"
Cohesion: 0.27
Nodes (6): populate(), _expect(), _run(), _expect(), _run(), _walk()

### Community 99 - "tests/work_island_layout.gd"
Cohesion: 0.47
Nodes (8): _run(), ck(), go(), place(), range_test(), sign_test(), unobstructed(), walk()

### Community 100 - "tools/postcard_qa/capture_postcard_visual.gd"
Cohesion: 0.38
Nodes (8): player_eye(), _check(), _direction(), _place(), _press(), _run(), _snap(), _wait_until()

### Community 101 - "_refresh"
Cohesion: 0.27
Nodes (10): _box(), _build_scientist_modal(), _build_trade_hud(), _marker(), _ocean_basis_points(), _ready(), _refresh(), _refresh_lobby_slots() (+2 more)

### Community 102 - "gameplay/coast_fish.gd"
Cohesion: 0.36
Nodes (6): _piece(), _polygon(), _process(), _ready(), _update_school(), set_water_height()

### Community 103 - "gameplay/coast_gulls.gd"
Cohesion: 0.42
Nodes (7): _display(), _ellipsoid(), _flight(), _process(), _ready(), _sheet(), _wing_mesh()

### Community 104 - "gameplay/coast_ray.gd"
Cohesion: 0.36
Nodes (6): _bank_y(), _process(), _ready(), _update_pose(), _vertex(), set_water_height()

### Community 105 - "gameplay/isle_far_bay.gd"
Cohesion: 0.50
Nodes (8): _at(), _beam(), _ground_point(), _point(), _stone(), _strand(), _tri(), populate()

### Community 106 - "gameplay/isle_old_quarry.gd"
Cohesion: 0.47
Nodes (8): _ground(), _millstone(), _place(), _quad(), _rock(), _tri(), _tuft(), populate()

### Community 107 - "gameplay/isle_trail_cart.gd"
Cohesion: 0.58
Nodes (8): _bar(), _box(), _mat(), _mesh(), _peg(), _rest_stone(), _wheel(), populate()

### Community 108 - "gameplay/sea_depth_markers.gd"
Cohesion: 0.36
Nodes (6): _bed(), _blade(), _ready(), _row(), _south_rim(), _v()

### Community 109 - "gameplay/south_terrace_art.gd"
Cohesion: 0.47
Nodes (7): _canopy(), _rack(), board(), box(), point(), populate(), set_level()

### Community 110 - "tests/hand_rapid_main_keys.gd"
Cohesion: 0.50
Nodes (7): _run(), barrier(), ck(), key(), mark(), settled(), wait_for()

### Community 111 - "tests/trade_market.gd"
Cohesion: 0.39
Nodes (6): _at(), _fail(), _intro_tail(), _place(), _process(), _step()

### Community 112 - "economy/isle_attractions.gd"
Cohesion: 0.43
Nodes (7): _rank(), arrival_bonus_percent(), can_upgrade(), normalize(), price(), requirements(), _resident_hint()

### Community 113 - "gameplay/isle_trails.gd"
Cohesion: 0.54
Nodes (7): _fork(), _place(), _sand_finish(), _spur(), _triangle(), _vert(), populate()

### Community 114 - "tests/harbor_world_action_keys.gd"
Cohesion: 0.46
Nodes (6): ck(), key(), place(), play(), run(), shoot()

### Community 115 - "tests/qa_cashier_pipe_sequence.gd"
Cohesion: 0.50
Nodes (6): ck(), flush_from_host(), key(), run(), sale_from_host(), waited()

### Community 116 - "tests/qa_guest_motion_rejoin.gd"
Cohesion: 0.43
Nodes (6): _run(), ck(), mark(), seen(), stage_jobs(), until()

### Community 117 - "tests/tool_progression_coop.gd"
Cohesion: 0.50
Nodes (6): _exercise(), _funded_state(), _place(), _require(), _run(), _wait_until()

### Community 118 - "gameplay/coast_dune_plants.gd"
Cohesion: 0.57
Nodes (6): _blade(), _clump(), _ready(), _row(), _spine(), _tri()

### Community 119 - "gameplay/inland_terraces.gd"
Cohesion: 0.71
Nodes (6): _at(), _ready(), _rock(), _shelf(), _shrub(), _tri()

### Community 120 - "tests/intro_sales_route.gd"
Cohesion: 0.52
Nodes (5): act(), ck(), go(), run(), verify_step()

### Community 121 - "tests/isle_photo_postcard_coop.gd"
Cohesion: 0.48
Nodes (5): _check(), _finish(), _look(), _run(), _wait_until()

### Community 122 - "tests/qa_merged_postcard_coop.gd"
Cohesion: 0.48
Nodes (5): _check(), _finish(), _look(), _run(), _wait_until()

### Community 123 - "tests/qa_work_island_wire.gd"
Cohesion: 0.48
Nodes (5): _run(), ck(), mark(), seen(), wait()

### Community 124 - "tests/scientist_pour.gd"
Cohesion: 0.48
Nodes (5): _fixture(), _require(), _run(), _seed(), _state()

### Community 125 - "tests/trade_player_jump.gd"
Cohesion: 0.57
Nodes (5): _geometry(), _jump_physics(), _run(), _wait_until(), check()

### Community 126 - "tests/workisle_water_service_loop.gd"
Cohesion: 0.62
Nodes (5): at(), check_pipe(), ck(), go(), key()

### Community 127 - "tests/grip_capture.gd"
Cohesion: 0.53
Nodes (4): _place(), _run(), _seek(), _still()

### Community 128 - "tests/hand_compass_main.gd"
Cohesion: 0.53
Nodes (4): _run(), ck(), key(), place()

### Community 129 - "tests/isle_photo_postcard_main.gd"
Cohesion: 0.53
Nodes (4): _check(), _place(), _press(), _run()

### Community 130 - "tests/qa_merged_postcard_main.gd"
Cohesion: 0.53
Nodes (4): _check(), _place(), _press(), _run()

### Community 132 - "gameplay/coast_lighthouse_rocks.gd"
Cohesion: 0.80
Nodes (4): _edge(), _ready(), _shard(), _tri()

### Community 133 - "gameplay/first_water_shift.gd"
Cohesion: 0.70
Nodes (4): _bearing(), _card(), _water_edge(), guide()

### Community 134 - "gameplay/island_events.gd"
Cohesion: 0.60
Nodes (3): _choose(), _roll(), step()

### Community 135 - "gameplay/island_region_logic.gd"
Cohesion: 0.40
Nodes (3): observe(), pick_event_anchor(), _island_observation()

### Community 136 - "gameplay/open_trails.gd"
Cohesion: 0.70
Nodes (4): _ready(), _ribbon(), _v(), rebuild()

### Community 137 - "tests/hand_rapid_selection.gd"
Cohesion: 0.60
Nodes (3): ck(), run(), until()

### Community 138 - "tests/isle_ferry_authority.gd"
Cohesion: 0.60
Nodes (3): _run(), require(), wait_for()

### Community 139 - "tests/room_code_e2e.gd"
Cohesion: 0.60
Nodes (3): _require(), _run(), _wait_until()

### Community 140 - "tests/trade_jump_input.gd"
Cohesion: 0.60
Nodes (3): _run(), ck(), key()

### Community 141 - "tests/trade_jump_visible_guest.gd"
Cohesion: 0.60
Nodes (3): _run(), ck(), wait_for()

### Community 142 - "tests/trade_water_invariants.gd"
Cohesion: 0.60
Nodes (3): _require(), _run(), _set_remaining()

### Community 143 - "tools/postcard_qa/postcard_downgrade_fixture.gd"
Cohesion: 0.70
Nodes (3): _hashes(), _run(), _stamp()

## Knowledge Gaps
- **39 isolated node(s):** `Rig`, `create_requested`, `resume_requested`, `join_requested`, `room_host_requested` (+34 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 389 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **13 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.