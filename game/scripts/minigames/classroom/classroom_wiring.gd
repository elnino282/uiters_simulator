class_name ClassroomWiring
extends RefCounted
## Shared hot-seat presentation for a local practice session or the room server.
signal closed
## A message for the toast (a refused seat, offline).
signal notice(text: String)

const SCREEN := preload("res://scenes/minigames/classroom/classroom_screen.tscn")
const REFUSAL_TEXT := {
	ClassSession.Refusal.UNAVAILABLE: "Không tải được bộ câu hỏi.",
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
var _local: ClassSession
var _net: NetClient
var _crowd: ClassroomCrowd
var _level: LevelFacade
## From joining a room until the player sits or gets up itself: a seat the state shows it on is one the server gave
## back.
var _may_resume: bool = false
## What the player's own lesson brought, for its result.
var report := GameReport.new(ClassRules.GAME_ID)


func _init(mode_controller: ModeController, minigame_host: Control) -> void:
	modes = mode_controller
	host = minigame_host


func bind_net(net: NetClient) -> void:
	_net = net
	report.bind_net(net)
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


func open(seat_id: StringName) -> bool:
	var index := places.index_of(seat_id)
	if index < 0 or is_open() or not modes.is_exploring():
		return false
	if not modes.request(ModeController.Mode.MINIGAME):
		return false
	_wanted = index
	if not _is_online():
		var bank := QuestionBank.load_bank([&"practice"])
		if bank == null:
			modes.release(ModeController.Mode.MINIGAME)
			notice.emit(REFUSAL_TEXT[ClassSession.Refusal.UNAVAILABLE])
			return false
		_local = ClassSession.new(ClassParams.new(), bank, _local_receive, func() -> Array: return [1], randi())
		_local.avatar_of = func(_peer: int) -> String: return (player.call() as Player).paperdoll().look.to_json()
	_open_screen()
	if _local != null:
		_local.sit(1, "Bạn", index, Time.get_ticks_msec())
	else:
		_net.room.classroom.sit(index)
	return true


func _local_receive(_peer: int, kind: StringName, payload: Dictionary) -> void:
	_on_received(kind, payload)


func _open_screen() -> void:
	_may_resume = false
	screen = SCREEN.instantiate() as ClassroomScreen
	screen.settings = settings
	screen.practice = _local != null
	screen.report = report
	host.add_child(screen)
	screen.leave_requested.connect(close)
	screen.action.connect(_act)
	screen.resumed.connect(func() -> void:
		if _local == null and _is_online():
			_net.room.classroom.request_state())
	if _local != null:
		screen.practice_tick.connect(_local.tick)
	else:
		_net.request_board(ClassRules.GAME_ID, &"", ClassRules.VARIANT)


func _act(run: int, number: int, action: int, value: int) -> void:
	if _local != null:
		_local.act(1, run, number, action, value, Time.get_ticks_msec())
	elif _is_online():
		_net.room.classroom.act(run, number, action, value)


## Gets up (or gives up waiting for the seat) and gives the controls back.
func close() -> void:
	_may_resume = false
	if not is_open():
		return
	if _local == null and _is_online() and (seat >= 0 or _wanted >= 0):
		_net.room.classroom.stand()
	_stand_player()
	_wanted = -1
	if _local != null:
		_local = null
		if _crowd != null:
			_crowd.show_seats([])
		_show_room({})
	screen.queue_free()
	screen = null
	modes.release(ModeController.Mode.MINIGAME)
	closed.emit()


func _is_online() -> bool:
	return _net != null and _net.is_online() and _net.room != null


func _on_room_joined(_code: String) -> void:
	if _local != null:
		close()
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


func _on_board(board: Dictionary) -> void:
	if is_open() and board.get("game") == ClassRules.GAME_ID and board.get("variant") == ClassRules.VARIANT:
		screen.show_board(board)


func _on_received(kind: StringName, payload: Dictionary) -> void:
	match kind:
		&"state":
			_apply_state(payload)
		&"refused":
			if is_open() and seat < 0:
				notice.emit(REFUSAL_TEXT.get(int(payload.get("reason", 0)), "Không ngồi được chỗ này."))
				close()
		&"teacher":
			if _crowd != null:
				_crowd.teacher_say(str(payload.text))


## Who sits where: NPCs on the crowd, members' proxies sitting, and the player seated once the server says so.
func _apply_state(state: Dictionary) -> void:
	var seats: Array = state.get("seats", [])
	if _crowd != null:
		_crowd.show_seats(seats)
	_show_room(state)
	var seated_peers := {}
	var mine := -1
	for row: Array in seats:
		if not bool(row[3]):
			seated_peers[int(row[1])] = true
			if _local != null or _net.is_me(int(row[1])):
				mine = int(row[0])
	if _local == null and _net != null and _net.room != null:
		for node in _net.room.players.get_children():
			var member := node as RemotePlayer
			if member != null:
				member.seated = seated_peers.has(member.peer_id)
	if mine >= 0 and not is_open() and _may_resume and _crowd != null and modes.is_exploring() \
			and modes.request(ModeController.Mode.MINIGAME):
		_open_screen()  # the seat held while the connection was lost
	if not is_open():
		return
	if mine >= 0 and mine != seat:
		seat = mine
		_wanted = -1
		var body: Player = player.call()
		if body != null:
			body.sit_at(places.seats[seat], ClassroomPlaces.SIT_RAISE)
	elif mine < 0 and seat >= 0:
		# The server got the player up (it left the level, or the room was reset): leave too.
		close()
		return
	if mine >= 0:
		if _crowd != null:
			_crowd.celebrate(state.get("result", {}).get("step", 0) == 15)
		if state.phase == "result" and screen.state.get("phase") != "result" and _local == null:
			_net.request_board(ClassRules.GAME_ID, &"", ClassRules.VARIANT)
			if state.get("mine", false):
				report.ended(bool(state.result.get("saved", false)), ClassroomScreen.UNSAVED)
		elif state.get("mine", false) and (not screen.state.get("mine", false) or state.phase != "result" and screen.state.phase == "result"):
			report.begin_online()
		screen.show_state(state)


## What the level itself shows of the lesson: the classroom's projector, and the sign beside the classroom's door.
func _show_room(state: Dictionary) -> void:
	if _level == null:
		return
	if _level.lesson_sign != null:
		_level.lesson_sign.visible = not str(state.get("phase", "lobby")) == "lobby"
	if _level.projector != null:
		var shown: Dictionary = state.get("screen", {})
		_level.projector.reduced = ClassroomScreen.reduced_motion(settings)
		_level.projector.show_board(shown)


func _stand_player() -> void:
	if seat < 0:
		return
	var body: Player = player.call()
	if body != null and body.is_sitting():
		body.stand_up(places.seats[seat] + places.stand_offset)
	seat = -1
