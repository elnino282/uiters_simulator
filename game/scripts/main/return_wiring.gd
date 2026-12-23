class_name ReturnWiring
extends RefCounted
## A returning player's welcome in the shell (PX-46). The guard at gate A greets by name whenever a card is swiped.
## Entering a room for the first time that day with the first steps of the orientation quest behind them (Đi nhanh is
## open), the player finds the ReturnCard: the game last played (the server's `last`, DailyWiring), how many challenges
## the day has, and the event running. Chơi tiếp takes the player back to that game with its menu open (QuickTravel). The card
## never says how long the player was away, and nothing is lost by leaving it.
## The same card answers a friend's link that came too late (PX-26, show_gone): whose room it was, and the way to that
## game to ask the friend again.

const GREETING_FORMAT := "Chào %s!"
const GREETING := "Chào bạn!"
const LAST_FORMAT := "Lần trước: %s"
const TODAY_FORMAT := "Hôm nay: %d thử thách"
const TODAY_DONE := "Đã xong thử thách hôm nay"
const EVENT_FORMAT := "%s ở UIT, tới %s"
const CONTINUE := "Chơi tiếp"
const GONE_FORMAT := "Phòng %s của %s đã đóng"
const INVITE_AGAIN := "Rủ chơi lại"
const SETTINGS_SECTION := "daily"
const SETTINGS_KEY := "welcomed_day"
## The game IDs of saved rounds and of matches between players → [the game with its score (%d) if that says something,
## the QuickTravel target].
const GAMES := {
	ShootoutRules.GAME_ID: ["Ném bóng · %d điểm", &"shootout"],
	NpcMatchScoreGame.BASKETBALL: ["Bóng rổ · %d điểm", &"shootout"],
	NetMatchLobby.BASKETBALL: ["Bóng rổ", &"shootout"],
	NetMatchLobby.FOOTBALL: ["Bóng đá", &"football"],
	NpcMatchScoreGame.FOOTBALL: ["Bóng đá · %d bàn", &"football"],
	BadmintonScoreGame.GAME: ["Cầu lông", &"badminton"],
	"badminton": ["Cầu lông", &"badminton"],
	PoolRules.NPC_GAME_ID: ["Bida", &"pool"],
	PoolRules.GAME_ID: ["Bida", &"pool"],
	PingpongScoreGame.GAME: ["Bóng bàn", &"pingpong"],
	NetMatchLobby.PP: ["Bóng bàn", &"pingpong"],
	PianoRules.GAME_ID: ["Piano", &"piano"],
	ClassRules.GAME_ID: ["Lớp học", &"classroom"],
}

## The player's display name, "" when there is none (the shell).
var player_name: Callable = func() -> String: return ""
## (target: StringName) -> bool: Đi nhanh to `target`, whose menu opens there (the shell).
var travel: Callable
var _gameplay: GameplayRoot
var _daily: DailyWiring
var _card: ReturnCard
var _settings_path: String
var _facade: LevelFacade
## The player just entered a room and may still be welcomed.
var _waiting := false
## The game the card on show leads to ("" for none).
var _game := ""


func _init(net: NetClient, gameplay: GameplayRoot, daily: DailyWiring, card: ReturnCard, settings_path: String) -> void:
	_gameplay = gameplay
	_daily = daily
	_card = card
	_settings_path = settings_path
	net.room_joined.connect(_on_room_joined)
	net.disconnected.connect(func() -> void:
		_waiting = false
		card.dismiss())
	daily.changed.connect(_show)
	gameplay.modes.mode_changed.connect(_on_mode_changed)
	card.arrival_closed.connect(func(act: bool) -> void:
		if act:
			_go_to(_game))


func bind_level(facade: LevelFacade) -> void:
	_facade = facade
	if facade.gate != null and not facade.gate.card_shown.is_connected(_greet):
		facade.gate.card_shown.connect(_greet)


## The card's lines for what the server said of the player and the day; "" when it has nothing to say.
static func text_of(last: Dictionary, challenges: Array, event_name: String, event_until: String) -> String:
	var lines := PackedStringArray()
	var game: Array = GAMES.get(str(last.get("game", "")), [])
	if not game.is_empty():
		var played: String = game[0]
		lines.append(LAST_FORMAT % (played % int(last.get("score", 0)) if played.contains("%d") else played))
	var left := challenges.filter(func(row: Dictionary) -> bool: return not bool(row.get("done", false))).size()
	if left > 0:
		lines.append(TODAY_FORMAT % left)
	elif not challenges.is_empty():
		lines.append(TODAY_DONE)
	if not event_name.is_empty() and not event_until.is_empty():
		lines.append(EVENT_FORMAT % [event_name, event_until])
	return "\n".join(lines)


## A friend's link whose table is gone: `host_name`'s, of `game` (NetMatchLobby).
func show_gone(host_name: String, game: String) -> void:
	_waiting = false
	_game = game
	_card.show_waiting(GONE_FORMAT % [str(NetMatchLobby.NAMES[game]).to_lower(), host_name],
			INVITE_AGAIN if QuickTravel.unlocked(_gameplay.quest_tracker, true) else "")


## The QuickTravel target of a saved round's game, &"" for a game with none.
static func target_of(game_id: String) -> StringName:
	return GAMES[game_id][1] if GAMES.has(game_id) else &""


## Takes the player to `game_id`, with its menu open.
func _go_to(game_id: String) -> void:
	if target_of(game_id) != &"":
		travel.call(target_of(game_id))


func _on_room_joined(_code: String) -> void:
	_waiting = _gameplay.state.has_student_card and QuickTravel.unlocked(_gameplay.quest_tracker, true)


func _on_mode_changed(mode: ModeController.Mode) -> void:
	if mode == ModeController.Mode.EXPLORE:
		_show()
	else:
		_card.dismiss()


## Shows the card when the player walks in the room and today's list is in, unless this day had it already.
func _show() -> void:
	if not _waiting or _daily.day == 0 or not _gameplay.modes.is_exploring():
		return
	_waiting = false
	var settings := LocalSettings.new(_settings_path)
	if int(settings.value(SETTINGS_SECTION, SETTINGS_KEY, 0)) == _daily.day:
		return
	settings.set_value(SETTINGS_SECTION, SETTINGS_KEY, _daily.day)
	_game = str(_daily.last.get("game", ""))
	var text := text_of(_daily.last, _daily.challenges, _daily.event_name, _daily.event_until)
	if not text.is_empty():
		_card.show_arrived(text, CONTINUE if GAMES.has(_game) else "")


func _greet() -> void:
	var name: String = player_name.call()
	for node in _facade.npcs.get_children() if _facade != null and _facade.npcs != null else []:
		var guard := node as NPC
		if guard != null and guard.npc_id() == _facade.gate.subject_id:
			guard.say(GREETING if name.is_empty() else GREETING_FORMAT % name, _facade.player.global_position)
