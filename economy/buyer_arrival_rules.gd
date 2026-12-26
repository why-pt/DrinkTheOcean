extends RefCounted

const Growth = preload("res://economy/market_growth.gd")
const Tourism = preload("res://economy/island_tourism.gd")
const Infrastructure = preload("res://economy/isle_infrastructure.gd")
const Attractions = preload("res://economy/isle_attractions.gd")
const SpicyFood = preload("res://economy/isle_spicy_food.gd")
const Wardrobe=preload("res://resort_wear/wardrobe.gd")
const MAX_VISIBLE := 3
const SLOT_BASE_MS := 4000
const PHOTO_DURATION_MS := 60000
const RATE_NORMAL := 100
const RATE_SOLO := 130
const RATE_COOP := 150
const SLOT_WORK := SLOT_BASE_MS * RATE_NORMAL
const MAX_STEP_WORK_MS := SLOT_BASE_MS * MAX_VISIBLE

# The host persists this snapshot. `last_sale` is the latest order whose sale
# already used a queue vacancy; start from served_count - 1 when migrating.
static func initial(served_count := 0, visible := MAX_VISIBLE) -> Dictionary:
	return {
		"visible": clampi(visible, 0, MAX_VISIBLE),
		"work": 0,
		"photo_rate": RATE_NORMAL,
		"photo_remaining_ms": 0,
		"last_sale": maxi(0, served_count) - 1
	}

# Only call after committing a paid sale. Sequential IDs prevent a duplicate,
# missing or speculative sale from consuming a second slot.
static func after_sale(snapshot: Dictionary, order_id: int) -> Dictionary:
	var next := snapshot.duplicate()
	if order_id != int(next.last_sale) + 1 or int(next.visible) <= 0:
		return next
	next.last_sale = order_id
	next.visible = int(next.visible) - 1
	return next

# The photo event decides participant count and invokes this once. Refreshing
# cannot stack rates or downgrade an existing stronger photo.
static func photo_completed(snapshot: Dictionary, participants: int) -> Dictionary:
	var next := snapshot.duplicate()
	if participants == 1 or participants == 2:
		var proposed := RATE_COOP if participants == 2 else RATE_SOLO
		next.photo_rate = maxi(int(next.photo_rate), proposed)
		next.photo_remaining_ms = PHOTO_DURATION_MS
	return next

# Active-host time only. Existing work is retained as-is: time before activation
# or after expiry runs at baseline. Time while full never banks new arrivals.
static func advance(snapshot: Dictionary, elapsed_ms: int, advertising_percent := RATE_NORMAL, cleanliness_floor: int = RATE_NORMAL) -> Dictionary:
	var next := snapshot.duplicate()
	var elapsed := maxi(0, elapsed_ms)
	var boosted_ms := mini(elapsed, int(next.photo_remaining_ms))
	var base_ms := elapsed - boosted_ms
	var work := int(next.work)
	if int(next.visible) < MAX_VISIBLE:
		# Even from an empty queue, at most three baseline slots can be filled.
		# Bounding each contribution also avoids multiplying an untrusted int64 delta.
		var rate := clampi(advertising_percent,clampi(cleanliness_floor,96,RATE_NORMAL), Growth.MAX_AD_ARRIVAL_PERCENT + Tourism.MAX_BONUS_PERCENT + Infrastructure.MAX_ARRIVAL_BONUS_PERCENT + Attractions.MAX_ARRIVAL_BONUS_PERCENT + SpicyFood.MAX_ARRIVAL_BONUS_PERCENT + Wardrobe.MAX_BONUS_POINTS)
		@warning_ignore("integer_division")
		var gained := (mini(boosted_ms, MAX_STEP_WORK_MS) * int(next.photo_rate) + mini(base_ms, MAX_STEP_WORK_MS) * RATE_NORMAL) * rate / RATE_NORMAL
		work += gained
		while work >= SLOT_WORK and int(next.visible) < MAX_VISIBLE:
			next.visible = int(next.visible) + 1
			work -= SLOT_WORK
	next.work = work if int(next.visible) < MAX_VISIBLE else 0
	next.photo_remaining_ms = int(next.photo_remaining_ms) - boosted_ms
	if int(next.photo_remaining_ms) == 0:
		next.photo_rate = RATE_NORMAL
	return next
