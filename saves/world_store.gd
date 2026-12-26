extends RefCounted

const Balance = preload("res://economy/balance.gd")
const TradeRules = preload("res://economy/trade_rules.gd")
const MarketGrowth = preload("res://economy/market_growth.gd")
const Tourism = preload("res://economy/island_tourism.gd")
const IslandInfrastructure = preload("res://economy/isle_infrastructure.gd")
const ScoopGear = preload("res://economy/isle_scoop_gear.gd")
const OddOrders = preload("res://economy/odd_orders.gd")
const Attractions = preload("res://economy/isle_attractions.gd")
const ResidentFerry = preload("res://economy/isle_resident_ferry.gd")
const FerryCycle = preload("res://economy/isle_ferry_cycle.gd")
const Postcard = preload("res://economy/isle_photo_postcard.gd")
const BuildLots = preload("res://economy/isle_build_lots.gd")
const DayClock = preload("res://gameplay/isle_day_clock.gd")
const Hand = preload("res://economy/hand_loadout.gd")
const Washer = preload("res://gameplay/washer/washer_state.gd")
const Wardrobe = preload("res://resort_wear/wardrobe.gd")
const UfoRaid = preload("res://events/ufo/ufo_raid.gd")
const Freight=preload("res://voyage/routes.gd")
const CURRENT_VERSION := 24 # Provisional isolated .18 paired generation
const RESIDENT_MAX_STYLE := 9
const RESIDENT_SHIP_MAX_LEVEL := 10
# Previous trade saves were in half-litres and whole tokens; classic never changes.
const OLD_TRADE_CAPS := [24, 48, 96]
const V6_TANK_CAPS_ML := [12000, 24000, 48000]
const V6_TILL_CAPS := [240000, 640000, 1280000]
# Freeze historic validation independently of the live upgrade tables.
const V11_TANK_CAPS_ML := [12000, 24000, 48000, 96000, 192000]
const V11_TILL_CAPS := [24, 64, 128, 256, 512]
const V11_TOOL_CAPS_ML := [500, 3000, 8000, 18000]
const V14_TOOL_CAPS_ML := [500, 3000, 8000, 18000, 32000, 48000, 72000, 100000, 140000, 200000]
const NEW_TRADE_QUOTA_ML := 120000
const OLD_TRADE_QUOTA_ML := 500000
const TOKEN_SUBUNITS := 10000
const OCEAN_TOTAL_KM3 := 1335000000
const OCEAN_ML_PER_KM3 := 1000000000000000
const OCEAN_WALLET_LIMIT := 9223372036854775806
# Room for active queue lookahead and incrementing the ticket without signed overflow.
const OCEAN_TICKET_LIMIT := 9000000000000000000
const ARRIVAL_MAX_VISIBLE := 3
const ARRIVAL_SLOT_WORK := 400000
const ARRIVAL_SNAPSHOT_VERSION := 1
const PHOTO_BOOST_MAX_MS := 60000
const PHOTO_EVENT_MAX_MS := 8000
const SURVEY_MASK_MAX := 15
const COURIER_DONE_MAX := 3
const DEFAULT_MARKET := {
	"stall": 0, "ad": 0, "route": -1, "built": 0, "filter": 0, "pressure": 100
}
var prefix: String
var revision := 0

func _init(path_prefix: String) -> void:
	prefix = path_prefix

func _path(copy: int) -> String:
	return "%s.v24.%d.save" % [prefix, copy]

func _v23_path(copy:int)->String:
	return "%s.v23.%d.save" % [prefix,copy]

func _has_v23()->bool:
	return FileAccess.file_exists(_v23_path(0)) or FileAccess.file_exists(_v23_path(1))

func _v22_path(copy:int)->String:
	return "%s.v22.%d.save" % [prefix,copy]

func _has_v22()->bool:
	return FileAccess.file_exists(_v22_path(0)) or FileAccess.file_exists(_v22_path(1))

func _v21_path(copy:int)->String:
	return "%s.v21.%d.save" % [prefix,copy]

func _has_v21()->bool:
	return FileAccess.file_exists(_v21_path(0)) or FileAccess.file_exists(_v21_path(1))

func _legacy_path(copy: int) -> String:
	return "%s.%d.save" % [prefix, copy]

func has_current_pair() -> bool:
	return FileAccess.file_exists(_path(0)) or FileAccess.file_exists(_path(1))

func occupied() -> bool:
	return has_current_pair() or _has_v23() or _has_v22() or _has_v21() or FileAccess.file_exists(_legacy_path(0)) or FileAccess.file_exists(_legacy_path(1))

func last_modified() -> int:
	var latest:=0
	var paths: Array = [_path(0),_path(1)] if has_current_pair() else ([_v23_path(0),_v23_path(1)] if _has_v23() else ([_v22_path(0),_v22_path(1)] if _has_v22() else ([_v21_path(0),_v21_path(1)] if _has_v21() else [_legacy_path(0),_legacy_path(1)])))
	for path:String in paths:
		if FileAccess.file_exists(path): latest=maxi(latest,FileAccess.get_modified_time(path))
	return latest

func _default_arrival(trade: bool, served_count: int) -> Dictionary:
	return {
		"version": ARRIVAL_SNAPSHOT_VERSION, "visible": ARRIVAL_MAX_VISIBLE if trade else 0,
		"work": 0, "photo_rate": 100, "photo_remaining_ms": 0,
		"last_sale": served_count - 1 if trade else -1
	}

func _valid_arrival(value: Variant, trade: bool, served_count: int, allow_photo: bool) -> bool:
	if not value is Dictionary or value.size() != 6:
		return false
	for key in ["version", "visible", "work", "photo_rate", "photo_remaining_ms", "last_sale"]:
		if not value.get(key) is int:
			return false
	if not trade:
		return value == _default_arrival(false, 0)
	if value.visible < 0 or value.visible > ARRIVAL_MAX_VISIBLE or value.work < 0 or value.work >= ARRIVAL_SLOT_WORK:
		return false
	if value.visible == ARRIVAL_MAX_VISIBLE and value.work != 0:
		return false
	if value.version != ARRIVAL_SNAPSHOT_VERSION:
		return false
	if value.photo_rate == 100:
		if value.photo_remaining_ms != 0:
			return false
	elif not allow_photo or value.photo_rate not in [130, 150] or value.photo_remaining_ms < 1 or value.photo_remaining_ms > PHOTO_BOOST_MAX_MS:
		return false
	return value.last_sale == served_count - 1

func _valid_market(value: Variant, trade: bool, version: int) -> bool:
	if not value is Dictionary or value.size() != DEFAULT_MARKET.size():
		return false
	for key in DEFAULT_MARKET:
		if not value.get(key) is int:
			return false
	if not trade:
		return value == DEFAULT_MARKET
	if version >= 14:
		if value.stall < 0 or value.stall >= MarketGrowth.STALL_NAMES.size() or value.ad < 0 or value.ad > MarketGrowth.AD_PRICES.size():
			return false
		if value.ad > 0 and value.stall < MarketGrowth.AD_REQUIRED_STALL[value.ad - 1]:
			return false
	else:
		if value.stall < 0 or value.stall > 2 or value.ad < 0 or value.ad > 3:
			return false
		if (value.ad > 0 and value.stall < 1) or (value.ad == 3 and value.stall < 2):
			return false
	if value.route < -1 or value.route > 1 or value.built < 0 or value.built > 4:
		return false
	if value.route == -1 and value.built != 0:
		return false
	var max_filter: int = MarketGrowth.FILTER_PRICES.size() if version >= 14 else 2
	if value.filter < 0 or value.filter > max_filter or (value.filter != 0 and value.built < 4):
		return false
	if version >= 14 and value.filter > 0 and value.stall < MarketGrowth.FILTER_REQUIRED_STALL[value.filter - 1]:
		return false
	return value.pressure >= 0 and value.pressure <= 100

func _valid_tourism(value: Variant, trade: bool) -> bool:
	if not value is Dictionary or value.size() != Tourism.KEYS.size():
		return false
	for kind: String in Tourism.KEYS:
		var rank: Variant = value.get(kind)
		if not rank is int or rank < 0 or rank > Tourism.MAX_RANK or (not trade and rank != 0):
			return false
	for kind: String in Tourism.KEYS:
		var rank: int = value[kind]
		if rank > 0 and value.port < Tourism.required_port(kind, rank - 1):
			return false
	return true

func _valid_resort(value: Variant, credits: Variant, trade: bool) -> bool:
	if not value is Dictionary or value.size() != IslandInfrastructure.KEYS.size():
		return false
	if not credits is int or credits < 0 or credits > IslandInfrastructure.MAX_CREDITS or (not trade and credits != 0):
		return false
	for kind: String in IslandInfrastructure.KEYS:
		var rank: Variant = value.get(kind)
		if not rank is int or rank < 0 or rank > IslandInfrastructure.MAX_RANK or (not trade and rank != 0):
			return false
	return true


func _valid_scoop_gear(masks: Variant, equipped: Variant, tiers: Array, trade: bool) -> bool:
	if not masks is Array or masks.size() != 2 or not equipped is Array or equipped.size() != 2:
		return false
	for i in 2:
		var mask: Variant = masks[i]
		var kit: Variant = equipped[i]
		if not mask is int or mask < 0 or mask > ScoopGear.MAX_MASK:
			return false
		if not kit is int or kit < 0 or kit > ScoopGear.MAX_ID:
			return false
		if not trade and (mask != 0 or kit != 0):
			return false
		if not ScoopGear.can_equip(mask, tiers[i], kit):
			return false
	return true


func _valid_odd_orders(value: Variant, trade: bool) -> bool:
	if not value is Dictionary or value.size() != 2:
		return false
	var bulk: Variant = value.get("bulk_ml")
	var timed_done: Variant = value.get("timed_done")
	if not bulk is int or bulk < 0 or bulk > OddOrders.BULK_TARGET_ML or not timed_done is bool:
		return false
	return trade or (bulk == 0 and not timed_done)


func _valid_attractions(value: Variant, residents: Variant, ship_level: Variant, trade: bool, tourism: Dictionary) -> bool:
	if not value is Dictionary or value.size() != Attractions.KEYS.size():
		return false
	for kind: String in Attractions.KEYS:
		var rank: Variant = value.get(kind)
		if not rank is int or rank < 0 or rank > Attractions.MAX_RANK or (not trade and rank != 0):
			return false
	if not ship_level is int or ship_level < 0 or ship_level > RESIDENT_SHIP_MAX_LEVEL or (not trade and ship_level != 0):
		return false
	var bed_limit := ResidentFerry.resident_capacity(tourism) if trade else 0
	if not residents is Array or residents.size() > bed_limit:
		return false
	for style in residents:
		if not style is int or style < 0 or style > RESIDENT_MAX_STYLE:
			return false
	return true


func _read(path: String, max_water: int) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() < 8 or file.get_length() > 8192:
		return {}
	# FileAccess.store_var writes a length prefix. Reject truncated copies
	# before get_var can report a decode error while listing available worlds.
	var payload_length := file.get_32()
	if payload_length < 4 or payload_length != file.get_length() - 4:
		return {}
	file.seek(0)
	var state = file.get_var(false)
	if not state is Dictionary or not state.get("version") is int or state.version < 1 or state.version > CURRENT_VERSION:
		return {}
	if state.version<24 and file.get_length()>4096:return {}
	if state.version >= 3 and not state.get("pump_built") is bool:
		return {}
	var trade := false
	var trade_v6 := false
	if state.version >= 5:
		if not state.get("trade_mode") is bool:
			return {}
		trade = state.trade_mode
		trade_v6 = trade and state.version >= 6
		for key in ["tank_units", "tank_level", "register_tokens", "served_count"]:
			if not state.get(key) is int or state[key] < 0:
				return {}
		var caps: Array = OLD_TRADE_CAPS
		if trade_v6:
			caps = TradeRules.TANK_CAPACITIES_ML if state.version >= 14 else (V11_TANK_CAPS_ML if state.version >= 11 else V6_TANK_CAPS_ML)
		if state.tank_level >= caps.size() or state.tank_units > caps[state.tank_level]:
			return {}
		if state.version == 5 and (state.register_tokens > state.served_count or state.served_count > max_water):
			return {}
		if not trade and (state.tank_units != 0 or state.tank_level != 0 or state.register_tokens != 0 or state.served_count != 0):
			return {}
	if state.version >= 6:
		for key in ["trade_quota_ml", "register_level"]:
			if not state.get(key) is int or state[key] < 0:
				return {}
		for key in ["intro_grant_paid", "trade_intro_enabled"]:
			if not state.get(key) is bool:
				return {}
		if trade:
			var new_caps: bool = state.version >= 11
			var till_caps: Array = TradeRules.TILL_CAPACITIES if state.version >= 14 else (V11_TILL_CAPS if new_caps else V6_TILL_CAPS)
			if state.trade_quota_ml not in [NEW_TRADE_QUOTA_ML, OLD_TRADE_QUOTA_ML] or state.register_level >= till_caps.size():
				return {}
			# Older tills were unbounded. Preserve cash at migration, then allow collection
			# but no further sales while the live till is above its selected capacity.
			var till_limit: int = till_caps[state.register_level] * TOKEN_SUBUNITS if new_caps else till_caps[state.register_level]
			if state.trade_quota_ml == OLD_TRADE_QUOTA_ML:
				till_limit = maxi(till_limit, max_water * TOKEN_SUBUNITS) if new_caps else max_water * TOKEN_SUBUNITS
			var ticket_limit: int = OCEAN_TICKET_LIMIT if state.version >= 8 else state.trade_quota_ml
			if state.register_tokens > till_limit or state.served_count > ticket_limit:
				return {}
			if state.trade_intro_enabled != (state.trade_quota_ml == NEW_TRADE_QUOTA_ML):
				return {}
			if state.intro_grant_paid != (not state.trade_intro_enabled or state.served_count >= 4):
				return {}
		elif state.trade_quota_ml != 0 or state.register_level != 0 or state.intro_grant_paid or state.trade_intro_enabled:
			return {}
	if state.version >= 7:
		for key in ["event_seed", "event_order_id", "event_kind", "event_outcome", "event_remaining_ms"]:
			if not state.get(key) is int:
				return {}
		if state.event_seed < 0 or state.event_seed > 2147483647:
			return {}
		var mask := 0
		if state.version >= 10:
			if not state.get("photo_participants_mask") is int or state.photo_participants_mask < 0 or state.photo_participants_mask > 3:
				return {}
			mask = state.photo_participants_mask
		if state.event_order_id < -1 or state.event_outcome not in [-1, 0, 1, 2, 3] or state.event_remaining_ms < 0 or state.event_remaining_ms > 10000:
			return {}
		match state.event_kind:
			0:
				if state.event_order_id != -1 or state.event_outcome != -1 or state.event_remaining_ms != 0 or mask != 0:
					return {}
			1:
				if state.version < 10 or not trade or state.event_order_id < 0 or state.event_order_id >= state.served_count or state.event_outcome != -1 or state.event_remaining_ms == 0 or state.event_remaining_ms > PHOTO_EVENT_MAX_MS:
					return {}
			2:
				if not trade or state.event_order_id < 0 or state.event_order_id >= state.served_count or state.event_outcome < 0 or state.event_remaining_ms == 0 or mask != 0:
					return {}
			_:
				return {}
		if not trade and state.event_seed != 0:
			return {}
	if state.version >= 8:
		for key in ["ocean_used_km3", "ocean_used_ml"]:
			if not state.get(key) is int or state[key] < 0:
				return {}
		if state.ocean_used_km3 > OCEAN_TOTAL_KM3 or state.ocean_used_ml >= OCEAN_ML_PER_KM3:
			return {}
		if state.ocean_used_km3 == OCEAN_TOTAL_KM3 and state.ocean_used_ml != 0:
			return {}
		if not trade and (state.ocean_used_km3 != 0 or state.ocean_used_ml != 0):
			return {}
	if state.version >= 9 and not _valid_arrival(state.get("arrival_snapshot"), trade, state.served_count, state.version >= 10):
		return {}
	if state.version >= 12 and not _valid_market(state.get("market"), trade, state.version):
		return {}
	if state.version >= 13:
		if not state.get("survey_mask") is int or state.survey_mask < 0 or state.survey_mask > SURVEY_MASK_MAX:
			return {}
		if not state.get("courier_done") is int or state.courier_done < 0 or state.courier_done > COURIER_DONE_MAX:
			return {}
		if not trade and (state.survey_mask != 0 or state.courier_done != 0):
			return {}
	if state.version >= 15 and not _valid_tourism(state.get("tourism"), trade):
		return {}
	if state.version >= 16 and not _valid_resort(state.get("resort"), state.get("resort_credits"), trade):
		return {}
	var tool_caps: Array = TradeRules.TOOL_CAPACITIES_ML if state.version >= 17 else (V14_TOOL_CAPS_ML if state.version >= 14 else V11_TOOL_CAPS_ML)
	if state.version >= 11:
		if not state.get("trade_tool_tiers") is Array or state.trade_tool_tiers.size() != 2:
			return {}
		for tier in state.trade_tool_tiers:
			if not tier is int or tier < 0 or tier >= tool_caps.size() or (not trade and tier != 0):
				return {}
	if state.version >= 17 and not _valid_scoop_gear(state.get("scoop_masks"), state.get("scoop_equipped"), state.trade_tool_tiers, trade):
		return {}
	if state.version >= 22 and not Hand.validate(state.get("hand_layout"),state.scoop_masks,state.trade_tool_tiers,state.scoop_equipped):
		return {}
	if state.version >= 18 and not _valid_odd_orders(state.get("odd_orders"), trade):
		return {}
	if state.version >= 19 and not _valid_attractions(state.get("attractions"), state.get("residents"), state.get("resident_ship_level"), trade, state.tourism):
		return {}
	if state.version >= 19:
		var spicy: Variant = state.get("spicy_stall_level")
		if not spicy is int or spicy < 0 or spicy > 10 or (not trade and spicy != 0):
			return {}
	if state.version >= 20:
		if not BuildLots.valid_state(state.get("plot_lots"), trade):
			return {}
		for plot_id in BuildLots.PLOT_COUNT:
			if int(state.plot_lots[plot_id]) > BuildLots.RAW and not BuildLots.surveyed(plot_id, state.survey_mask):
				return {}
		# Early v20 and all earlier saves can legitimately lack this key.
		# A malformed present state must fall back to the alternate copy.
		if state.has("ferry_state") and FerryCycle.decode_state(state.ferry_state, state.residents.size(), state.tourism, state.resident_ship_level).is_empty():
			return {}
	if state.version >= 24:
		if not Freight.valid_anchor(state.get("freight_berth_v1")):return {}
		if not trade and state.freight_berth_v1!=Freight.initial_anchor():return {}
		if not Freight.valid(state.get("sea_freight_v1")) or (not trade and state.sea_freight_v1!=Freight.initial()):return {}
	if state.version >= 21 and (not Postcard.valid_mask(state.get("postcard_mask")) or (not trade and state.postcard_mask != 0)):
		return {}
	# The independent clock coordinate may be absent from older or early
	# v21 snapshots. Do not materialize the default in the verified writer.
	if (state.version >= 23 and trade and not Washer.valid_save(state.get(Washer.SAVE))) or (state.has(Washer.SAVE) and (not trade or not Washer.valid_save(state[Washer.SAVE]))):
		return {}
	if (state.version >= 24 and trade and not Wardrobe.valid(state.get(Wardrobe.KEY))) or (state.has(Wardrobe.KEY) and (not trade or not Wardrobe.valid(state.get(Wardrobe.KEY)))):
		return {}
	if state.has(UfoRaid.SAVE) and (not trade or not UfoRaid.valid_calendar(state[UfoRaid.SAVE])):
		return {}
	if state.has("day_clock_ms") and (not trade or not DayClock.valid_ms(state.day_clock_ms)):
		return {}
	if state.version >= 4:
		for key in ["buckets", "cargo"]:
			if not state.get(key) is Array or state[key].size() != 2:
				return {}
		for i in 2:
			if not state.buckets[i] is bool or not state.cargo[i] is int:
				return {}
			var cargo_limit: int
			if trade and state.version >= 11:
				var tier: int = state.trade_tool_tiers[i]
				if state.buckets[i] != (tier > 0):
					return {}
				cargo_limit = ScoopGear.capacity_ml(tool_caps[tier], state.scoop_equipped[i]) if state.version >= 17 else tool_caps[tier]
			elif trade_v6:
				cargo_limit = 3000 if state.buckets[i] else 500
			else:
				cargo_limit = Balance.BUCKET_CAPACITY if state.buckets[i] else (1 if trade else 0)
			if state.cargo[i] < 0 or state.cargo[i] > cargo_limit:
				return {}
	if state.version >= 2:
		var profile = state.get("guest_profile")
		if not profile is String or (profile != "" and not preload("res://saves/player_profile.gd").valid(profile)):
			return {}
	for key in ["revision", "water", "tokens"]:
		if not state.get(key) is int or state[key] < 0:
			return {}
	var water_limit: int = state.trade_quota_ml if trade_v6 else max_water
	# v7 can pay up to x10 for exact pours; keep pre-v7 validation unchanged.
	var unit_ceiling := 200 if state.version >= 7 else 60
	var token_limit: int = max_water
	if trade_v6:
		token_limit = OCEAN_WALLET_LIMIT if state.version >= 8 else state.trade_quota_ml * unit_ceiling + 8 * TOKEN_SUBUNITS
	if state.revision < 1 or state.revision >= 9223372036854775807 or state.water > water_limit or state.tokens > token_limit:
		return {}
	for key in ["fullness", "cups"]:
		if not state.get(key) is Array or state[key].size() != 2:
			return {}
	for i in 2:
		if not state.cups[i] is bool or not state.fullness[i] is int:
			return {}
		if state.fullness[i] < 0 or state.fullness[i] > Balance.CAPACITY:
			return {}
	if state.version < 6:
		state.trade_quota_ml = OLD_TRADE_QUOTA_ML if trade else 0
		state.register_level = 0
		state.intro_grant_paid = trade
		state.trade_intro_enabled = false
		if trade:
			state.water *= 500
			state.cargo = [state.cargo[0] * 500, state.cargo[1] * 500]
			state.tank_units *= 500
			state.tokens *= TOKEN_SUBUNITS
			state.register_tokens *= TOKEN_SUBUNITS
	if state.version < 7:
		# Stable for the save slot, independent of world revision or which mirror wins.
		state.event_seed = maxi(1, prefix.hash() & 2147483647) if trade else 0
		state.event_order_id = -1
		state.event_kind = 0
		state.event_outcome = -1
		state.event_remaining_ms = 0
	if state.version < 8:
		# Legacy quotas were local snapshots, never a global ocean cap. The
		# normalized old draw amount already includes cargo and tank transfers.
		state.ocean_used_km3 = 0
		state.ocean_used_ml = state.trade_quota_ml - state.water if trade else 0
	if state.version < 9:
		state.arrival_snapshot = _default_arrival(trade, state.get("served_count", 0))
	if state.version < 10:
		state.photo_participants_mask = 0
	if state.version < 11:
		state.trade_tool_tiers = [int(state.buckets[0]), int(state.buckets[1])] if trade else [0, 0]
	if state.version < 12:
		state.market = DEFAULT_MARKET.duplicate()
	if state.version < 13:
		state.survey_mask = 0
		state.courier_done = 0
	if state.version < 15:
		state.tourism = Tourism.initial()
	if state.version < 16:
		state.resort = IslandInfrastructure.initial()
		state.resort_credits = 0
	if state.version < 17:
		state.scoop_masks = [0, 0]
		state.scoop_equipped = [0, 0]
	if state.version < 18:
		state.odd_orders = OddOrders.initial()
	if state.version < 19:
		state.attractions = Attractions.initial()
		state.residents = []
		state.resident_ship_level = 0
		state.spicy_stall_level = 0
	if state.version < 20:
		state.plot_lots = BuildLots.initial()
		state.erase("ferry_state") # Legacy files never carried a live manifest.
	if state.version < 21:
		state.postcard_mask = 0
	return state

func load_latest(max_water: int) -> Dictionary:
	var latest := {}
	# Slot generations never overwrite one another. Only use the newest
	# existing generation; don't silently resurrect an older playthrough.
	var generation:=24 if has_current_pair() else (23 if _has_v23() else (22 if _has_v22() else (21 if _has_v21() else 0)))
	for i in 2:
		var file := _path(i) if generation==24 else (_v23_path(i) if generation==23 else (_v22_path(i) if generation==22 else (_v21_path(i) if generation==21 else _legacy_path(i))))
		if FileAccess.file_exists(file):
			var candidate:=_read(file,max_water)
			var version:=int(candidate.get("version",0))
			if (version==generation if generation>0 else version<21) and candidate.get("revision",0)>latest.get("revision",0):
				latest=candidate
	revision = latest.get("revision", 0)
	return latest

func save_world(session: Node) -> bool:
	var ferry_state := FerryCycle.encode_state(FerryCycle.start(), 0, Tourism.initial(), 0)
	if session.trade_mode:
		ferry_state = FerryCycle.encode_state(session.ferry_cycle, session.residents.size(), session.tourism, session.resident_ship_level)
	if ferry_state.is_empty():
		return false
	var first_migrated := not has_current_pair() and (_has_v23() or _has_v22() or _has_v21() or FileAccess.file_exists(_legacy_path(0)) or FileAccess.file_exists(_legacy_path(1)))
	var next := revision + 1
	var path := _path(next % 2)
	var pending := path + ".tmp"
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if not file:
		return false
	# A save at the exact expiration edge stores the canonical absent event,
	# even if the host has not sent the cosmetic clear notification yet.
	var expired: bool = session.event_remaining_ms == 0
	var tiers: Array = [session.trade_tool_tier(0), session.trade_tool_tier(1)] if session.trade_mode else [0, 0]
	var bucket_bits: Array = [tiers[0] > 0, tiers[1] > 0] if session.trade_mode else session.buckets
	var state := {"version": CURRENT_VERSION, "hand_layout": Hand.pack(session._hands), "trade_mode": session.trade_mode, "trade_tool_tiers": tiers,
		"market": session.market.duplicate() if session.trade_mode else DEFAULT_MARKET.duplicate(),
		"tourism": session.tourism.duplicate() if session.trade_mode else Tourism.initial(),
		"resort": session.resort.duplicate() if session.trade_mode else IslandInfrastructure.initial(),
		"resort_credits": session.resort_credits if session.trade_mode else 0,
		"scoop_masks": session.scoop_masks.duplicate() if session.trade_mode else [0, 0],
		"scoop_equipped": session.scoop_equipped.duplicate() if session.trade_mode else [0, 0],
		# Progress and completion survive; in-flight timed attempts never do.
		"odd_orders": session.odd_orders.duplicate() if session.trade_mode else OddOrders.initial(),
		"attractions": session.attractions.duplicate() if session.trade_mode else Attractions.initial(),
		"residents": session.residents.duplicate() if session.trade_mode else [],
		"resident_ship_level": session.resident_ship_level if session.trade_mode else 0,
		"ferry_state": ferry_state,
		"spicy_stall_level": session.spicy_stall_level if session.trade_mode else 0,
		# Only completed island activities survive a restart, never an active contract.
		"survey_mask": session.survey_mask if session.trade_mode else 0,
		"plot_lots": session.plot_lots.duplicate() if session.trade_mode else BuildLots.initial(),
		"postcard_mask": session.postcard_mask() if session.trade_mode else 0,
		"courier_done": session.courier_done if session.trade_mode else 0,
		"photo_participants_mask": 0 if expired else session.photo_participants_mask,
		"arrival_snapshot": session.arrival_snapshot if session.trade_mode else _default_arrival(false, 0),
		"ocean_used_km3": session.ocean_used_km3, "ocean_used_ml": session.ocean_used_ml,
		"event_seed": session.event_seed, "event_order_id": -1 if expired else session.event_order_id,
		"event_kind": 0 if expired else session.event_kind, "event_outcome": -1 if expired else session.event_outcome,
		"event_remaining_ms": session.event_remaining_ms,
		"trade_quota_ml": session.trade_quota_ml, "register_level": session.register_level,
		"intro_grant_paid": session.intro_grant_paid, "trade_intro_enabled": session.trade_intro_enabled,
		"tank_units": session.tank_units, "tank_level": session.tank_level,
		"register_tokens": session.register_tokens, "served_count": session.served_count, "buckets": bucket_bits, "cargo": session.cargo,
		"pump_built": session.pump_built, "guest_profile": session.guest_profile, "revision": next, "water": session.water,
		"tokens": session.tokens, "fullness": session.fullness, "cups": session.cups}
	if session.trade_mode and session.has_method("day_clock_save_ms"):
		state.day_clock_ms = int(session.call("day_clock_save_ms"))
	if session.trade_mode and session.has_method("washer_save"):
		state[Washer.SAVE] = session.call("washer_save")
	if session.trade_mode and session.has_method("costume_save"):
		state[Wardrobe.KEY]=session.call("costume_save")
	if session.trade_mode and session.has_method("ufo_save_calendar"):
		var calendar: Array = session.call("ufo_save_calendar")
		if not calendar.is_empty():
			state[UfoRaid.SAVE] = calendar
	state["freight_berth_v1"] = session.freight.anchor() if session.trade_mode else Freight.initial_anchor()
	state["sea_freight_v1"] = session.freight.ledger.duplicate() if session.trade_mode else Freight.initial()
	file.store_var(state)
	file.close()
	if _read(pending, session.START_WATER) != state:
		return false
	if DirAccess.rename_absolute(pending, path) != OK:
		return false
	revision = next
	# On the FIRST successful migration both new mirrors start at the same
	# checked state. If only that first write existed, a torn next launch
	# could otherwise hide a perfectly good older-generation island.
	if first_migrated:
		var mirror:=_path(1-next%2)
		var stage:=mirror+".tmp"
		if DirAccess.copy_absolute(path,stage)!=OK or _read(stage,session.START_WATER)!=state or DirAccess.rename_absolute(stage,mirror)!=OK:
			push_warning("Новый сейв записан, но резервную копию создать не удалось. Старый сейв оставлен без изменений.")
	return true
