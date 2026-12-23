extends RefCounted
## Visual-only inference from adjacent authority commits. Snapshot rows for both
## crews, not raw input, camera/cargo interpolation, local keypress or movement.
const Ocean = preload("res://economy/ocean_volume.gd")
const NONE := 0
const SCOOP := 1
const POUR := 2
const COUNTER := 3
const VALVE := 4
const TERMINAL := 5
const SHOP := 6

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

# Only affirmative state transitions. Exactly one crew member must have been
# in legal interaction range at both adjacent receipts; a coalesced or ambiguous
# delta is deliberately silent. Autonomous pipe sales and wear are not gestures.
static func station(before:PackedInt64Array, after:PackedInt64Array, seat:int)->int:
	# till, wallet, served, pressure, filter, pipe-complete, ad rank,
	# personal vessel ranks[2], personal purchase masks[2].
	if before.size()!=11 or after.size()!=11 or seat not in [0,1]: return NONE
	var kind:=NONE
	if after[0]<before[0] and after[1]-before[1]==before[0]-after[0] and after[2]==before[2]:
		kind=COUNTER # withdraw till, never an automatic reward
	elif after[0]>before[0] and after[2]==before[2]+1 and before[5]==0 and after[5]==0:
		kind=COUNTER # a completed line can serve customers by itself: never infer in that case
	elif before[3]<100 and after[3]==100 and before[4]==after[4] and before[5]==1 and after[5]==1:
		kind=VALVE # wear only lowers pressure; a filter purchase also resets it, so disallow here
	elif after[6]==before[6]+1 and after[1]<before[1]:
		kind=TERMINAL
	elif after[1]<before[1] and (after[7+seat]==before[7+seat]+1 or (after[9+seat]!=before[9+seat] and (before[9+seat]|after[9+seat])==after[9+seat])):
		kind=SHOP
	return kind

static func isolated_actor(at:Vector2, other:Vector2, old_at:Vector2, old_other:Vector2, station_at:Vector2,radius:float)->bool:
	if not station_at.is_finite() or not at.is_finite() or not old_at.is_finite() or not other.is_finite() or not old_other.is_finite():return false
	return (at.distance_to(station_at)<=radius and old_at.distance_to(station_at)<=radius
		and other.distance_to(station_at)>radius+.18 and old_other.distance_to(station_at)>radius+.18)
