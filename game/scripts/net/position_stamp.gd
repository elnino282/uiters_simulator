class_name PositionStamp
extends RefCounted
## Server side: when a member was at each position it reports, on the server's clock. The time comes with the position
## from the member's own clock, so it is only a hint for drawing (RemotePlayer): the speed limit (NetMovementRules) goes
## by the server's own time. The first time fixes how far the two clocks are apart, and later ones keep the member's own
## spacing, whatever the network does to it. A time that is not finite, not later than the last one or too far from the
## server's is not used: the position gets the server's time instead. Stamps only go up.

## A member's time may be this far (seconds) from the server's; further off its clock is measured anew.
const MAX_SKEW := 1.0
## The least a stamp is after the one before it (seconds).
const MIN_STEP := 0.001

## The last time the member sent, the server's clock minus the member's (NAN: not known yet), and the last stamp.
var _sent: float = -INF
var _apart: float = NAN
var _stamp: float = 0.0


## The stamp of a position sent at `sent_at` on the member's clock and taken in at `now` on the server's.
func take(sent_at: float, now: float) -> float:
	if not is_finite(sent_at) or sent_at <= _sent:
		return server_time(now)
	_sent = sent_at
	if is_nan(_apart) or absf(sent_at + _apart - now) > MAX_SKEW:
		_apart = now - sent_at
	return _next(sent_at + _apart, now)


## The stamp of a move the server makes itself at `now`.
func server_time(now: float) -> float:
	return _next(now, now)


## Many positions in one moment cannot push the stamps past MAX_SKEW ahead.
func _next(at: float, now: float) -> float:
	_stamp = minf(maxf(at, _stamp + MIN_STEP), maxf(now + MAX_SKEW, _stamp))
	return _stamp
