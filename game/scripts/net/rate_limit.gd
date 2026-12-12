class_name RateLimit
extends RefCounted
## A token bucket per key (PD-058): each key may act `burst` times at once and then `per_second` times a second.
## The caller passes the time, so tests need no clock. Used by the piano relay (G7), friend requests (G10), chat
## and leaderboard requests (ServerScores), and NetServer's join, login and database-request limits (SEC-M6).
## A bucket that has filled up again is dropped (it acts as a new one), so keys that stop acting age out by themselves.

var per_second: float
var burst: float
## key → [tokens, time of the last refill].
var _buckets: Dictionary = {}
## When the full buckets were last dropped.
var _pruned_at: float = -INF


func _init(rate_per_second: float, burst_size: float) -> void:
	per_second = rate_per_second
	burst = burst_size


## True, and one token spent, if `key` may act at time `now` (seconds).
func allow(key: Variant, now: float) -> bool:
	_prune(now)
	var tokens := _tokens(key, now)
	var ok := tokens >= 1.0
	_buckets[key] = [tokens - 1.0 if ok else tokens, now]
	return ok


## True if `key` could act at time `now`; spends nothing (a check before costly work, the token spent after it).
func has_token(key: Variant, now: float) -> bool:
	return _tokens(key, now) >= 1.0


func forget(key: Variant) -> void:
	_buckets.erase(key)


func _tokens(key: Variant, now: float) -> float:
	var bucket: Array = _buckets.get(key, [burst, now])
	return minf(burst, float(bucket[0]) + maxf(now - float(bucket[1]), 0.0) * per_second)


## At most once per the time a bucket takes to fill, drops the buckets that are full again.
func _prune(now: float) -> void:
	if per_second <= 0.0 or now - _pruned_at < burst / per_second:
		return
	_pruned_at = now
	for key: Variant in _buckets.keys():
		if _tokens(key, now) >= burst:
			_buckets.erase(key)
