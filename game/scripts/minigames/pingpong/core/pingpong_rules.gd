class_name PingpongRules
extends RefCounted
## Who wins a rally (PD-104): the state of one rally and the verdict on each thing the ball does. Pure: it is fed the
## events of PingpongSim in order and answers with the seat that wins the point, or NOBODY while play goes on.
##   a first bounce on the receiver's half: play on; a second one there: the striker's point;
##   a bounce on the striker's own half: the other seat's point (a serve's first bounce there is allowed when
##   `serve_own_bounce` is set);
##   the floor or out of the hall: the striker's point after a bounce on the receiver's half, else the other's;
##   the net: play on (the bounce that follows decides).
## Whether a seat may strike at all is `may_strike`: only the receiver, and only once the ball has bounced on its half.

const NOBODY := -1

var params: PingpongParams
## Who struck last, and how often the ball has bounced on the other half since.
var striker: int = NOBODY
var bounces: int = 0
## The stroke in flight is the serve, and whether it has had its bounce on the server's half.
var serving: bool = false
var own_bounced: bool = false
## Strokes of this rally.
var strokes: int = 0


func _init(match_params: PingpongParams) -> void:
	params = match_params


func begin() -> void:
	striker = NOBODY
	bounces = 0
	serving = false
	own_bounced = false
	strokes = 0


## Whether `seat` may strike the ball in a rally: it is the receiver, and the ball has bounced on its half.
func may_strike(seat: int) -> bool:
	return striker == 1 - seat and bounces > 0


## `seat` struck the ball.
func struck(seat: int) -> void:
	serving = striker == NOBODY
	striker = seat
	bounces = 0
	own_bounced = false
	strokes += 1


## The ball bounced on the half of `side`.
func bounced(side: int) -> int:
	if striker == NOBODY:
		return NOBODY
	if side == striker:
		if serving and params.serve_own_bounce and not own_bounced and bounces == 0:
			own_bounced = true
			return NOBODY
		return 1 - striker
	if serving and params.serve_own_bounce and not own_bounced:
		return 1 - striker
	bounces += 1
	return striker if bounces >= 2 else NOBODY


## The ball reached the floor or left the hall.
func lost() -> int:
	if striker == NOBODY:
		return NOBODY
	return striker if bounces >= 1 else 1 - striker


func snapshot() -> Array:
	return [striker, bounces, serving, own_bounced, strokes]


func restore(state: Array) -> void:
	striker = state[0]
	bounces = state[1]
	serving = state[2]
	own_bounced = state[3]
	strokes = state[4]
