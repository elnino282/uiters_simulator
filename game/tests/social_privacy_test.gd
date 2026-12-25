extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/social_privacy_test.gd
## Three players on a real server: An and Chi are bare clients (Chi with a chat box), Binh plays in the shell.
## Privacy: An's private message reaches Binh only; Chi gets nothing and no head carries a bubble. The two-player demo
## (PLAYTEST): private message → invitation to the piano → the arrow through the Tòa A door → An finishes a song → Binh
## claps. Ẩn tin hides An's room chat for Binh alone. Chặn ends the invitations waiting and the walk under way on both
## sides, and stops messages, claps, greetings and new invitations both ways; Chi still hears both (PD-084, PD-098).
## Greeting with one press (PX-27): An greets, Binh reads it and greets back; nobody hidden or blocked is offered.

const GAME_SCENE := "res://scenes/main/game.tscn"
const TEST_SETTINGS := "user://test_social_privacy_settings.cfg"
const LEVEL := &"level_toa_a"
const PIANO_PLACE := &"loc_piano_toa_a"
const GAME := PianoRules.GAME_ID
const SONG := "song_ode_to_joy_v2"
const AT_PIANO := Vector2(664, 512)
const AWAY := Vector2(1000, 600)
const PARAMS: PianoParams = preload("res://data/minigames/piano/piano.tres")

var server: NetServer
var an: Dictionary
var chi: Dictionary
var net_a: NetClient
var net_c: NetClient
var game: GameShell
var a_id: int
var a_account: int
var b_id: int
var b_account: int
var now := [1_800_000_000]
var piano_now := [1000.0]
var meets_now := [0.0]


func run_tests() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	await _start()
	await _test_private_message()
	await _test_greeting()
	await _test_demo()
	await _test_hide()
	await _test_block()
	game.net.disconnect_from_server()
	game.queue_free()
	NetTestSupport.cleanup(server, [an, chi])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	await ticks(2)


func _start() -> void:
	server = NetTestSupport.start_server(self)
	server.scores.clock = func() -> int: return now[0]
	server.piano.clock = func() -> float: return piano_now[0]
	server.meets.uptime = func() -> float: return meets_now[0]
	an = await _join("An")
	chi = await _join("Chi")
	net_a = an.net as NetClient
	net_c = chi.net as NetClient
	var panel := (load("res://scenes/ui/chat_panel.tscn") as PackedScene).instantiate() as ChatPanel
	(chi.holder as Node).add_child(panel)
	chi["panel"] = panel
	chi["chat"] = ChatWiring.new(net_c, panel, null, func() -> Player: return null, func() -> LevelPresence: return null)
	game = (load(GAME_SCENE) as PackedScene).instantiate() as GameShell
	game.settings_path = TEST_SETTINGS
	game.net.server_url = NetTestSupport.url(server)
	root.add_child(game)
	check(await NetTestSupport.login_shell(self, game, "Binh"), "Binh logs in, in the shell")
	(game.room_screen.get_node("%JoinPublic") as Button).pressed.emit()
	check(await _wait(func() -> bool: return game.chat_panel.visible), "All three are in UIT")
	a_id = net_a.api.get_unique_id()
	b_id = game.net.api.get_unique_id()
	a_account = server.login.account_of(a_id)
	b_account = server.login.account_of(b_id)
	_befriend()
	check(await _wait(func() -> bool:
		return game.net.room.player_node(a_id) != null and net_c.room.player_node(a_id) != null and net_a.room.player_node(b_id) != null), "and see each other")


func _join(display_name: String) -> Dictionary:
	var client: Dictionary = NetTestSupport.make_client(self, display_name)
	var net := client.net as NetClient
	net.connect_to(NetTestSupport.url(server))
	await _wait(func() -> bool: return net.is_online())
	check(await NetTestSupport.login(self, client, display_name), "%s logs in" % display_name)
	net.join(display_name, RoomRules.PUBLIC_CODE)
	check(await _wait(func() -> bool: return net.room != null), "%s is in UIT" % display_name)
	return client


func _befriend() -> void:
	server.accounts.add_friend_request(a_account, b_account, 1)
	server.accounts.accept_friend(a_account, b_account)
	server.friends.push(a_account)
	server.friends.push(b_account)


func _test_private_message() -> void:
	var c_whispers := record(net_c.friends.whisper_received)
	var c_chat := record(net_c.chat_received)
	var c_panel := chi.panel as ChatPanel
	net_a.friends.whisper(b_account, "ra sảnh Tòa A nghe đàn nhé", 1)
	check(await _wait(func() -> bool: return game.chat_panel.private_unread() == 1), "An's private message reaches Binh")
	await ticks(20)
	check(c_whispers.is_empty() and c_chat.is_empty() and not c_panel.log_text().contains("nghe đàn"), "Chi receives nothing")
	check(not _bubble(net_c) and not _bubble(game.net), "and nobody sees a bubble over An")
	check(not game.chat_panel.log_text().contains("nghe đàn"), "nor is it written on Binh's closed box")
	# The same checks see a room message, so they are not blind.
	net_a.send_chat("chào cả phòng", 2)
	check(await _wait(func() -> bool: return c_chat.size() == 1 and _bubble(net_c) and _bubble(game.net)), "A room message does reach both, with a bubble")


## PX-27 on the campus: An and Chi stand by Binh. The prompt offers the nearest, then whoever greeted first.
func _test_greeting() -> void:
	server.chat.clock = func() -> int: return now[0]
	var notices: Array[String] = []
	game.toast.message_shown.connect(func() -> void: notices.append(game.toast.current()))
	var heard := GreetWiring.HEARD_FORMAT % "An"
	var player := game.gameplay.player
	var detector := game.level_host.facade().detector
	# Away from the spawn and from anything to press E on.
	var at := await _clear_place()
	await _stand(chi, at + Vector2(-20, 0))
	await _stand(an, at + Vector2(30, 0))
	check(await _wait(func() -> bool: return _prompt() == "Chào Chi"), "Two people near: the prompt offers to greet the nearer one (%s)" % _prompt())
	await _stand(chi, at + Vector2(-200, 0))
	check(await _wait(func() -> bool: return _prompt() == "Chào An"), "Chi walks off: it offers An (%s)" % _prompt())
	check((detector.focus as GreetOffer).peer == a_id and game.gameplay.prompt.is_visible_in_tree(), "over An's head")
	var labels := game.net.room.player_node(a_id).overhead()
	var tag := labels.get_global_transform_with_canvas() * labels.tag_rect()
	var prompt := game.gameplay.prompt.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, game.gameplay.prompt.size)
	check(not prompt.intersects(tag) and absf(prompt.get_center().x - tag.get_center().x) < prompt.size.x, "clear of An's name (%s, %s)" % [prompt, tag])
	player.paperdoll().set_facing(&"left")
	var a_events := record(net_a.friends.event_received)
	var c_events := record(net_c.friends.event_received)
	var c_chat := record(net_c.chat_received)
	server.chat._rate.forget(b_account)
	await tap_action(&"interact")
	check_eq(player.paperdoll().facing, &"right", "E: Binh turns to An")
	check(await _wait(func() -> bool: return a_events == [["greeted", "Binh"]]), "and An is told that Binh greets")
	check(await _wait(func() -> bool: return player.overhead().bubble_text() == ChatRules.GREETING), "Chào! stands over Binh's own head")
	check(await _wait(func() -> bool: return c_chat.size() == 1) and c_events.is_empty(), "Chi only reads the line")
	check(net_c.room.player_node(b_id).overhead().bubble_text() == ChatRules.GREETING, "with Chào! over Binh")
	check(game.chat_panel.log_text().contains("Chào An!"), "The log names An")
	check(await _wait(func() -> bool: return detector.focus == null), "Greeted: the prompt goes, for the rest of the day")
	await _card()
	var greet := game.mini_card.find_child("Greet", true, false) as Button
	check(greet.is_visible_in_tree() and greet.disabled and greet.text == MiniCard.GREETED, "An's card reads Đã chào")
	server.chat._rate.forget(a_account)
	net_a.send_chat(ChatRules.greeting_to("Binh"), 30)
	check(await _wait(func() -> bool: return _shared().contains(MiniCard.MET)), "An greets back: the open card says Đã gặp hôm nay (%s)" % _shared())
	check(await _wait(func() -> bool: return notices.has(heard)), "and Binh reads '%s' (%s)" % [heard, notices])
	await tap_action(&"pause")
	check(not game.mini_card.visible and game.gameplay.modes.is_exploring(), "Esc closes the card and opens no menu")
	await ticks(20)
	check(not game.mini_card.visible, "and the card stays closed")
	await tap_action(&"pause")
	check_eq(game.gameplay.modes.current(), ModeController.Mode.MENU, "The next Esc opens the menu")
	await tap_action(&"pause")
	check(await _wait(func() -> bool: return game.gameplay.modes.is_exploring()), "and one more closes it")
	# A new day: An greets first.
	now[0] += DailyRules.DAY
	game.greet._forget()
	await _stand(chi, at + Vector2(-16, 0))
	check(await _wait(func() -> bool: return _prompt() == "Chào Chi"), "The next day everyone can be greeted again (%s)" % _prompt())
	await _wait(func() -> bool: return game.greet._known.has(a_id))
	server.chat._rate.forget(a_account)
	net_a.send_chat(ChatRules.greeting_to("Binh"), 31)
	check(await _wait(func() -> bool: return _prompt() == "Chào lại" and (detector.focus as GreetOffer).peer == a_id),
			"An greets first: the prompt turns to An, Chào lại, before the nearer Chi (%s)" % _prompt())
	a_events.clear()
	server.chat._rate.forget(b_account)
	await tap_action(&"interact")
	check(await _wait(func() -> bool: return a_events == [["greeted", "Binh"]]), "One press answers")
	check(await _wait(func() -> bool: return _prompt() == "Chào Chi"), "and the prompt goes on to Chi")
	# Ẩn tin: the player offers no greeting to someone it does not want to read, and reads none.
	now[0] += DailyRules.DAY
	game.greet._forget()
	await _stand(chi, at + Vector2(-200, 0))
	check(await _wait(func() -> bool: return _prompt() == "Chào An"), "Another day, An is offered (%s)" % _prompt())
	game.chat.set_hidden(a_id, true)
	check(await _wait(func() -> bool: return detector.focus == null), "Ẩn tin: An is no longer offered")
	await _wait(func() -> bool: return game.toast.current().is_empty())
	notices.clear()
	server.chat._rate.forget(a_account)
	net_a.send_chat(ChatRules.greeting_to("Binh"), 32)
	check(await _wait(func() -> bool: return server.chat.greeting(b_id, a_id) == ChatRules.Greeting.HEARD), "An greets all the same")
	await ticks(20)
	check(detector.focus == null and notices.is_empty(), "Binh sees neither the greeting nor Chào lại")
	game.chat.set_hidden(a_id, false)


func _test_demo() -> void:
	await _enter(an, AT_PIANO)
	var a_meets := record(net_a.friends.meet_changed)
	var c_meets := record(net_c.friends.meet_changed)
	_ask(MeetRules.PIANO)
	check(await _wait(func() -> bool: return game.invite_card.mode == InviteCard.Mode.INVITE), "An's invitation is a card in front of Binh")
	check(game.invite_card.text().contains("An") and game.invite_card.text().contains("Sảnh Tòa A"), "naming An and the place (%s)" % game.invite_card.text())
	(game.invite_card.get_node("%Accept") as Button).pressed.emit()
	check(await _wait(func() -> bool: return game.meet.is_guiding()), "Đồng ý starts the walk")
	var door := game.gameplay.guidance.meet_target() as LevelExit
	check(door != null and door.target_level == LEVEL, "The arrow points at the Tòa A door")
	if door == null:
		return
	game.gameplay.player.global_position = door.global_position + Vector2(0, 14)
	await ticks(6)
	await tap_action(&"interact")
	check(await _wait(func() -> bool: return game.level_host.facade() != null and game.level_host.facade().level_id == LEVEL), "which leads inside")
	await ticks(6)
	var piano := game.gameplay.guidance.meet_target()
	check(piano is Interactable and String((piano as Interactable).subject_id) == str(MeetRules.INSIDE[MeetRules.PIANO]), "Inside it points at the piano (%s)" % piano)
	if piano == null:
		return
	game.gameplay.player.global_position = piano.global_position + Vector2(0, 14)
	check(await _wait(func() -> bool: return game.invite_card.mode == InviteCard.Mode.ARRIVED), "At the piano the walk ends")
	check_eq(game.invite_card.text(), MeetWiring.LISTEN_FORMAT % "An", "and the card says to listen to An")
	check(await _wait(func() -> bool: return _states(a_meets).has(MeetRules.State.ARRIVED)), "An is told that Binh came")
	check(c_meets.is_empty(), "Chi knows nothing of the invitation")
	(game.invite_card.get_node("%Decline") as Button).pressed.emit()
	var claps := record(net_a.piano_clap_received)
	await _finish_song()
	check(await _wait(func() -> bool: return game.clap_card.visible), "An finishes a song: Binh is offered to clap")
	await tap_action(&"piano_clap")
	check(await _wait(func() -> bool: return claps == [[a_id, b_id]]), "and the clap reaches An")


## Ẩn tin: on Binh's machine only, and only what An says to the room.
func _test_hide() -> void:
	var c_chat := record(net_c.chat_received)
	await _card()
	var hide_button := game.mini_card.find_child("Hide", true, false) as Button
	hide_button.pressed.emit()
	net_a.send_chat("Binh đã ẩn tin", 10)
	check(await _wait(func() -> bool: return c_chat.size() == 1), "Ẩn tin: Chi still reads An")
	await ticks(20)
	check(not game.chat_panel.log_text().contains("Binh đã ẩn tin"), "Binh does not")
	var unread := game.chat_panel.private_unread()
	server.chat._rate.forget(server.login.account_of(a_id))  # An has written a lot in a short time (the rate is the account's)
	net_a.friends.whisper(b_account, "còn nhắn riêng được", 11)
	check(await _wait(func() -> bool: return game.chat_panel.private_unread() == unread + 1), "An can still write to Binh in private")
	await _enter(an, AWAY)
	_ask(MeetRules.HERE)
	check(await _wait(func() -> bool: return game.invite_card.mode == InviteCard.Mode.INVITE), "and still invite Binh")
	hide_button.pressed.emit()


func _test_block() -> void:
	# An invitation waits on the card, and one into a match.
	var waiting := game.meet.inbox.waiting()
	check_eq(waiting.size(), 1, "One invitation waits")
	var id := waiting[0].id if not waiting.is_empty() else 0
	game.meet.receive_match(a_id, "An rủ bạn 1v1", &"court_a", &"friend_1v1")
	check_eq(game.meet.inbox.waiting().size(), 2, "and one into a match")
	var a_meets := record(net_a.friends.meet_changed)
	var b_meets := record(game.net.friends.meet_changed)
	await _block()
	check(await _wait(func() -> bool: return game.meet.inbox.is_empty()), "Chặn takes both invitations back")
	check(not game.invite_card.visible and not game.invite_badge.visible, "with the card and the badge")
	check(await _wait(func() -> bool: return _states(a_meets).has(MeetRules.State.REVOKED)), "An's side drops it too")
	game.net.friends.meet_answer(id, MeetRules.Answer.YES)
	check(await _wait(func() -> bool: return _states(b_meets).has(MeetRules.State.GONE)), "A yes to it now is refused by the server")
	check(not game.meet.is_guiding(), "and leads nowhere")

	# Nothing new crosses, either way; Chi still hears both.
	var b_chat := record(game.net.chat_received)
	var a_chat := record(net_a.chat_received)
	var c_chat := record(net_c.chat_received)
	var a_whispers := record(net_a.friends.whisper_received)
	var b_whispers := record(game.net.friends.whisper_received)
	var claps := record(net_a.piano_clap_received)
	a_meets.clear()
	net_a.send_chat("An nói với phòng", 20)
	game.net.send_chat("Binh nói với phòng", 21)
	check(await _wait(func() -> bool: return c_chat.size() == 2), "Chi hears An and Binh")
	server.chat._rate.forget(server.login.account_of(a_id))
	net_a.friends.whisper(b_account, "sao không trả lời", 22)
	_ask(MeetRules.PIANO)
	check(await _wait(func() -> bool: return a_whispers.size() == 1 and not a_meets.is_empty()), "An's private message and invitation are answered")
	check(int(a_whispers[0][0]) == NetFriends.WHISPER_REFUSED and a_whispers[0][3] == ServerFriends.WHISPER_NOT_FRIENDS and _states(a_meets) == [MeetRules.State.REFUSED], "with a refusal")
	await _enter(an, AT_PIANO)
	await _finish_song()
	game.net.send_piano_clap(a_id)
	await ticks(30)
	check(_from(b_chat, a_id).is_empty() and b_whispers.is_empty() and game.meet.inbox.is_empty(), "Binh gets no message and no invitation from An")
	check(not game.clap_card.visible and claps.is_empty(), "no offer to clap, and no clap crosses")
	check(_from(a_chat, b_id).is_empty(), "and An gets nothing from Binh")

	# Nor a greeting (PX-27): none is offered on the prompt or the card, and one typed by hand is told to nobody.
	now[0] += DailyRules.DAY
	game.greet._forget()
	game.chat.set_hidden(a_id, false)  # Chặn hides An's chat here too: shown again, the server's block still stands.
	var b_events := record(game.net.friends.event_received)
	var a_events := record(net_a.friends.event_received)
	game.gameplay.player.global_position = AT_PIANO + Vector2(0, 40)
	server.chat._rate.forget(a_account)
	server.chat._rate.forget(b_account)
	net_a.send_chat(ChatRules.greeting_to("Binh"), 40)
	game.net.send_chat(ChatRules.greeting_to("An"), 41)
	check(await _wait(func() -> bool: return _from(c_chat, a_id).size() == 2 and _from(c_chat, b_id).size() == 2), "Both greet by hand: Chi reads both")
	check(await _wait(func() -> bool: return game.greet._known.has(a_id)), "Binh stands by An")
	await ticks(20)
	check(b_events.is_empty() and a_events.is_empty(), "Neither is told")
	check_eq([server.chat.greeting(a_id, b_id), server.chat.greeting(b_id, a_id)], [ChatRules.Greeting.CLOSED, ChatRules.Greeting.CLOSED], "nothing is remembered")
	check_eq(game.greet.choose(), {}, "and the prompt never offers An")
	await _card()
	check(not (game.mini_card.find_child("Greet", true, false) as Button).visible, "nor does An's card")
	game.mini_card.hide()

	# A walk under way ends the same way.
	game.net.friends.unblock(a_account)
	check(await _wait(func() -> bool: return not server.moderation.accounts_blocked(a_account, b_account)), "The block is lifted")
	await _enter(an, AWAY)
	# Binh draws An a moment behind the server: seen still at the piano, An would count as reached at once.
	check(await _wait(func() -> bool: return _seen_at(AWAY)), "Binh sees An away from the piano")
	_ask(MeetRules.HERE)
	check(await _wait(func() -> bool: return game.invite_card.mode == InviteCard.Mode.INVITE), "An can invite Binh again")
	(game.invite_card.get_node("%Accept") as Button).pressed.emit()
	check(await _wait(func() -> bool: return game.meet.is_guiding()), "and Binh is on the way")
	await _block()
	check(await _wait(func() -> bool: return not game.meet.is_guiding()), "Chặn ends the walk")
	check(game.gameplay.guidance.meet_target() == null and not game.invite_card.visible, "with the arrow and the card")


func _wait(condition: Callable) -> bool:
	return await NetTestSupport.wait_until(self, condition)


## An invites Binh, long enough after the last time for the server's rate limit.
func _ask(spot: String) -> void:
	meets_now[0] += 10.0
	net_a.friends.meet(b_id, spot)


func _bubble(net: NetClient) -> bool:
	return net.room.player_node(a_id).overhead().has_bubble()


## Whether Binh, in the same interior, sees An at `at`.
func _seen_at(at: Vector2) -> bool:
	var proxy := game.level_host.facade().presence.proxy_of(a_id)
	return proxy != null and proxy.global_position.distance_to(at) < 2.0


func _states(meets: Array) -> Array:
	return meets.map(func(entry: Array) -> int: return int(entry[0].state))


func _from(chat: Array, peer_id: int) -> Array:
	return chat.filter(func(entry: Array) -> bool: return entry[0] == peer_id)


## Binh opens An's card, as from An's name in the chat.
func _card() -> void:
	game.mini_card.hide()
	game.player_card.show_member(a_id, "An", Vector2(320, 160))
	check(await _wait(func() -> bool: return game.mini_card.visible), "An's card opens")


## Binh blocks An on the card: ···, Chặn, then once more to confirm.
func _block() -> void:
	await _card()
	(game.mini_card.find_child("More", true, false) as Button).pressed.emit()
	var block := game.mini_card.find_child("Block", true, false) as Button
	check(block.is_visible_in_tree(), "··· shows Chặn")
	block.pressed.emit()
	block.pressed.emit()
	check(await _wait(func() -> bool: return server.moderation.accounts_blocked(a_account, b_account)), "Chặn blocks An")


## What the player's [E] prompt offers, "" for nothing.
func _prompt() -> String:
	var focus := game.level_host.facade().detector.focus
	return focus.prompt if focus != null else ""


## The line on the open card about what the two share.
func _shared() -> String:
	return (game.mini_card.find_child("Common", true, false) as Label).text


## Moves Binh on the campus to where nothing is in reach but the people around, and returns the place.
func _clear_place() -> Vector2:
	var player := game.gameplay.player
	var detector := game.level_host.facade().detector
	# A new member steps off the spawn a moment after joining.
	await create_timer(GameShell.SPREAD_DELAY + 0.1).timeout
	var start := player.global_position
	for offset: Vector2 in [Vector2.ZERO, Vector2(0, 64), Vector2(0, -64), Vector2(96, 0), Vector2(-96, 0), Vector2(128, 64)]:
		player.global_position = start + offset
		await ticks(4)
		if detector.focus == null or detector.focus is GreetOffer:
			return player.global_position
	check(false, "There is a clear place near the spawn")
	return start


## Puts a bare client on the campus at `at`, as Binh sees it.
func _stand(client: Dictionary, at: Vector2) -> void:
	var peer_id := (client.net as NetClient).api.get_unique_id()
	(client.player as Node2D).position = at
	check(await NetTestSupport.walk_on_server(self, server, peer_id, at), "They walk there")
	check(await _wait(func() -> bool:
		var member := game.net.room.player_node(peer_id)
		return member != null and member.global_position.distance_to(at) < 2.0), "and Binh sees it")


## Puts a bare client inside Tòa A at `at`, as the shell does through the door.
func _enter(client: Dictionary, at: Vector2) -> void:
	var net := client.net as NetClient
	var node := server.lobby.room(RoomRules.PUBLIC_CODE).player_node(net.api.get_unique_id())
	if node.level_id != LEVEL:
		(client.player as Node2D).position = (load("res://data/net/shared_levels.tres") as SharedLevels).entry(LEVEL)
		net.set_level(LEVEL)
		await _wait(func() -> bool: return node.level_id == LEVEL)
	(client.player as Node2D).position = at
	check(await NetTestSupport.walk_on_server(self, server, net.api.get_unique_id(), at, LEVEL), "An walks inside Tòa A")  # SEC-M2


## An plays a whole song at the piano.
func _finish_song() -> void:
	var results := record(net_a.round_result)
	var total := PianoChart.load_song(StringName(SONG)).note_count(&"easy")
	piano_now[0] += 60.0
	net_a.open_round(GAME, PIANO_PLACE, SONG + ":easy")
	await ticks(10)
	now[0] += 40
	var notes := PianoChart.load_song(StringName(SONG)).notes(&"easy")
	# In batches of at most NetRoom.PIANO_BATCH_NOTES, a relay second apart (ServerPiano.notes, SEC-H2).
	for index in notes.size():
		net_a.send_piano_note(notes[index].x, notes[index].z)
		if (index + 1) % NetRoom.PIANO_BATCH_NOTES == 0 or index == notes.size() - 1:
			piano_now[0] += 1.0
			await ticks(8)
	net_a.finish_round(GAME, {"total": total, "perfect": total, "good": 0, "miss": 0, "stray": 0, "max_combo": total,
			"score": PianoRules.best_score(total, 0, PARAMS), "accuracy": PianoRules.accuracy(total, 0, total),
			"song": SONG, "difficulty": "easy"})
	check(await _wait(func() -> bool: return results.size() == 1 and bool(results[0][0].get("saved", false))), "An plays a song to the end")
