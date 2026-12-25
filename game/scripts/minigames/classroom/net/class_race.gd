class_name ClassRace
extends RefCounted
## A room's optional knowledge contest. Seats are stable across peer changes.
enum Phase { WAITING, INTRO, QUESTION, REVEAL, RESULT }
const MIN_PLAYERS := 2
const MAX_PLAYERS := 4
const QUESTIONS := 15

var phase := Phase.WAITING
var run: int
var players: Array[int] = []
var _params: ClassParams
var _rows: Dictionary[int, Dictionary] = {}


func _init(params: ClassParams, session_id: int) -> void:
	_params = params
	run = -session_id  # Separate from the positive hot-seat runs.


func join(seat: int, who: String, look: String) -> bool:
	if phase != Phase.WAITING or players.size() >= MAX_PLAYERS or players.has(seat) or seat < 0:
		return false
	players.append(seat)
	_rows[seat] = {"name": who, "look": look, "score": 0}
	return true
