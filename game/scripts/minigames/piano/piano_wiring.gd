class_name PianoWiring
extends RefCounted
## The piano minigame flow (G7, PD-051), created by the shell like BasketballWiring. E at the piano in Tòa A opens the
## song list (Figma 97:118) while the player explores; a play (16:29) ends on the result (59:49), which offers Chơi
## lại, Chọn bài khác or Rời đàn. The flow holds the MINIGAME mode from the list to the exit, so the player stays at
## the piano. The screens live in the shell's MinigameHost; this object only switches them. The song list is built once
## and kept, out of the tree, from one visit to the next (building its rows again made a long frame, PERF-03). The
## latency offset from the calibration screen is kept on this device (LocalSettings).
## Đàn tự do (PianoJam) is free play from the song list; Tập câu (the phrase missed most, from the result:
## Nghe mẫu, then the player) are practice PianoRuns ending on PianoPracticeEnd. None of them opens anything on the server, relays or saves (only a FULL run is a play).
## Song tấu (PD-095, PianoDuetWiring): from the list to PianoDuetLobby, then a DUET run whose notes go to the partner and
## the people nearby; leaving any of its screens leaves the duet.
## Hộp thư (PD-096, PianoMailWiring): a melody recorded in Đàn tự do goes to a friend (PianoMailbox lists them and the melodies
## received); a received one opens in PianoJam, which records the answer.
## Online (bind_net): a play is opened on the server when it starts and its summary sent when it ends; the server's
## answer (saved, best, record, items) and the leaderboard of the song and difficulty fill the list and the result;
## the notes the player sounds go to the people nearby. Offline nothing is saved and the record is the session's.

## A play ended.
signal round_finished(place_id: StringName, summary: Dictionary)
## The server gave items for a play (the headphones); the shell shows them.
signal items_received(item_ids: Array[StringName])
## A short line for the shell's notice: someone clapped after the result was left (PD-094).
signal notice(text: String)
## The flow closed and gave the controls back.
signal closed

## How long (seconds) a song stays chosen before its leaderboard is asked for: running down the list asks for none.
const BOARD_WAIT := 0.2
## Where the favourite songs are kept on this device (LocalSettings).
const FAVOURITES_SECTION := "piano"
const FAVOURITES_KEY := "favourites"
const CLAP_FORMAT := "%s vỗ tay cho bạn"
## Why a play that does not count is not saved (the server refuses it too); the percent is the floor.
const NOT_COUNTED_FORMAT := "Không tính: dưới %d%% chính xác"
const MENU := preload("res://scenes/minigames/piano/piano_menu.tscn")
const SCREEN := preload("res://scenes/minigames/piano/piano_screen.tscn")
const RESULT := preload("res://scenes/minigames/piano/piano_result.tscn")
const JAM := preload("res://scenes/minigames/piano/piano_jam.tscn")
const DUET_LOBBY := preload("res://scenes/minigames/piano/piano_duet_lobby.tscn")
const MAILBOX := preload("res://scenes/minigames/piano/piano_mailbox.tscn")
const PRACTICE_END := preload("res://scenes/minigames/piano/piano_practice_end.tscn")

var modes: ModeController
var host: Control
## The open screen, or null.
var screen: Control = null
## The song list, kept while another screen shows or the piano is closed; null before the first visit.
var _menu: PianoMenu
var place_id: StringName = &""
var settings := LocalSettings.new()
## Whether the player owns an item (the shell's inventory).
var has_item: Callable = func(_item_id: StringName) -> bool: return false
## Board key → the best score known: the server's online, the session's offline.
var best_scores: Dictionary[String, int] = {}
## The play's monotonic clock and whether the audio clock steers it (tests give their own clock and turn it off).
var now_usec: Callable = Time.get_ticks_usec
var use_audio_clock: bool = true
## What the song list keeps from one visit to the next.
var library := PianoLibrary.new()
var _charts: Array[PianoChart] = []
## The latest selection of the song list; its leaderboard is asked for once it stays BOARD_WAIT.
var _board_asked: int = 0
var _net: NetClient
var listener: PianoListener
## Null before bind_net (offline there is no Song tấu).
var duet: PianoDuetWiring
## Null before bind_net (offline nothing can be sent).
var mail: PianoMailWiring
## The player's look now and their name: () -> AvatarLook, () -> String (the shell gives them; unset: no picture).
var player_look: Callable
var player_name: Callable = func() -> String: return "Bạn"
## The board key of the play on screen (play or result).
var _key: String = ""
var _best_letter: String = ""
## Who clapped for the play on the result.
var _claps: PackedStringArray = []
## What the play just ended brought, for its result.
var report := GameReport.new(PianoRules.GAME_ID)


func _init(mode_controller: ModeController, minigame_host: Control) -> void:
	modes = mode_controller
	host = minigame_host
	for id in PianoChart.SONG_IDS:
		var chart := PianoChart.load_song(id)
		if chart != null:
			_charts.append(chart)
	library.favourites_changed.connect(_save_favourites)


## Sends plays to the server through `net` and fills records and leaderboards from it.
func bind_net(net: NetClient) -> void:
	_net = net
	report.bind_net(net)
	net.round_result.connect(_on_round_result)
	net.board_received.connect(_on_board)
	net.piano_clap_received.connect(_on_clap)
	duet = PianoDuetWiring.new(net)
	duet.offer_changed.connect(_on_duet_offer)
	duet.started.connect(_on_duet_started)
	duet.refused.connect(_on_duet_refused)
	duet.partner_left.connect(_on_partner_left)
	duet.notice.connect(_on_duet_notice)
	net.piano_notes_received.connect(_on_notes)
	mail = PianoMailWiring.new(net)
	mail.changed.connect(_on_mail_changed)
	mail.sent.connect(_on_letter_sent)
	listener = PianoListener.new()
	listener.name = "PianoListener"
	listener.bind(net)
	net.add_child(listener)


func is_online() -> bool:
	return _net != null and _net.is_online()


func is_open() -> bool:
	return screen != null


func sync_touch(on: bool = TouchSettings.is_enabled(settings)) -> void:
	if screen == null:
		return
	if screen.has_method(&"set_touch_enabled"):
		screen.call(&"set_touch_enabled", on)
	elif screen.has_method(&"_refresh_touch_hud"):
		screen.call(&"_refresh_touch_hud")


## Opens the song list at the piano `place`. False if another overlay holds the controls.
func open(place: StringName) -> bool:
	if is_open() or _charts.is_empty() or not modes.is_exploring() or not modes.request(ModeController.Mode.MINIGAME):
		return false
	place_id = place
	_show_menu()
	return true


func close() -> void:
	if not is_open():
		return
	_swap(null)
	modes.release(ModeController.Mode.MINIGAME)
	closed.emit()


## The best letter of any play known this session ("" before the first), for the notebook.
func best_letter() -> String:
	return _best_letter


func chart_of(song_id: StringName) -> PianoChart:
	for chart in _charts:
		if chart.song_id == song_id:
			return chart
	return null


func _show_menu() -> void:
	var built := _menu != null
	if not built:
		_menu = MENU.instantiate() as PianoMenu
		_menu.selection_changed.connect(_request_board_soon)
		_menu.play_requested.connect(_start)
		_menu.jam_requested.connect(_start_jam)
		_menu.duet_requested.connect(_ask_duet)
		_menu.back_requested.connect(close)
	var menu := _menu
	menu.settings = settings  # the shell may have read them again
	_swap(menu)
	menu.set_touch_enabled(TouchSettings.is_enabled(settings))
	_load_favourites()
	if built:
		menu.show_again(is_online())
	else:
		menu.setup(_charts, is_online(), library)
	menu.show_duet_offer(duet != null and duet.has_offer())
	menu.show_mail(mail.unheard() if mail != null else 0)
	if mail != null:
		mail.refresh()
	menu.focus_default()


## Đàn tự do: only this player hears it. `take` is the melody recorded before choosing a friend.
func _start_jam(take: PackedInt32Array = []) -> void:
	var jam := _new_jam()
	jam.back_requested.connect(_show_menu)
	jam.send_requested.connect(_show_friends)
	jam.mail_requested.connect(func() -> void: _show_letters(jam.take))
	jam.show_mail(mail.unheard() if mail != null else 0)
	jam.show_take(take)
	jam.start()
	if mail != null:
		mail.refresh()


func _new_jam() -> PianoJam:
	var jam := JAM.instantiate() as PianoJam
	_swap(jam)
	jam.now_usec = now_usec
	jam.offset_ms = settings.piano_offset_ms()
	jam.can_send = is_online()
	jam.settings = settings
	jam.set_touch_enabled(TouchSettings.is_enabled(settings))
	return jam


## Whom to send the melody `take` to.
func _show_friends(take: PackedInt32Array) -> void:
	var list := MAILBOX.instantiate() as PianoMailbox
	_swap(list)
	list.set_touch_enabled(TouchSettings.is_enabled(settings))
	list.chosen.connect(func(account_id: int) -> void: mail.send(account_id, take))
	list.back_requested.connect(_start_jam.bind(take))
	list.show_friends(mail.friends)
	list.focus_default()
	mail.refresh()


## The melodies friends sent, from Đàn tự do (which keeps the melody `take`).
func _show_letters(take: PackedInt32Array = []) -> void:
	var list := MAILBOX.instantiate() as PianoMailbox
	_swap(list)
	list.set_touch_enabled(TouchSettings.is_enabled(settings))
	list.chosen.connect(_open_letter.bind(take))
	list.back_requested.connect(_start_jam.bind(take))
	list.show_letters(mail.letters)
	list.focus_default()
	mail.refresh()


## A friend's melody: hear it, and answer.
func _open_letter(id: int, take: PackedInt32Array = []) -> void:
	var letter := mail.letter(id)
	if letter.is_empty():
		return
	var jam := _new_jam()
	jam.back_requested.connect(_show_letters.bind(take))
	jam.send_requested.connect(func(notes: PackedInt32Array) -> void: mail.send(letter.from, notes, id))
	jam.show_letter(letter.name, letter.notes)
	mail.hear(id)


func _on_mail_changed() -> void:
	if screen is PianoMenu:
		(screen as PianoMenu).show_mail(mail.unheard())
	elif screen is PianoJam:
		(screen as PianoJam).show_mail(mail.unheard())
	elif screen is PianoMailbox and (screen as PianoMailbox).shows_letters:
		(screen as PianoMailbox).show_letters(mail.letters)
	elif screen is PianoMailbox:
		(screen as PianoMailbox).show_friends(mail.friends)


func _on_letter_sent(reason: int) -> void:
	if screen is PianoMailbox:
		(screen as PianoMailbox).show_status(PianoLetter.result_text(reason))
	elif screen is PianoJam:
		(screen as PianoJam).show_note(PianoLetter.result_text(reason))


func _start(song_id: StringName, difficulty: StringName) -> void:
	var chart := chart_of(song_id)
	if chart == null or not chart.has_difficulty(difficulty):
		return
	_play(PianoRun.full(chart, difficulty))


## Plays `run` on a new PianoScreen. Only a FULL run is opened on the server and heard by the people nearby.
func _play(run: PianoRun) -> void:
	var game := SCREEN.instantiate() as PianoScreen
	game.settings = settings
	_swap(game)
	game.round_finished.connect(_show_result)
	game.practice_finished.connect(_show_practice_end.bind(run))
	game.replay_requested.connect(_play.bind(run.again()))
	game.leave_requested.connect(close)
	game.offset_changed.connect(settings.set_piano_offset_ms)
	game.now_usec = now_usec
	game.use_audio_clock = use_audio_clock
	if run.kind == PianoRun.Kind.DUET:
		game.partner_name = duet.partner_name
		game.note_played.connect(_net.send_piano_note)
	if run.is_ranked():
		_key = PianoChart.board_key(run.chart.song_id, run.difficulty)
		report.begin()
		if is_online():
			game.note_played.connect(_net.send_piano_note)
			game.session_changed.connect(_net.send_piano_session.bind(_key))
			_net.open_round(PianoRules.GAME_ID, place_id, _key)
			_net.request_board(PianoRules.GAME_ID, place_id, _key)
	if player_look.is_valid():
		game.show_player(player_look.call(), str(player_name.call()))
	game.start(run, settings.piano_offset_ms())


## The end of a practice run: Tập lại, Nghe mẫu, Câu tiếp, Chơi cả bài or Về chọn bài. Nothing is sent or saved. After
## Nghe mẫu (DEMO) the player's turn on the same phrase follows at once.
func _show_practice_end(result: Dictionary, run: PianoRun) -> void:
	if run.kind == PianoRun.Kind.DEMO:
		_play(PianoRun.phrase_of(run.chart, run.difficulty, run.phrase))
		return
	var again := _play.bind(run.again())
	if run.kind == PianoRun.Kind.DUET:
		result["partner"] = duet.partner_name
		result["partner_gone"] = duet.partner_gone
		duet.done()
		again = _ask_duet.bind(run.chart.song_id, run.difficulty)
	var end := PRACTICE_END.instantiate() as PianoPracticeEnd
	_swap(end)
	end.set_touch_enabled(TouchSettings.is_enabled(settings))
	end.show_result(result)
	end.focus_default()
	end.again_requested.connect(again)
	end.demo_requested.connect(func() -> void: _play(PianoRun.phrase_of(run.chart, run.difficulty, run.phrase, true)))
	end.full_requested.connect(_start.bind(run.chart.song_id, run.difficulty))
	end.songs_requested.connect(_show_menu)


## Song tấu: joins the duet someone waits with, or opens one of this song and waits.
func _ask_duet(song_id: StringName, difficulty: StringName) -> void:
	if not is_online():
		return
	var key := duet.offer_key if duet.has_offer() else PianoChart.board_key(song_id, difficulty)
	var chart := PianoDuet.chart_of(key)
	if chart == null:
		return
	var lobby := DUET_LOBBY.instantiate() as PianoDuetLobby
	_swap(lobby)
	lobby.set_touch_enabled(TouchSettings.is_enabled(settings))
	lobby.show_song(chart.title, PianoScreen.DIFFICULTY_NAMES[StringName(key.get_slice(":", 1))],
			duet.offer_name if duet.has_offer() else "")
	lobby.cancel_requested.connect(_show_menu)
	lobby.focus_default()
	duet.ask(key)


func _on_duet_offer() -> void:
	if screen is PianoMenu:
		(screen as PianoMenu).show_duet_offer(duet.has_offer())


func _on_duet_started(run: PianoRun) -> void:
	if screen is PianoDuetLobby:
		_play(run)
	else:
		duet.leave()


func _on_duet_refused() -> void:
	if screen is PianoDuetLobby:
		(screen as PianoDuetLobby).show_refused()


func _on_partner_left() -> void:
	if screen is PianoScreen and (screen as PianoScreen).is_duet():
		(screen as PianoScreen).partner_left()


## Someone waits for a partner: told to people who walk around, not to one who is playing.
func _on_duet_notice(text: String) -> void:
	if not is_open():
		notice.emit(text)


func _on_notes(peer_id: int, batch: PackedInt32Array) -> void:
	if screen is PianoScreen and (screen as PianoScreen).is_duet() and peer_id == duet.partner_id:
		(screen as PianoScreen).partner_played(batch)


func _show_result(summary: Dictionary) -> void:
	var chart := chart_of(StringName(str(summary.song)))
	var difficulty := StringName(str(summary.difficulty))
	var new_record := false
	# A play that does not count (MG-piano-01) keeps no record or letter here either; online the server refuses it.
	var counts := PianoRules.counts(float(summary.accuracy), PianoScreen.PARAMS)
	report.send(summary, "" if counts else NOT_COUNTED_FORMAT % roundi(PianoScreen.PARAMS.min_counted_accuracy * 100.0))
	if counts:
		if not is_online():
			new_record = int(summary.score) > best_scores.get(_key, 0)
			best_scores[_key] = maxi(best_scores.get(_key, 0), int(summary.score))
		_note_letter(str(summary.letter))
		library.note_play(_key, str(summary.letter))
	round_finished.emit(place_id, summary)
	_claps.clear()
	var worst := (screen as PianoScreen).worst_phrase() if screen is PianoScreen else -1
	var result := RESULT.instantiate() as PianoResult
	_swap(result)
	result.set_touch_enabled(TouchSettings.is_enabled(settings))
	result.show_summary(chart.title, PianoScreen.DIFFICULTY_NAMES[difficulty], summary, new_record,
			has_item.call(PianoRules.HEADPHONES_ITEM), is_online())
	result.follow(report)
	if player_look.is_valid():
		result.show_player(player_look.call())
	result.show_practise(worst)
	result.focus_default()
	result.practise_requested.connect(func(index: int) -> void: _play(PianoRun.phrase_of(chart, difficulty, index, true)))
	result.replay_requested.connect(_start.bind(chart.song_id, difficulty))
	result.songs_requested.connect(_show_menu)
	result.leave_requested.connect(close)


func _load_favourites() -> void:
	library.favourites.clear()
	for id: Variant in settings.value(FAVOURITES_SECTION, FAVOURITES_KEY, PackedStringArray()):
		library.favourites.append(StringName(str(id)))


func _save_favourites() -> void:
	settings.set_value(FAVOURITES_SECTION, FAVOURITES_KEY, PackedStringArray(library.favourites))


func _request_board_soon(song_id: StringName, difficulty: StringName) -> void:
	_board_asked += 1
	if not is_online():
		return
	var asked := _board_asked
	await host.get_tree().create_timer(BOARD_WAIT).timeout
	if asked == _board_asked and screen is PianoMenu:
		_request_board(song_id, difficulty)


func _request_board(song_id: StringName, difficulty: StringName) -> void:
	if is_online():
		_net.request_board(PianoRules.GAME_ID, place_id, PianoChart.board_key(song_id, difficulty))


func _on_round_result(answer: Dictionary) -> void:
	if str(answer.get("game", "")) != PianoRules.GAME_ID:
		return
	if bool(answer.get("saved", false)):
		best_scores[_key] = maxi(best_scores.get(_key, 0), int(answer.get("best", 0)))
	var items: Array[StringName] = []
	for item_id: Variant in answer.get("items", []):
		items.append(StringName(str(item_id)))
	if is_same(answer, report.answer) and screen is PianoResult:  # an earlier play's is not shown
		(screen as PianoResult).show_saved(answer)
		_net.request_board(PianoRules.GAME_ID, place_id, _key)
	if not items.is_empty():
		items_received.emit(items)


func _on_board(board: Dictionary) -> void:
	if str(board.get("game", "")) != PianoRules.GAME_ID:
		return
	var key := str(board.get("variant", ""))
	if int(board.get("best", -1)) >= 0:
		best_scores[key] = maxi(best_scores.get(key, 0), int(board.best))
	# Every song's best play, so the whole list has its letters at once (a server of before has no such field).
	for song_key: String in board.get("accuracies", {}):
		library.letters[song_key] = PianoRules.letter(float(board.accuracies[song_key]), PianoScreen.PARAMS)
	if screen is PianoMenu:
		var menu := screen as PianoMenu
		menu.show_board(key, board)
		menu.refresh_letters()
		if float(board.get("best_accuracy", -1.0)) >= 0.0:
			menu.show_letter(key, PianoRules.letter(float(board.best_accuracy), PianoScreen.PARAMS))
			_note_letter(PianoRules.letter(float(board.best_accuracy), PianoScreen.PARAMS))
	elif screen is PianoResult and key == _key:
		(screen as PianoResult).show_board(board)
	elif screen is PianoScreen and key == _key:
		var names := PackedStringArray()
		for watcher: Variant in board.get("watching_names", []):
			names.append(str(watcher))
		(screen as PianoScreen).show_watching(names)


## Someone claps for a pianist. For this one it shows on the result, or as a notice once that was left; a play that has
## begun again is never disturbed.
func _on_clap(pianist_id: int, clapper_id: int) -> void:
	if not _net.is_me(pianist_id) or _net.room == null or screen is PianoScreen:
		return
	var node := _net.room.player_node(clapper_id)
	if node == null:
		return
	if screen is PianoResult:
		_claps.append(node.display_name)
		(screen as PianoResult).show_claps(_claps)
	else:
		notice.emit(CLAP_FORMAT % node.display_name)


func _note_letter(letter: String) -> void:
	if _best_letter.is_empty() or PianoRules.LETTERS.find(letter) < PianoRules.LETTERS.find(_best_letter):
		_best_letter = letter


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_menu) and not _menu.is_inside_tree():
		_menu.free()


func _swap(next: Control) -> void:
	if duet != null and duet.active and not (next is PianoDuetLobby or next is PianoScreen):
		duet.leave()
	if screen != null:
		host.remove_child(screen)
		if screen != _menu:
			screen.queue_free()
	screen = next
	if next != null:
		host.add_child(next)
