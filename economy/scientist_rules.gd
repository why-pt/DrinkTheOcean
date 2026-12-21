extends RefCounted

const TradeRules = preload("res://economy/trade_rules.gd")
const SCIENTIST_BUYER_INDEX := 6
const TARGET_MIN_ML := 701
const TARGET_MAX_ML := 799
const MAX_DRAFT_ERROR_ML := 50
const EXPERIMENT_PCT := 20

# Deterministic values are keyed by the saved world seed and absolute order,
# with separate domains for eligibility and exact volume. No draft is saved.
static func target_ml(world_seed: int, order_id: int) -> int:
	if order_id < 0 or _bucket(world_seed, order_id, "offer", 100) >= EXPERIMENT_PCT:
		return 0
	return TARGET_MIN_ML + _bucket(world_seed, order_id, "target", TARGET_MAX_ML - TARGET_MIN_ML + 1)

static func payout_units(target: int, poured: int) -> int:
	if target < TARGET_MIN_ML or target > TARGET_MAX_ML or poured < target - MAX_DRAFT_ERROR_ML or poured > target + MAX_DRAFT_ERROR_ML:
		return 0
	var error := absi(poured - target)
	var factor := 10 if error <= 1 else (5 if error <= 5 else (2 if error <= 10 else 1))
	return mini(poured, target) * TradeRules.PRICE_PER_ML * factor

static func _bucket(world_seed: int, order_id: int, domain: String, count: int) -> int:
	var nonce := 0
	while true:
		var message := "evrei-scientist-v1|%d|%d|%s|%d" % [world_seed, order_id, domain, nonce]
		# Count is 99 or 100; use two equal copies of every bucket per digest byte.
		for sample in message.sha256_buffer():
			if sample < count * 2:
				return sample % count
		nonce += 1
	return 0
