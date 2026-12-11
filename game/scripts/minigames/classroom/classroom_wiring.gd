class_name ClassroomWiring
extends RefCounted
## The classroom on the client (PD-067, C3), made by the shell like PianoWiring. E on a seat of the classroom asks the
## server for it (online only); the player sits there once the server's state shows it on that seat, and the HUD
## (ClassroomScreen, in MinigameHost) follows the server's messages. Esc gets up. It holds the MINIGAME mode while the
## player is seated, so movement, chat and the menu stay off. It also draws the room as the server says: the NPC
## classmates (the level's ClassroomCrowd) and the other members seated (RemotePlayer.seated → their proxies sit).
## C7: it asks the server for the subject's grade book and leaderboard when the lobby shows and after each result.
## A lost connection gets the player up here; the server holds a seat in a lesson for its account (MG-classroom-01), and
## when the room's state, back in the room, shows the player on a seat it did not ask for, it sits there again.

## The flow closed and gave the controls back.
signal closed
## A message for the toast (a refused seat, offline).
signal notice(text: String)

const SCREEN := preload("res://scenes/minigames/classroom/classroom_screen.tscn")
const OFFLINE_TEXT := "Lớp học chỉ mở khi bạn đang ở trong phòng online."
const ROLL_CALL_PRESENT := "Điểm danh: có mặt"
const ROLL_CALL_MISSED := "Điểm danh: vắng, trừ %d điểm"
const REFUSAL_TEXT := {
	ClassSession.Refusal.BAD_SEAT: "Không có chỗ này.",
	ClassSession.Refusal.TAKEN: "Chỗ này có người ngồi rồi.",
	ClassSession.Refusal.ALREADY_SEATED: "Bạn đang ngồi một chỗ khác.",
	ClassSession.Refusal.NOT_THERE: "Lại gần ghế hơn rồi bấm E.",
}

var modes: ModeController
var host: Control
var places: ClassroomPlaces = preload("res://data/minigames/classroom/classroom_places.tres")
## The local player (the shell's): () → Player.
var player: Callable = func() -> Player: return null
var settings: LocalSettings
var screen: ClassroomScreen = null
## The seat the server put the player on, and the one asked for (-1: none).
var seat: int = -1
var _wanted: int = -1
var _in_lesson: bool = false
var _showing_result: bool = false
## The player left its seat to read the questions it missed again: the screen stays until it closes it.
var _reviewing: bool = false
var _state: Dictionary = {}
var _net: NetClient
var _crowd: ClassroomCrowd
var _level: LevelFacade
## The subject whose grade book and leaderboard were last asked for ("" before the first).
var _grades_subject: String = ""
## From joining a room until the player sits or gets up itself: a seat the state shows it on is one the server gave
## back.
var _may_resume: bool = false


func _init(mode_controller: ModeController, minigame_host: Control) -> void:
	modes = mode_controller
	host = minigame_host


func bind_net(net: NetClient) -> void:
	_net = net
	net.room_joined.connect(_on_room_joined)
	net.disconnected.connect(_on_disconnected)
	net.board_received.connect(_on_board)


## A level loaded: in the classroom, ask the server who sits where; elsewhere, get up.
func bind_level(level: LevelFacade) -> void:
	_level = level
	_crowd = level.classroom_crowd
	if level.lesson_sign != null:
		level.lesson_sign.hide()
	if _crowd == null:
		close()
	if _shows_lesson() and _is_online():
		_net.room.classroom.request_state()


## Whether this level shows something of the class: the classroom, or its door.
func _shows_lesson() -> bool:
	return _level != null and (_crowd != null or _level.lesson_sign != null)


func is_open() -> bool:
	return screen != null


## Asks for seat `seat_id` (seat_NN). False if offline or another overlay holds the controls.
func open(seat_id: StringName) -> bool:
	var index := places.index_of(seat_id)
	if index < 0 or is_open() or not modes.is_exploring():
		return false
	if not _is_online():
		notice.emit(OFFLINE_TEXT)
		return false
	if not modes.request(ModeController.Mode.MINIGAME):
		return false
	_wanted = index
	_open_screen()
	_net.room.classroom.sit(index)
	return true


## The HUD of a seated player (MINIGAME is held already).
func _open_screen() -> void:
	_may_resume = false
	_grades_subject = ""
	screen = SCREEN.instantiate() as ClassroomScreen
	screen.settings = settings
	host.add_child(screen)
	screen.leave_requested.connect(close)
	screen.answer_chosen.connect(_on_answer_chosen)
	screen.start_requested.connect(_on_start_requested)
	screen.present_pressed.connect(func() -> void:
		if _is_online():
			_net.room.classroom.present())
	screen.hand_raised.connect(func() -> void:
		if _is_online() and screen != null:
			_net.room.classroom.raise_hand(screen.number))
	screen.guess_chosen.connect(func(right: bool) -> void:
		if _is_online() and screen != null:
			_net.room.classroom.guess(screen.number, screen.turn_order, right))
	# The browser tab was hidden: the messages came in a burst, so ask how much time is really left.
	screen.resumed.connect(func() -> void:
		if _is_online():
			_net.room.classroom.request_state())
	screen.exit_requested.connect(_leave_level)
	screen.review_requested.connect(_review)


## Gets up (or gives up waiting for the seat) and gives the controls back.
func close() -> void:
	_may_resume = false
	if not is_open():
		return
	if _is_online() and (seat >= 0 or _wanted >= 0):
		_net.room.classroom.stand()
	_stand_player()
	_wanted = -1
	_in_lesson = false
	_showing_result = false
	_reviewing = false
	screen.queue_free()
	screen = null
	modes.release(ModeController.Mode.MINIGAME)
	closed.emit()


## Ra sảnh: gets up and goes out by the classroom's first door.
func _leave_level() -> void:
	close()
	if _level != null and not _level.exits.is_empty():
		_level.exits[0].interact(player.call())


## Xem lại câu hụt: the lesson is saved, so the player gets up (the next lesson does not wait for it) and reads.
func _review() -> void:
	if not _showing_result:
		return
	_reviewing = true
	_showing_result = false
	if _is_online():
		_net.room.classroom.stand()
	_stand_player()
	screen.show_review()


func _is_online() -> bool:
	return _net != null and _net.is_online() and _net.room != null


func _on_room_joined(_code: String) -> void:
	_may_resume = true
	if not _net.room.classroom.received.is_connected(_on_received):
		_net.room.classroom.received.connect(_on_received)
	if _shows_lesson():
		_net.room.classroom.request_state()


func _on_disconnected() -> void:
	close()
	if _crowd != null:
		_crowd.show_seats([])
	_show_room({})


## Asks the server for the grade book and the leaderboard of `subject` (C7); the answer goes to the screen.
func _request_grades(subject: String) -> void:
	if _is_online() and not subject.is_empty():
		_grades_subject = subject
		_net.request_board(ClassRules.GAME_ID, &"", subject)


func _on_board(board: Dictionary) -> void:
	if is_open() and str(board.get("game", "")) == ClassRules.GAME_ID and str(board.get("variant", "")) == _grades_subject:
		screen.show_grades(board)


func _on_start_requested() -> void:
	if _is_online():
		_net.room.classroom.start_now()


func _on_answer_chosen(choice: int) -> void:
	if _is_online() and screen != null:
		_net.room.classroom.answer(screen.number, choice)


func _on_received(kind: StringName, payload: Dictionary) -> void:
	if _reviewing and not kind in [&"state", &"teacher", &"hands"]:
		return
	match kind:
		&"state":
			_apply_state(payload)
		&"refused":
			if is_open() and seat < 0:
				notice.emit(REFUSAL_TEXT.get(int(payload.get("reason", 0)), "Không ngồi được chỗ này."))
				_wanted = -1
				close()
		&"question":
			if is_open():
				_in_lesson = true
				screen.show_question(payload)
		&"choices":
			if is_open():
				screen.show_choices(payload)
		&"progress":
			if is_open():
				screen.show_progress(payload)
		&"hands":
			_show_hands(payload)
			if is_open() and not _reviewing:
				screen.show_hands(payload)
		&"turn":
			if is_open():
				screen.show_turn(payload)
		&"pass":
			if is_open():
				screen.show_pass(payload)
		&"guesses":
			if is_open():
				screen.show_guesses(payload)
		&"heard":
			if is_open():
				screen.show_heard(payload)
		&"teacher":
			# The lecturer speaks in the room (a bubble anyone in the classroom sees) and in the HUD of the seated.
			if _crowd != null:
				_crowd.teacher_say(str(payload.get("text", "")))
			if is_open() and not _reviewing:
				screen.show_teacher(str(payload.get("speaker", "")), str(payload.get("text", "")))
		&"roll_call":
			if is_open():
				screen.show_roll_call(payload)
				if bool(payload.get("done", false)) and bool(payload.get("me", false)):
					notice.emit(ROLL_CALL_MISSED % absi(int(payload.get("points", 0))) if int(payload.get("points", 0)) < 0 else ROLL_CALL_PRESENT)
		&"podium":
			if is_open():
				screen.show_podium(payload)
		&"reveal":
			if is_open():
				screen.show_reveal(payload)
		&"board":
			if is_open():
				screen.show_board(payload)
		&"result":
			if is_open():
				_in_lesson = false
				_showing_result = true
				screen.show_result(payload)
				# The lesson was just saved: the grade book and the leaderboard changed.
				_request_grades(str(_state.get("subject", _grades_subject)))


## Who sits where: NPCs on the crowd, members' proxies sitting, and the player seated once the server says so.
func _apply_state(state: Dictionary) -> void:
	_state = state
	var seats: Array = state.get("seats", [])
	if _crowd != null:
		_crowd.show_seats(seats)
	_show_room(state)
	var seated_peers := {}
	var mine := -1
	for row: Array in seats:
		if not bool(row[3]):
			seated_peers[int(row[1])] = true
			if _net.is_me(int(row[1])):
				mine = int(row[0])
	if _net.room != null:
		for node in _net.room.players.get_children():
			var member := node as RemotePlayer
			if member != null:
				member.seated = seated_peers.has(member.peer_id)
	if mine >= 0 and not is_open() and _may_resume and _crowd != null and modes.is_exploring() \
			and modes.request(ModeController.Mode.MINIGAME):
		_open_screen()  # the seat held while the connection was lost
	if not is_open() or _reviewing:
		return
	if mine >= 0 and mine != seat:
		seat = mine
		screen.seat = seat
		_wanted = -1
		var body: Player = player.call()
		if body != null:
			body.sit_at(places.seats[seat], ClassroomPlaces.SIT_RAISE)
	elif mine < 0 and seat >= 0:
		# The server got the player up (it left the level, or the room was reset): leave too.
		close()
		return
	if str(state.get("phase", "")) == "lobby":
		_in_lesson = false
		_showing_result = false
	# In a lesson the question screens hold the HUD, and after it the result does until the next lobby.
	if not _in_lesson and not _showing_result:
		screen.show_state(state, seat >= 0, false)
		if str(state.get("subject", "")) != _grades_subject:
			_request_grades(str(state.get("subject", "")))
	else:
		screen.sync_clock(state)


## What the level itself shows of the lesson: the classroom's projector, and the sign beside the classroom's door.
func _show_room(state: Dictionary) -> void:
	if _level == null:
		return
	if _level.lesson_sign != null:
		_level.lesson_sign.visible = not str(state.get("phase", "lobby")) == "lobby"
	if _level.projector != null:
		var shown: Dictionary = state.get("screen", {})
		_level.projector.reduced = ClassroomScreen.reduced_motion(settings)
		_level.projector.play(shown.get("clip", {}), int(shown.get("beat", 0)), int(shown.get("age_ms", 0)))


## Round 2: whose hands are up, drawn in the room for everyone in it: over the NPCs (the crowd) and over the other
## members seated (their proxies). The one answering is marked apart.
func _show_hands(payload: Dictionary) -> void:
	var up := {}
	for value: Variant in payload.get("seats", []):
		up[int(value)] = true
	var answering := int(payload.get("answering", -1))
	if _crowd != null:
		_crowd.show_hands(up, answering)
	if _net == null or _net.room == null:
		return
	var peer_seats := {}
	for row: Array in _state.get("seats", []):
		if not bool(row[3]):
			peer_seats[int(row[1])] = int(row[0])
	for node in _net.room.players.get_children():
		var member := node as RemotePlayer
		if member != null:
			var at: int = peer_seats.get(member.peer_id, -1)
			member.hand = 2 if at >= 0 and at == answering else (1 if up.has(at) else 0)


func _stand_player() -> void:
	if seat < 0:
		return
	var body: Player = player.call()
	if body != null and body.is_sitting():
		body.stand_up(places.seats[seat] + places.stand_offset)
	seat = -1
