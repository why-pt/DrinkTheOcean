extends RefCounted

# 1 km³ = (1,000 m)^3 = 10^9 m³ = 10^15 mL. Do not combine the
# whole-ocean pair into one int64 or use floating-point for transactions.
const TOTAL_KM3 := 1335000000
const ML_PER_KM3 := 1000000000000000

static func available_bounded_ml(used_km3: int, used_ml: int) -> int:
	if used_km3 >= TOTAL_KM3:
		return 0
	if used_km3 == TOTAL_KM3 - 1:
		return ML_PER_KM3 - used_ml
	return ML_PER_KM3

# Accept a canonical pair. Signed delta is clamped to at most one km³ and
# available/used water. The game's actual transfers are at container scale.
static func change_used(used_km3: int, used_ml: int, delta_ml: int) -> Array[int]:
	var delta := clampi(delta_ml, -ML_PER_KM3, available_bounded_ml(used_km3, used_ml))
	var remainder := used_ml + delta
	if remainder < 0:
		if used_km3 == 0:
			return [0, 0]
		return [used_km3 - 1, ML_PER_KM3 + remainder]
	if remainder >= ML_PER_KM3:
		return [used_km3 + 1, remainder - ML_PER_KM3]
	return [used_km3, remainder]

static func preview_removed_ml(used_km3: int, used_ml: int, quota_ml: int) -> int:
	return quota_ml if used_km3 > 0 else mini(used_ml, quota_ml)
