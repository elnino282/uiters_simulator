class_name MatchRules
extends RefCounted
## Rules of the versus match (G8, BASKETBALL.md §3.2): two hoops, two teams, first to `win_score` wins; a basket is 2
## points inside the three-point line and 3 beyond it, a dunk 2; after a basket the other team gets the ball at its
## own end. Team 0 attacks the hoop at +x, team 1 the hoop at −x. With a time limit (online, PD-052) the team ahead
## wins when it runs out, and a tie goes on until the next basket (GOLDEN). Pure data, no nodes.

enum Phase { INBOUND, LIVE, GOLDEN, OVER }

var params: MatchParams
var score: PackedInt32Array = PackedInt32Array([0, 0])
## The team that has (or last had) the ball.
var possession: int = 0
var phase: Phase = Phase.INBOUND
## Ticks left on the clock; -1 without a clock.
var ticks_left: int = -1
var winner: int = -1


func _init(match_params: MatchParams) -> void:
	params = match_params
	ticks_left = params.time_limit_seconds * 60 if params.time_limit_seconds > 0 else -1


## +1 or −1: the side of the hoop `team` attacks.
static func attack_side(team: int) -> int:
	return 1 if team == 0 else -1


## Points of a basket shot from `from` at the hoop above `hoop`.
static func points_for(from: Vector2, hoop: Vector2, dunk: bool, match_params: MatchParams) -> int:
	return 3 if not dunk and from.distance_to(hoop) >= match_params.three_point_radius else 2


func is_over() -> bool:
	return phase == Phase.OVER


## `team` scored `points`. The other team gets the ball, unless that ends the match.
func award(team: int, points: int) -> void:
	if is_over():
		return
	score[team] += points
	if phase == Phase.GOLDEN or score[team] >= params.win_score:
		_end(team)
	else:
		possession = 1 - team
		phase = Phase.INBOUND


## The ball is live again after an inbound.
func resume_play() -> void:
	if phase == Phase.INBOUND:
		phase = Phase.LIVE


## One tick of the clock (only with a time limit, only while the ball is live).
func tick_clock() -> void:
	if ticks_left < 0 or phase != Phase.LIVE:
		return
	ticks_left -= 1
	if ticks_left > 0:
		return
	ticks_left = 0
	if score[0] == score[1]:
		phase = Phase.GOLDEN
	else:
		_end(0 if score[0] > score[1] else 1)


## `team` gave up (left an online match): the other team wins.
func forfeit(team: int) -> void:
	if not is_over():
		_end(1 - team)


func _end(winning_team: int) -> void:
	winner = winning_team
	phase = Phase.OVER


func write(buffer: StreamPeerBuffer) -> void:
	buffer.put_u16(score[0])
	buffer.put_u16(score[1])
	buffer.put_u8(possession)
	buffer.put_u8(phase)
	buffer.put_32(ticks_left)
	buffer.put_8(winner)


func read(buffer: StreamPeerBuffer) -> void:
	score[0] = buffer.get_u16()
	score[1] = buffer.get_u16()
	possession = buffer.get_u8()
	phase = buffer.get_u8() as Phase
	ticks_left = buffer.get_32()
	winner = buffer.get_8()
