class_name PoolRules
extends RefCounted
## The rules of 8-ball as this game plays them (PD-102, POOL.md §3): simplified WPA. No shot is called; after a foul
## the other player has the cue ball in hand anywhere; an 8 potted on the break comes back to the foot spot.
## judge() is a pure function of what the shooter had to do and what the shot did, so the match, the computer player
## and the tests all ask the same question.

const GAME_ID := "pool"
const NPC_GAME_ID := "pool_npc"

## A ball's group. The cue ball and the 8 are in none.
enum Group { NONE = -1, SOLIDS = 0, STRIPES = 1 }
enum Foul { NONE, SCRATCH, NO_HIT, WRONG_BALL, NO_RAIL, TIMEOUT }
## How a shot ends the game for the shooter.
enum Outcome { NONE, WIN, LOSS }
## Why the match ended.
enum Ending { NONE, EIGHT, EIGHT_EARLY, EIGHT_FOUL, FORFEIT }


## What judge() says about a shot.
class Verdict:
	var foul := Foul.NONE
	## The shooter shoots again.
	var again := false
	## The group the shooter takes with this shot (the table was open).
	var takes := Group.NONE
	var outcome := Outcome.NONE
	var ending := Ending.NONE
	## The 8 dropped on the break and goes back on the table.
	var respot_eight := false


static func group_of(ball: int) -> Group:
	if ball >= 1 and ball <= 7:
		return Group.SOLIDS
	if ball >= 9 and ball <= 15:
		return Group.STRIPES
	return Group.NONE


static func other(group: Group) -> Group:
	return Group.NONE if group == Group.NONE else (Group.STRIPES if group == Group.SOLIDS else Group.SOLIDS)


## Balls of `group` still on the table.
static func left(sim: PoolSim, group: Group) -> int:
	var count := 0
	for ball in PoolSim.BALLS:
		if sim.on_table(ball) and group_of(ball) == group:
			count += 1
	return count


## Whether a shooter with `group` (NONE: the table is open) may meet `ball` first; `cleared` says the group has no
## ball left, so the 8 is the ball to play.
static func may_hit(ball: int, group: Group, cleared: bool, breaking: bool) -> bool:
	if ball == PoolSim.CUE:
		return false
	if breaking:
		return true
	if group == Group.NONE:
		return ball != PoolSim.EIGHT
	if cleared:
		return ball == PoolSim.EIGHT
	return group_of(ball) == group


## The shot `trace` of a shooter with `group`, whose group was `cleared` before the shot; `breaking` for the opening
## shot of the game.
static func judge(group: Group, cleared: bool, breaking: bool, trace: PoolTrace) -> Verdict:
	var verdict := Verdict.new()
	if trace.cue_potted():
		verdict.foul = Foul.SCRATCH
	elif trace.first_hit == -1:
		verdict.foul = Foul.NO_HIT
	elif not may_hit(trace.first_hit, group, cleared, breaking):
		verdict.foul = Foul.WRONG_BALL
	elif not breaking and not trace.rail_after_hit and _dropped(trace) == 0:
		verdict.foul = Foul.NO_RAIL
	var fouled := verdict.foul != Foul.NONE
	if trace.eight_potted():
		if breaking:
			verdict.respot_eight = true
		elif fouled:
			verdict.outcome = Outcome.LOSS
			verdict.ending = Ending.EIGHT_FOUL
			return verdict
		elif group != Group.NONE and cleared:
			verdict.outcome = Outcome.WIN
			verdict.ending = Ending.EIGHT
			return verdict
		else:
			verdict.outcome = Outcome.LOSS
			verdict.ending = Ending.EIGHT_EARLY
			return verdict
	if fouled:
		return verdict
	var solids := 0
	var stripes := 0
	for ball in trace.potted:
		match group_of(ball):
			Group.SOLIDS:
				solids += 1
			Group.STRIPES:
				stripes += 1
	if breaking:
		# The table stays open after the break, whatever dropped.
		verdict.again = solids + stripes > 0
		return verdict
	if group == Group.NONE:
		if solids > 0 and stripes == 0:
			verdict.takes = Group.SOLIDS
		elif stripes > 0 and solids == 0:
			verdict.takes = Group.STRIPES
		verdict.again = solids + stripes > 0
		return verdict
	verdict.again = (solids if group == Group.SOLIDS else stripes) > 0
	return verdict


## Balls that dropped, the cue ball aside.
static func _dropped(trace: PoolTrace) -> int:
	var count := 0
	for ball in trace.potted:
		if ball != PoolSim.CUE:
			count += 1
	return count
