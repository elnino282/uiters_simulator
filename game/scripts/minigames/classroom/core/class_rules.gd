class_name ClassRules
extends RefCounted

const PLAYOFF_LIMIT := 3
const GAME_ID := "classroom"
const VARIANT := "hotseat_v1"
const LADDER := [0,100,200,300,500,1000,2000,4000,8000,16000,32000,64000,125000,250000,500000,1000000]
enum Action { JOIN, UNQUEUE, LOCK, HALF, POLL, FRIEND, VOTE, HINT, STOP,
		RACE_JOIN, RACE_START, RACE_ANSWER, RACE_LEAVE }


static func floor_step(correct: int) -> int:
	return 10 if correct >= 10 else (5 if correct >= 5 else 0)


static func points(step: int) -> String:
	return dotted(LADDER[step])


## `amount` with a dot between thousands, as Vietnamese writes numbers.
static func dotted(amount: int) -> String:
	var value := str(amount)
	for i in range(value.length() - 3, 0, -3):
		value = value.insert(i, ".")
	return value
