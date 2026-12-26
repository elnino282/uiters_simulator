class_name MatchRules
extends RefCounted
## Rules of the side-view versus match (G8R, PD-059, BASKETBALL.md §4.1): two hoops, a 60-second clock that runs
## while the ball is live; when it runs out the side ahead wins, and a tie plays up to MAX_OVERTIMES (3) overtimes of
## 15 seconds, ending in a draw (winner = -1) if still tied. A basket is 2 points closer than three_point_distance to the rim along x and 3 from
## there or farther, a dunk 2; after a basket the other side gets the ball. Team 0 attacks the hoop at +x, team 1
## the hoop at −x. Offline and online alike. Pure data, no nodes; MatchSim decides when a period may end (not while
## a shot is in the air).

## LIVE and OVERTIME are play; INBOUND stands still before the ball is live.
enum Phase { INBOUND, LIVE, OVERTIME, OVER }

## Maximum consecutive 15-second overtimes before a tied match ends in a draw (winner = -1).
const MAX_OVERTIMES := 3

var params: MatchParams
var score: PackedInt32Array = PackedInt32Array([0, 0])
## The team that has (or last had) the ball.
var possession: int = 0
var phase: Phase = Phase.INBOUND
## Ticks left in this period.
var ticks_left: int = 0
## Overtimes begun so far (0 in regular time).
var overtime: int = 0
var winner: int = -1


func _init(match_params: MatchParams) -> void:
	params = match_params
	ticks_left = params.match_seconds * 60


## +1 or −1: the side of the hoop `team` attacks.
static func attack_side(team: int) -> int:
	return 1 if team == 0 else -1


## Points of a basket shot from `from` at the hoop above `hoop` (only x counts).
static func points_for(from: Vector2, hoop: Vector2, dunk: bool, match_params: MatchParams) -> int:
	return 3 if not dunk and absf(from.x - hoop.x) >= match_params.three_point_distance else 2


func is_over() -> bool:
	return phase == Phase.OVER


func is_live() -> bool:
	return phase == Phase.LIVE or phase == Phase.OVERTIME


## `team` scored `points`; the other team gets the ball.
func award(team: int, points: int) -> void:
	if is_over():
		return
	score[team] += points
	possession = 1 - team
	phase = Phase.INBOUND


## The ball is live again after an inbound.
func resume_play() -> void:
	if phase == Phase.INBOUND:
		phase = Phase.OVERTIME if overtime > 0 else Phase.LIVE


## One tick of the clock (only while the ball is live). It stops at 0; MatchSim then calls end_period().
func tick_clock() -> void:
	if is_live() and ticks_left > 0:
		ticks_left -= 1


func period_over() -> bool:
	return ticks_left <= 0 and not is_over()


## The clock ran out: the side ahead wins (false), a tie starts an overtime with `next_possession` (true),
## or after MAX_OVERTIMES still tied the match ends in a draw (winner = -1, false).
func end_period(next_possession: int) -> bool:
	if is_over():
		return false
	if score[0] != score[1]:
		_end(0 if score[0] > score[1] else 1)
		return false
	if overtime >= MAX_OVERTIMES:
		_end(-1)
		return false
	overtime += 1
	ticks_left = params.overtime_seconds * 60
	possession = next_possession
	phase = Phase.INBOUND
	return true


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
	buffer.put_u8(overtime)
	buffer.put_8(winner)


func read(buffer: StreamPeerBuffer) -> void:
	score[0] = buffer.get_u16()
	score[1] = buffer.get_u16()
	possession = buffer.get_u8()
	phase = buffer.get_u8() as Phase
	ticks_left = buffer.get_32()
	overtime = buffer.get_u8()
	winner = buffer.get_8()
