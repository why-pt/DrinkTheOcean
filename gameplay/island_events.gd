extends RefCounted
## Pure, host-driven cosmetic scheduling. No Nodes, RPC, save writes or rewards.
## Caller supplies monotone ACTIVE world time and a tide stage (0 = high).
## Replicate this flat snapshot only when its ID changes, or to a joining client.

enum Kind { NONE, GULL_SWARM, WASHED_CRATE, TIDE_MESSAGE }
const BUCKET_MS := 30000
const START_GRACE_MS := 8000
const MAX_ELAPSED_MS := 9000000000000000
const EVENT_CHANCE_PERCENT := 45
const DEFAULT_SITES := {
	Kind.GULL_SWARM: Vector2(8.6, -11.2),
	Kind.WASHED_CRATE: Vector2(16.7, 7.8),
	Kind.TIDE_MESSAGE: Vector2(-14.6, 11.9)
}

var _seed := 0
var _sites := DEFAULT_SITES.duplicate()
var _bucket := -1
var _last_elapsed_ms := -1
var _current := {}

func configure(world_seed: int, sites: Dictionary = {}) -> void:
	_seed = world_seed
	_sites = DEFAULT_SITES.duplicate()
	for kind in DEFAULT_SITES:
		var point: Variant = sites.get(kind)
		if point is Vector2 and point.is_finite():
			_sites[kind] = point
	_bucket = -1
	_last_elapsed_ms = -1
	_current = {}

func step(elapsed_ms: int, tide_stage: int) -> Dictionary:
	if elapsed_ms < 0 or elapsed_ms > MAX_ELAPSED_MS or elapsed_ms < _last_elapsed_ms:
		return {}
	_last_elapsed_ms = elapsed_ms
	# Dividend stays within exact signed int64 range. Explicit floor avoids the
	# default integer-division warning without using float for IDs.
	@warning_ignore("integer_division")
	var bucket: int = elapsed_ms / BUCKET_MS
	if elapsed_ms < START_GRACE_MS:
		return {}
	if bucket != _bucket:
		_bucket = bucket
		_current = _choose(bucket, maxi(0, tide_stage))
	if _current.is_empty() or elapsed_ms >= int(_current["expires_at_ms"]):
		return {}
	if int(_current["kind"]) == Kind.TIDE_MESSAGE and tide_stage <= 0:
		_current = {}
		return {}
	return _current.duplicate()

func _choose(bucket: int, tide_stage: int) -> Dictionary:
	if _roll(bucket, "offer", 100) >= EVENT_CHANCE_PERCENT:
		return {}
	var choices: Array[int] = [Kind.GULL_SWARM, Kind.WASHED_CRATE]
	if tide_stage > 0:
		choices.append(Kind.TIDE_MESSAGE)
	var kind := choices[_roll(bucket, "kind", choices.size())]
	var title := ""
	var details := ""
	var lifetime_ms := 0
	match kind:
		Kind.GULL_SWARM:
			title = "Налёт чаек"
			details = "Чайки кружат над причалом."
			lifetime_ms = 12000
		Kind.WASHED_CRATE:
			title = "Ящик на берегу"
			details = "На песок вынесло пустой ящик."
			lifetime_ms = 17000
		Kind.TIDE_MESSAGE:
			title = "Бутылка на отмели"
			details = "Просьба вернуть океан до понедельника."
			lifetime_ms = 20000
	# Bucket is anchored to world time. No backfill when host jumps over a bucket.
	var first_ms := START_GRACE_MS if bucket == 0 else bucket * BUCKET_MS
	return {
		"id": bucket * 4 + kind,
		"kind": kind,
		"xz": _sites[kind],
		"title": title,
		"details": details,
		"expires_at_ms": first_ms + lifetime_ms
	}

func _roll(bucket: int, domain: String, count: int) -> int:
	@warning_ignore("integer_division")
	var cutoff: int = (256 / count) * count
	var nonce := 0
	while true:
		var data := "evrei-island-ambient-v1|%d|%d|%s|%d" % [_seed, bucket, domain, nonce]
		for byte in data.sha256_buffer():
			if byte < cutoff:
				return byte % count
		nonce += 1
	return 0
