class_name ChatWiring
extends RefCounted
## Room chat on the client (G2c, PD-047), split from the shell: the chat box and the emote bar send through the
## NetClient; each message the server sends back goes to the log and to a bubble over its sender (the local player,
## the sender's RemotePlayer, or its proxy inside a shared interior). The BubbleArranger lays out the bubbles of
## everyone drawn in the player's level (chat audit A2). On touch the Chat button carries the unread count. A speaker
## in another place than the player is named with it (P1-5). The chat settings (P1-8) set the text size, the bubbles
## and whether join and leave lines show. People seated together on benches (P2-3) keep their bubbles twice as long.
## A clap (PD-094) shows as hands over the one who claps, unless the settings ask for fewer expressions or only friends'.
## In a crowd the player's and friends' names always show (BubbleArranger.kept).
## Private messages between friends (P1-4) go through the friends channel.
## Every message the player sends waits in the ChatOutbox until the server confirms it (PD-097): refused, unanswered or cut
## off by a lost connection, it stays on the box to be sent again.

## The room's name in the box (no code: the box may be on a projector).
const PUBLIC_ROOM := "Phòng UIT"
const PUBLIC_ROOM_FORMAT := "Phòng UIT %d"
const PRIVATE_ROOM := "Phòng riêng"

var outbox := ChatOutbox.new()
var _net: NetClient
var _panel: ChatPanel
## Returns the local Player (it changes with the level).
var _player: Callable
## Returns the level's LevelPresence, or null outside a shared interior.
var _presence: Callable
## Peers whose chat the player hid (MiniCard's Ẩn tin, or a report; PD-084). Peer ids change with each join, so a room
## change clears it.
var _hidden: Dictionary[int, bool] = {}
## The name of a level id ("" is the campus); the shell sets it from LevelHost.
var level_name: Callable = func(_level: StringName) -> String: return ""
var _bubbles: bool = true
## Expressions (a clap, the offer to clap): none, or only those of friends (settings; apart from the bubbles).
var _expressions_reduced: bool = false
var _expressions_friends: bool = false
## Peers in the player's room who are friends.
var _friend_peers: Dictionary[int, bool] = {}
## Two seated players this close (pixels) talk at one bench: their bubbles last SEATED_SCALE times as long.
const SEATED_RADIUS := 40.0
const SEATED_SCALE := 2.0
var _join_lines: bool = true


func _init(net: NetClient, panel: ChatPanel, arranger: BubbleArranger, player: Callable,
		presence: Callable, touch_hud: CampusTouchHud = null) -> void:
	_net = net
	_panel = panel
	_player = player
	_presence = presence
	net.chat_received.connect(_on_chat_received)
	net.system_message.connect(_on_system)
	net.chat_confirmed.connect(outbox.confirm)
	net.chat_refused.connect(_on_refused)
	net.disconnected.connect(outbox.fail_all.bind(ChatOutbox.LOST))
	panel.bind_outbox(outbox)
	panel.message_submitted.connect(_send.bind(ChatOutbox.ROOM))
	panel.whisper_submitted.connect(func(account_id: int, text: String) -> void: _send(text, account_id))
	panel.retry_requested.connect(func(id: int) -> void:
		var entry := outbox.retry(id)
		if not entry.is_empty():
			_transmit(entry))
	panel.drop_requested.connect(outbox.drop)
	if arranger != null:
		arranger.source = speakers_here
		arranger.kept = func() -> Array: return _labels_here(true)
		arranger.listener = func() -> Vector2:
			var me := player.call() as Player
			return me.global_position if me != null else Vector2.INF
	if touch_hud != null:
		panel.unread_changed.connect(touch_hud.set_chat_unread)
	net.room_joined.connect(func(code: String) -> void:
		_hidden.clear()
		_friend_peers.clear()
		outbox.enter_room(code)
		panel.set_room_name(room_name(code))
		_bind_friends())


static func room_name(code: String) -> String:
	if not RoomRules.is_public(code):
		return PRIVATE_ROOM
	return PUBLIC_ROOM if code == RoomRules.PUBLIC_CODE else PUBLIC_ROOM_FORMAT % RoomRules.public_number(code)


func _bind_friends() -> void:
	if _net.friends != null and not _net.friends.whisper_received.is_connected(_on_whisper):
		_net.friends.whisper_received.connect(_on_whisper)
		_net.friends.friends_received.connect(_on_friends)


## The player says `text` in the room, as if written in the box.
func say(text: String) -> void:
	_send(text, ChatOutbox.ROOM)


## Sends `text` to the room, or to the friend `target`.
func _send(text: String, target: int) -> void:
	_transmit(outbox.entry(outbox.add(target, _net.room_code if target == ChatOutbox.ROOM else "", text)))


func _transmit(entry: Dictionary) -> void:
	var id := int(entry.id)
	if _net.room == null or not _net.is_online():
		outbox.fail(id, ChatOutbox.LOST)
		return
	if int(entry.target) == ChatOutbox.ROOM:
		_net.send_chat(str(entry.text), id)
	else:
		_net.friends.whisper(int(entry.target), str(entry.text), id)
	if _panel.is_inside_tree():
		_panel.get_tree().create_timer(ChatOutbox.SENDING_SECONDS).timeout.connect(outbox.expire.bind(id, int(entry.attempt)))


## A refusal without a reason is an empty message: there is nothing to send again.
func _on_refused(id: int, reason: String) -> void:
	if reason.is_empty():
		outbox.drop(id)
	else:
		outbox.fail(id, reason)


func _on_whisper(kind: int, account_id: int, display_name: String, text: String, id: int) -> void:
	match kind:
		NetFriends.WHISPER_REFUSED:
			_on_refused(id, text)
		NetFriends.WHISPER_OUT:
			if outbox.confirm(id):
				_panel.add_whisper(account_id, display_name, text, true)
		_:
			_panel.add_whisper(account_id, display_name, text, false)


func _on_friends(data: Dictionary) -> void:
	var online := {}
	var names := {}
	_friend_peers.clear()
	for row: Dictionary in data.get("friends", []):
		online[int(row.id)] = bool(row.get("online", false))
		names[int(row.id)] = str(row.get("name", ""))
		if int(row.get("peer", 0)) != 0:
			_friend_peers[int(row.peer)] = true
	_panel.set_friends(online, names)


## Applies the chat settings saved in `local` (SettingsPage keys).
func apply_settings(local: LocalSettings) -> void:
	_panel.set_text_large(bool(local.value(SettingsPage.SECTION, SettingsPage.CHAT_LARGE, false)))
	_bubbles = bool(local.value(SettingsPage.SECTION, SettingsPage.CHAT_BUBBLES, true))
	_join_lines = bool(local.value(SettingsPage.SECTION, SettingsPage.CHAT_PRESENCE, true))
	_expressions_reduced = bool(local.value(SettingsPage.SECTION, SettingsPage.EXPRESSIONS_REDUCED, false))
	_expressions_friends = bool(local.value(SettingsPage.SECTION, SettingsPage.EXPRESSIONS_FRIENDS, false))


## Hides (or shows again) what the peer says, for this player only.
func set_hidden(peer_id: int, hidden: bool) -> void:
	if hidden:
		_hidden[peer_id] = true
	else:
		_hidden.erase(peer_id)


func is_hidden(peer_id: int) -> bool:
	return _hidden.has(peer_id)


## Adds the message to the log and shows it in a bubble over the sender.
func _on_chat_received(sender_id: int, display_name: String, text: String) -> void:
	if _hidden.has(sender_id):
		return
	var sender: RemotePlayer = null
	if not _net.is_me(sender_id) and _net.room != null:
		sender = _net.room.players.get_node_or_null(str(sender_id)) as RemotePlayer
	var place := ""
	if sender != null and sender.level_id != _net.level_id:
		place = str(level_name.call(sender.level_id))
	var mine := _net.is_me(sender_id)
	_panel.add_message(display_name, text, not mine, place, 0 if mine else sender_id)
	show_bubble(sender_id, ChatRules.GREETING if _greets_a_member(text) else text)


## A greeting names a member (PX-27): the log keeps the name, the bubble needs only the greeting.
func _greets_a_member(text: String) -> bool:
	return _net.room != null and _net.room.players.get_children().any(func(node: Node) -> bool:
		return node is RemotePlayer and text == ChatRules.greeting_to((node as RemotePlayer).display_name))


## A bubble over a room member's head (or the player's own), unless the player turned bubbles off or hid them.
func show_bubble(sender_id: int, text: String) -> void:
	if not _bubbles or _hidden.has(sender_id):
		return
	var sender: RemotePlayer = null
	if not _net.is_me(sender_id) and _net.room != null:
		sender = _net.room.player_node(sender_id)
	var player := _player.call() as Player
	if _net.is_me(sender_id):
		if player != null:
			player.overhead().say(text, SEATED_SCALE if _seated_near(player, null) else 1.0)
	elif sender != null:
		sender.say(text, SEATED_SCALE if _seated_near(player, sender) else 1.0)


## Whether the player wants to see the expressions of `peer_id`.
func shows_expressions(peer_id: int) -> bool:
	if _expressions_reduced or _hidden.has(peer_id):
		return false
	return not _expressions_friends or _net.is_me(peer_id) or _friend_peers.has(peer_id)


## A room member (or the player) claps.
func show_clap(peer_id: int) -> void:
	if not shows_expressions(peer_id):
		return
	var player := _player.call() as Player
	if _net.is_me(peer_id):
		if player != null:
			player.overhead().clap()
			player.paperdoll().clap(OverheadLabels.CLAP_SECONDS)
		return
	var member := _net.room.player_node(peer_id) if _net.room != null else null
	if member != null:
		member.clap()


## Whether the player sits on a bench with `other` (or, for null, with anyone in the room) close by.
func _seated_near(player: Player, other: RemotePlayer) -> bool:
	if player == null or not player.is_sitting() or _net.room == null:
		return false
	var others: Array = [other] if other != null else _net.room.players.get_children()
	return others.any(func(node: Node) -> bool:
		return node is RemotePlayer and (node as RemotePlayer).on_bench and not _net.is_me((node as RemotePlayer).peer_id) \
				and (node as RemotePlayer).level_id == _net.level_id \
				and (node as RemotePlayer).global_position.distance_to(player.global_position) <= SEATED_RADIUS)


func _on_system(text: String) -> void:
	if _join_lines or not ChatRules.is_presence_line(text):
		_panel.add_system(text)


## The OverheadLabels of everyone drawn in the player's level: the player, and each member here (its proxy inside a
## shared interior), the same members a pointer can pick (PlayerCardWiring.members_here).
func speakers_here() -> Array:
	return _labels_here(false)


## How far above its feet the name tag of a member drawn in the player's level reaches.
func label_top(peer_id: int) -> float:
	var presence := _presence.call() as LevelPresence
	var figure: Node2D = _net.room.player_node(peer_id) if _net.room != null else null
	if presence != null:
		figure = presence.proxy_of(peer_id)
	if figure == null:
		return 0.0
	var labels: OverheadLabels = figure.call(&"overhead")
	return -(labels.position.y + labels.tag_rect().position.y)


## The OverheadLabels drawn in the player's level, the player's own first; with `friends_only`, only the player's and
## friends' (their names show in a crowd).
func _labels_here(friends_only: bool) -> Array:
	var out: Array = []
	var player := _player.call() as Player
	if player != null and player.is_visible_in_tree():
		out.append(player.overhead())
	if _net.room == null:
		return out
	var presence := _presence.call() as LevelPresence
	for node in _net.room.players.get_children():
		var member := node as RemotePlayer
		if member == null or _net.is_me(member.peer_id) or (friends_only and not _friend_peers.has(member.peer_id)):
			continue
		if presence != null:
			var proxy := presence.proxy_of(member.peer_id)
			if proxy != null:
				out.append(proxy.overhead())
		elif member.is_visible_in_tree():
			out.append(member.overhead())
	return out
