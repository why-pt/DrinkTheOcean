extends RefCounted

enum EventKind { NONE, TOURIST_PHOTO, KID_GIFT }
enum GiftOutcome { INVALID = -1, HAPPY_EXIT, PARENTS, FOUND_TOKEN, SPLASH }

const TOURIST_BUYER_INDEX := 0
const KID_BUYER_INDEX := 8

# Do not change the v1 domain labels once a save uses these rolls.
static func event_for_order(world_seed: int, order_id: int, buyer_index: int, after_intro: bool) -> int:
	if not after_intro or order_id < 0:
		return EventKind.NONE
	if buyer_index == TOURIST_BUYER_INDEX and _roll_percent(world_seed, order_id, "tourist-photo/offer") < 15:
		return EventKind.TOURIST_PHOTO
	if buyer_index == KID_BUYER_INDEX and _roll_percent(world_seed, order_id, "kid-gift/offer") < 25:
		return EventKind.KID_GIFT
	return EventKind.NONE

# Call only after the host has verified and accepted the matching gift offer.
static func kid_gift_outcome(world_seed: int, order_id: int) -> int:
	if order_id < 0:
		return GiftOutcome.INVALID
	var roll := _roll_percent(world_seed, order_id, "kid-gift/outcome")
	if roll < 50:
		return GiftOutcome.HAPPY_EXIT
	if roll < 75:
		return GiftOutcome.PARENTS
	if roll < 90:
		return GiftOutcome.FOUND_TOKEN
	return GiftOutcome.SPLASH

static func _roll_percent(world_seed: int, order_id: int, domain: String) -> int:
	var nonce := 0
	while true:
		var message := "evrei-buyer-event-v1|%d|%d|%s|%d" % [world_seed, order_id, domain, nonce]
		# Discard 200..255 so each percentage bucket has exactly two source values.
		for sample in message.sha256_buffer():
			if sample < 200:
				return sample % 100
		nonce += 1
	return 0
