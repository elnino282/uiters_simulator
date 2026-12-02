class_name ChatWiring
extends RefCounted
## Room chat on the client (G2c, PD-047), split from the shell: the chat box and the emote bar send through the
## NetClient; each message the server sends back goes to the log and to a bubble over its sender (the local player,
## the sender's RemotePlayer, or its proxy inside a shared interior). The BubbleArranger lays out the bubbles of
## everyone drawn in the player's level (chat audit A2). On touch the Chat button carries the unread count.

var _net: NetClient
var _panel: ChatPanel
## Returns the local Player (it changes with the level).
var _player: Callable
## Returns the level's LevelPresence, or null outside a shared interior.
var _presence: Callable
## Peers whose chat the player hid (MiniCard's Ẩn tin, or a report; PD-084). Peer ids change with each join, so a room
## change clears it.
var _hidden: Dictionary[int, bool] = {}


func _init(net: NetClient, panel: ChatPanel, emote_bar: EmoteBar, arranger: BubbleArranger, player: Callable,
		presence: Callable, touch_hud: CampusTouchHud = null) -> void:
	_net = net
	_panel = panel
	_player = player
	_presence = presence
	net.chat_received.connect(_on_chat_received)
	net.system_message.connect(panel.add_system)
	panel.message_submitted.connect(net.send_chat)
	emote_bar.line_chosen.connect(net.send_chat)
	if arranger != null:
		arranger.source = speakers_here
	if touch_hud != null:
		panel.unread_changed.connect(touch_hud.set_chat_unread)
	net.room_joined.connect(func(_code: String) -> void: _hidden.clear())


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
	_panel.add_message(display_name, text, not _net.is_me(sender_id))
	if _net.is_me(sender_id):
		var player := _player.call() as Player
		if player != null:
			player.overhead().say(text)
	elif _net.room != null:
		var sender := _net.room.players.get_node_or_null(str(sender_id)) as RemotePlayer
		if sender != null:
			sender.say(text)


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
