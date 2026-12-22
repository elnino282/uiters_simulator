class_name GreetWiring
extends RefCounted
## Greeting another player with one press (PX-27), split from the shell. With a member of the room within RANGE whom the
## player has not greeted today, the [E] prompt offers "Chào <tên>", or "Chào lại" when that member greeted first
## (GreetOffer: an NPC, a door or a table within reach always goes before it). Pressed, the player turns to them and says
## ChatRules.greeting_to() in the room chat, so the server's rate, mutes, filter and blocks apply as to any line, and it
## remembers who greeted whom today (ServerChat). Where a pair stands comes with the member's profile card ("greeting"),
## asked once for someone who comes near and again after KEEP_SECONDS. Nobody is offered whose chat the player hid, nor
## anyone with a block between the two.

## A pair's greeting changed while the player looks on (the mini card shows it).
signal changed(peer_id: int, greeting: ChatRules.Greeting)

## Three tiles.
const RANGE := 48.0
## How much nearer (pixels) someone else has to be to take the offer from the one it stands on.
const SWITCH_MARGIN := 6.0
## How long the server's word on a pair is kept, and the time between two questions: the server allows an account two
## database requests a second for everything.
const KEEP_SECONDS := 60.0
const ASK_SECONDS := 1.0
const PROMPT_FORMAT := "Chào %s"
const REPLY_PROMPT := "Chào lại"
const HEARD_FORMAT := "%s chào bạn"

var _net: NetClient
var _chat: ChatWiring
var _toast: Toast
## The members in the player's level, as PlayerPicker.candidates: [peer, world position]; empty while not exploring.
var _members: Callable
var _player: Callable
## Peer → [ChatRules.Greeting, until when it is not asked again].
var _known: Dictionary[int, Array] = {}
var _next_ask: float = 0.0
## The member whose greeting is on its way to the server (0: none).
var _sending: int = 0
var _offered: int = 0


func _init(net: NetClient, chat: ChatWiring, toast: Toast, members: Callable, player: Callable) -> void:
	_net = net
	_chat = chat
	_toast = toast
	_members = members
	_player = player
	net.profile_received.connect(func(profile: Dictionary) -> void:
		_known[int(profile.get("peer", 0))] = [int(profile.get("greeting", ChatRules.Greeting.CLOSED)), RemotePlayer.now() + KEEP_SECONDS])
	net.chat_received.connect(_on_line)
	net.chat_refused.connect(func(_id: int, _reason: String) -> void: _sending = 0)
	net.room_joined.connect(func(_code: String) -> void:
		_forget()
		if not net.friends.event_received.is_connected(_on_event):
			net.friends.event_received.connect(_on_event)
			# A block, or one lifted, sends the list again: what was known may be over.
			net.friends.friends_received.connect(func(_data: Dictionary) -> void: _forget()))


## The level's player gets an offer of its own (the campus keeps its one while the player is in a building).
func bind_level(level: LevelFacade) -> void:
	if level.player == null or level.detector == null or level.player.has_node("GreetOffer"):
		return
	var offer := GreetOffer.new()
	offer.name = "GreetOffer"
	offer.choose = choose
	offer.detector = level.detector
	offer.interacted.connect(func(_actor: Node2D) -> void: greet(offer.peer))
	level.player.add_child(offer)


## Whom the prompt offers to greet (GreetOffer.choose): of the members within RANGE, one who greeted the player first,
## then the nearest.
func choose() -> Dictionary:
	var player := _player.call() as Player
	var best := {}
	var best_score := INF
	for entry: Array in (_members.call() if player != null else []):
		var peer_id := int(entry[0])
		var distance := (entry[1] as Vector2).distance_to(player.global_position)
		if distance > RANGE or peer_id == _sending or _chat.is_hidden(peer_id):
			continue
		var state := _state_of(peer_id)
		if state != ChatRules.Greeting.OPEN and state != ChatRules.Greeting.HEARD:
			continue
		var score := distance - (SWITCH_MARGIN if peer_id == _offered else 0.0) - (RANGE * 2.0 if state == ChatRules.Greeting.HEARD else 0.0)
		if score < best_score:
			best_score = score
			best = {"peer": peer_id, "at": entry[1], "prompt": REPLY_PROMPT if state == ChatRules.Greeting.HEARD else PROMPT_FORMAT % _name_of(peer_id)}
	_offered = int(best.get("peer", 0))
	if _offered != 0:
		best["top"] = _chat.label_top(_offered)
	return best


## The player greets a member of the room: from the prompt, or with Chào on the mini card.
func greet(peer_id: int) -> void:
	if peer_id == 0 or _name_of(peer_id).is_empty():
		return
	_sending = peer_id
	var player := _player.call() as Player
	for entry: Array in _members.call():
		if int(entry[0]) == peer_id and player != null and not player.is_sitting():
			player.face_toward(entry[1])
	_chat.say(ChatRules.greeting_to(_name_of(peer_id)))


func _state_of(peer_id: int) -> ChatRules.Greeting:
	var known: Array = _known.get(peer_id, [ChatRules.Greeting.CLOSED, 0.0])
	var now := RemotePlayer.now()
	if now >= float(known[1]) and now >= _next_ask:
		_next_ask = now + ASK_SECONDS
		_net.request_profile(peer_id)
	return known[0]


## The player's own greeting came back from the server.
func _on_line(sender_id: int, _display_name: String, text: String) -> void:
	if not _net.is_me(sender_id) or _net.room == null:
		return
	for node in _net.room.players.get_children():
		var member := node as RemotePlayer
		if member != null and text == ChatRules.greeting_to(member.display_name):
			_sending = 0
			_mark(member.peer_id, ChatRules.Greeting.SAID)


## Someone greets the player for the first time today.
func _on_event(kind: String, display_name: String) -> void:
	if kind != "greeted" or _net.room == null:
		return
	for node in _net.room.players.get_children():
		var member := node as RemotePlayer
		if member != null and member.display_name == display_name and not _chat.is_hidden(member.peer_id):
			_mark(member.peer_id, ChatRules.Greeting.HEARD)
			if _chat.shows_expressions(member.peer_id):
				_toast.show_message(HEARD_FORMAT % display_name)


## One side greeted. A pair not known yet is asked about when it matters.
func _mark(peer_id: int, side: ChatRules.Greeting) -> void:
	var known: Array = _known.get(peer_id, [])
	if known.is_empty() or known[0] in [ChatRules.Greeting.CLOSED, ChatRules.Greeting.MET, side]:
		return
	known[0] = side if known[0] == ChatRules.Greeting.OPEN else ChatRules.Greeting.MET
	changed.emit(peer_id, known[0])


func _forget() -> void:
	_known.clear()
	_sending = 0


func _name_of(peer_id: int) -> String:
	var member := _net.room.player_node(peer_id) if _net.room != null else null
	return member.display_name if member != null else ""
