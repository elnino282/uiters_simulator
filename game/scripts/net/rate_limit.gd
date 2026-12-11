class_name RateLimit
extends RefCounted
## A token bucket per key (PD-058): each key may act `burst` times at once and then `per_second` times a second.
## The caller passes the time, so tests need no clock. Used by the piano relay (G7), friend requests (G10), chat
## and leaderboard requests (ServerScores).

var per_second: float
var burst: float
## key → [tokens, time of the last refill].
var _buckets: Dictionary = {}


func _init(rate_per_second: float, burst_size: float) -> void:
	per_second = rate_per_second
	burst = burst_size


## True, and one token spent, if `key` may act at time `now` (seconds).
func allow(key: Variant, now: float) -> bool:
	var bucket: Array = _buckets.get(key, [burst, now])
	var tokens := minf(burst, float(bucket[0]) + maxf(now - float(bucket[1]), 0.0) * per_second)
	var ok := tokens >= 1.0
	_buckets[key] = [tokens - 1.0 if ok else tokens, now]
	return ok


func forget(key: Variant) -> void:
	_buckets.erase(key)
