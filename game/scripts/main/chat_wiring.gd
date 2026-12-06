class_name ChatWiring
extends RefCounted
## Room chat on the client (G2c, PD-047), split from the shell: the chat box and the emote bar send through the
## NetClient; each message the server sends back goes to the log and to a bubble over its sender (the local player,
## the sender's RemotePlayer, or its proxy inside a shared interior). The BubbleArranger lays out the bubbles of
## everyone drawn in the player's level (chat audit A2). On touch the Chat button carries the unread count. A speaker
## in another place than the player is named with it (P1-5). The chat settings (P1-8) set the text size, the bubbles
## and whether join and leave lines show. People seated together on benches (P2-3) keep their bubbles twice as long.
## Private messages between friends (P1-4) go through the friends channel.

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
## Two seated players this close (pixels) talk at one bench: their bubbles last SEATED_SCALE times as long.
const SEATED_RADIUS := 40.0
const SEATED_SCALE := 2.0
var _join_lines: bool = true


func _init(net: NetClient, panel: ChatPanel, emote_bar: EmoteBar, arranger: BubbleArranger, player: Callable,
		presence: Callable, touch_hud: CampusTouchHud = null) -> void:
	_net = net
	_panel = panel
	_player = player
	_presence = presence
	net.chat_received.connect(_on_chat_received)
	net.system_message.connect(_on_system)
	panel.message_submitted.connect(net.send_chat)
	emote_bar.line_chosen.connect(net.send_chat)
	if arranger != null:
		arranger.source = speakers_here
	if touch_hud != null:
		panel.unread_changed.connect(touch_hud.set_chat_unread)
	net.room_joined.connect(func(_code: String) -> void:
		_hidden.clear()
		_bind_friends())
	panel.whisper_submitted.connect(func(account_id: int, text: String) -> void:
		if _net.friends != null:
			_net.friends.whisper(account_id, text))


func _bind_friends() -> void:
	if _net.friends != null and not _net.friends.whisper_received.is_connected(_on_whisper):
		_net.friends.whisper_received.connect(_on_whisper)


func _on_whisper(kind: int, display_name: String, text: String) -> void:
	if kind == NetFriends.WHISPER_REFUSED:
		_panel.add_system(text)
	else:
		_panel.add_whisper(display_name, text, kind == NetFriends.WHISPER_OUT)


## Applies the chat settings saved in `local` (SettingsPage keys).
func apply_settings(local: LocalSettings) -> void:
	_panel.set_text_large(bool(local.value(SettingsPage.SECTION, SettingsPage.CHAT_LARGE, false)))
	_bubbles = bool(local.value(SettingsPage.SECTION, SettingsPage.CHAT_BUBBLES, true))
	_join_lines = bool(local.value(SettingsPage.SECTION, SettingsPage.CHAT_PRESENCE, true))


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
	_panel.add_message(display_name, text, not _net.is_me(sender_id), place)
	show_bubble(sender_id, text)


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


## Whether the player sits on a bench with `other` (or, for null, with anyone in the room) close by.
func _seated_near(player: Player, other: RemotePlayer) -> bool:
	if player == null or not player.is_sitting() or _net.room == null:
		return false
	var others: Array = [other] if other != null else _net.room.players.get_children()
	return others.any(func(node: Node) -> bool:
		return node is RemotePlayer and (node as RemotePlayer).on_bench and not _net.is_me((node as RemotePlayer).peer_id) \
				and (node as RemotePlayer).global_position.distance_to(player.global_position) <= SEATED_RADIUS)


func _on_system(text: String) -> void:
	if _join_lines or not ChatRules.is_presence_line(text):
		_panel.add_system(text)


## The OverheadLabels of everyone drawn in the player's level: the player, and each member here (its proxy inside a
## shared interior), the same members a pointer can pick (PlayerCardWiring.members_here).
func speakers_here() -> Array:
	var out: Array = []
	var player := _player.call() as Player
	if player != null and player.is_visible_in_tree():
		out.append(player.overhead())
	if _net.room == null:
		return out
	var presence := _presence.call() as LevelPresence
	for node in _net.room.players.get_children():
		var member := node as RemotePlayer
		if member == null or _net.is_me(member.peer_id):
			continue
		if presence != null:
			var proxy := presence.proxy_of(member.peer_id)
			if proxy != null:
				out.append(proxy.overhead())
		elif member.is_visible_in_tree():
			out.append(member.overhead())
	return out
