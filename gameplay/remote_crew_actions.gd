extends RefCounted
## Visual-only inference from adjacent authority commits. Snapshot rows for both
## crews, not raw input, camera/cargo interpolation, local keypress or movement.
const Ocean = preload("res://economy/ocean_volume.gd")
const NONE := 0
const SCOOP := 1
const POUR := 2

static func compare(before: PackedInt64Array, after: PackedInt64Array, player: int) -> int:
	# cargo[2], tank, exact ocean pair, performed sales, tier/kit[2].
	if before.size() != 10 or after.size() != 10 or (player != 0 and player != 1):
		return NONE
	if before[5] != after[5]:
		return NONE
	for i in range(6,10):
		if before[i] != after[i]:
			return NONE
	if before[1-player] != after[1-player]:
		return NONE
	var amount := after[player]-before[player]
	if amount == 0:
		return NONE
	var coarse := after[3]-before[3]
	if absi(coarse)>1:
		return NONE
	var ocean_delta := coarse*Ocean.ML_PER_KM3+after[4]-before[4]
	var tank_delta := after[2]-before[2]
	if amount > 0 and amount == ocean_delta and tank_delta == 0:
		return SCOOP
	if amount < 0 and tank_delta == -amount and ocean_delta == 0:
		return POUR
	return NONE
