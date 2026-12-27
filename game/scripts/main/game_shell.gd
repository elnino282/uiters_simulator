class_name GameShell
extends Node
## Root of scenes/main/game.tscn, the persistent shell (PD-018): it outlives levels and holds GameplayRoot (with the
## GameState), the network client and the gameplay HUD. On start it loads the first level under LevelHost; every
## loaded level is handed to the systems through its LevelFacade.
## Online (G2b, G3): connecting holds the controls (MENU), followed by the login screen (G3) and then the
## room screen until a room is joined; the
## joined room shows in the top-left panel and the quest card moves below it.
## Chat (G2c, Figma 57:76): in a room the chat box shows at the bottom, with "Bạn" above the player's
## head; typing holds MENU. The bottom HUD (with the key hints) hides while another overlay holds the controls.
## Doors (G5): a level's exits ask LevelHost to enter another level; inside a level without a NetLobby (an interior)
## the player is away for the room. Progress (G5, PD-048): quest events go to the server, which answers with the
## account's progress and look. The student card adds the lanyard immediately. Clothing waits for the player's choice.
## Wardrobe (G5b): I opens Tủ đồ while exploring (holding MENU); Lưu saves the look through the G4 profile
## protocol online (with the account's name and major), or applies it at once offline.
## Minigames (G6): a level's minigame entries open their game's flow in MinigameHost through MinigamesWiring (the
## courts, the piano in Tòa A, the seats of the classroom in Tòa C, the pool tables of Tòa A floor 2).
## Đi nhanh (QuickTravel): the map's column and the first play offer move the player to a place at once (travel()).
## Daily challenges (PD-070): in a room the server sends the day's three challenges; DailyWiring shows them on the
## quest card once the quests are done, and the title they earn sits over the player's own name tag.
## Sessions (PD-088): a saved session token logs in without the login screen (SessionWiring); the login and room
## screens, Đăng xuất and Đổi phòng are OnlineScreensWiring; wardrobe, look and milestone rewards are WardrobeWiring;
## shell HUD layout, touch UI sync and display-cutout safe-area are ShellHudWiring.

signal back_to_title_requested

## Where the card of a friend picked in the Bạn bè tab opens: beside the middle of the screen.
const CARD_AT := Vector2(320, 180)
## How long after joining a new member waits for the others' positions before it steps off the spawn (SpawnSpread).
const SPREAD_DELAY := 0.5

@export var level_host: LevelHost
@export var gameplay: GameplayRoot
@export var net: NetClient
@export var start_level: PackedScene
@export var login_screen: LoginScreen
@export var character_screen: CharacterScreen
@export var wardrobe_screen: WardrobeScreen
## Where minigame screens show (above the room HUD, below the pause menu).
@export var minigame_host: Control
## Fills the view around the stage while a game that covers the screen is open.
@export var minigame_backdrop: Control
@export var game_menu: GameMenu
@export var clock_panel: ClockPanel
@export var connection_screen: ConnectionScreen
## What a locked account sees, over everything else (OPS-02).
@export var locked_screen: LockedScreen
@export var ui_audio: UiAudio
@export var room_screen: RoomScreen
@export var room_panel: RoomPanel
@export var quest_hud: Control
@export var toast: Toast
@export var chat_panel: ChatPanel
@export var invite_card: InviteCard
@export var invite_badge: InviteBadge
## A returning player's day, once a day (PX-46).
@export var return_card: ReturnCard
## What the campus notice boards say (PX-31).
@export var news_view: NewsView
## Vỗ tay after someone nearby finished a song (PD-094).
@export var clap_card: ClapCard
@export var key_hints: Control
@export var touch_hud: CampusTouchHud
## The ping and frame rate line (Cài đặt, off by default).
@export var net_stats: NetStats
## Where the display name is remembered (tests use their own file).
@export var settings_path: String = LocalSettings.DEFAULT_PATH
## Off in headless tests so Back navigation checks do not swap out the test SceneTree.
@export var handle_navigation: bool = true
## Whether the session token is kept on this device (PD-088): on the Web build and on Android with the sign-in plugin
## (PD-100), unless a test says so.
@export var persist_session: bool = OS.has_feature("web") or AndroidSignIn.is_installed()
## The mini card over another player and the picker that finds one under the pointer (G12c).
@export var mini_card: MiniCard
@export var player_picker: PlayerPicker
## The box for milestone items and a new school year, and the graduation banner with its confetti (G12b).
@export var reward_dialog: RewardDialog
@export var celebration: Celebration
@export var scene_transition: SceneTransition
## Lays out the chat bubbles of the characters in view (ChatWiring gives it the speakers).
@export var bubble_arranger: BubbleArranger
## The campus's music and ambience by zone (unset in tests that build the shell without it).
@export var campus_audio: CampusAudio
## The first pass through gate A (PX-44).
@export var gate_opening: GateOpening

var _in_room: bool = false
## True while the room panel has something to say: the joined room, or "Ngoại tuyến".
var _room_shown: bool = false
## True while the chat field holds MENU (the room screen holds it too, so a close must not release theirs).
var _chat_holds_menu: bool = false
## The minigames' flows; a level's MinigameEntry opens one by its game ID.
var minigames: MinigamesWiring
var piano_audience: PianoAudience
## The Esc menu (G10): its tabs across the wardrobe, the map and the menu's pages, and what the pages show.
var menu: MenuWiring
## The screen for an unreachable server or a lost connection, and the choice to go on without one.
var connection: ConnectionWiring
var menu_pages: MenuPages
## The day's challenges on the quest card and the title they earn (PD-070).
var daily: DailyWiring
## The player's điểm rèn luyện from the server, and the "+N ĐRL" notices (G12a).
var drl: DrlWiring
## The remembered login (PD-088).
var session: SessionWiring
## Cài đặt › Liên kết: the Discord link and the community invite (PD-105).
var discord: DiscordWiring
## The login and room screens, Đăng xuất and Đổi phòng (PD-088); it holds the account's display name.
var online: OnlineScreensWiring
## Wardrobe, character creation look and milestone reward dialogs (G5b, G12b, G12d).
var wardrobe: WardrobeWiring
## The student card and the confetti at the end of the first quest (PX-01).
var welcome: WelcomeWiring
## The guard's greeting and the card of a returning player (PX-46).
var returning: ReturnWiring
## Top/bottom HUD visibility, touch UI sync and safe-area positioning (PD-018, PD-068).
var hud: ShellHudWiring
var player_card: PlayerCardWiring
## Chào with one press to whoever stands near (PX-27).
var greet: GreetWiring
## Tips shown once each, when they are of use (PX-10).
var tips: TipWiring
## The campus notice boards (PX-31).
var news: NewsWiring
## The chat box and the bubbles over the speakers (G2c).
var chat: ChatWiring
## Meeting invitations: Rủ gặp on the mini card, the invitations waiting and the pointer to the place (PD-085, PD-098).
var meet: MeetWiring
## The level the shell is bound to (its seasonal decor follows the daily state, G12e).
var _facade: LevelFacade
## Where the player starts on the online level, and whether the next member count (sent with the join) should step
## the player aside from it (SpawnSpread).
var _spawn: Vector2 = Vector2.INF
var _spread_pending := false
## The room the player last joined.
var _last_room: String = ""
var _match_link := ""
var _measure: MeasureWiring
var _waiting_for_card := false


func _ready() -> void:
	WindowFit.apply(get_window())
	MobilePlatform.configure_back_handling(get_tree())
	if OS.has_feature("web"):
		_match_link = MatchLobby.code_from_fragment(WebShare.fragment())
	level_host.level_loaded.connect(_on_level_loaded)
	# PERF-06: the login screen hides the whole view, so the level under it is neither drawn nor run (a new level too).
	login_screen.visibility_changed.connect(_cover_under_login)
	level_host.level_loaded.connect(func(_facade: LevelFacade) -> void: _cover_under_login())
	net.connected.connect(_on_connected)
	net.logged_in.connect(_on_logged_in)
	session = SessionWiring.new(net, LocalSettings.new(settings_path), persist_session, AndroidSignIn.find())
	online = OnlineScreensWiring.new(net, session, login_screen, room_screen, gameplay.modes, settings_path)
	online.login_requested.connect(_on_login_again)
	online.title_requested.connect(_return_to_title)
	login_screen.back_requested.connect(handle_back_request)
	online.room_link = WebShare.code_from(WebShare.fragment(), WebShare.ROOM)
	online.to_match = not _match_link.is_empty()
	online.in_room = func() -> bool: return _in_room
	online.refresh_hud = _refresh_bottom_hud
	login_screen.offline_requested.connect(_on_login_offline_requested)
	net.disconnected.connect(_on_left_room)
	net.room_joined.connect(_on_room_joined)
	net.member_count_changed.connect(room_panel.set_count)
	net.member_count_changed.connect(_on_member_count)
	room_panel.code_copied.connect(func(_code: String) -> void:
		toast.show_message(RoomPanel.COPIED_TEXT if room_panel.link().is_empty() else RoomPanel.LINK_COPIED_TEXT))
	chat = ChatWiring.new(net, chat_panel, bubble_arranger, func() -> Player: return gameplay.player,
			func() -> LevelPresence: return _facade.presence if _facade != null and is_instance_valid(_facade) else null,
			touch_hud)
	chat.level_name = func(level: StringName) -> String:
		var definition := level_host.find_level(&"level_campus" if level == &"" else level)
		return definition.display_name if definition != null else ""
	chat.apply_settings(LocalSettings.new(settings_path))
	chat_panel.opened.connect(_on_chat_opened)
	chat_panel.closed.connect(_on_chat_closed)
	gameplay.modes.mode_changed.connect(func(_mode: ModeController.Mode) -> void:
		_fit_view()
		_refresh_bottom_hud())
	if quest_hud is QuestHud:
		(quest_hud as QuestHud).view_changed.connect(_refresh_bottom_hud)
	gameplay.quest_event.connect(net.report_quest_event)
	minigames = MinigamesWiring.new(gameplay.modes, minigame_host, net, settings_path, gameplay.inventory.has_item,
			func() -> Player: return gameplay.player, _player_name)
	minigames.level_host = level_host
	minigames.backdrop = minigame_backdrop
	minigames.notice.connect(toast.show_message)
	minigames.lobbies.seated.connect(_forget_match_link)
	minigames.basketball.versus.online_changed.connect(_refresh_bottom_hud)
	# The first play offer's choice takes the player to the table and opens its game; the map's rows only move.
	gameplay.travel_requested.connect(travel.bind(true))
	game_menu.map_side().travel_requested.connect(travel.bind(false))
	(game_menu.page(GameMenu.Tab.NOTEBOOK) as NotebookPage).travel_requested.connect(travel.bind(true, false))
	piano_audience = PianoAudience.new(net, clap_card, func(pianist: int) -> bool:
		return _in_room and gameplay.modes.is_exploring() and chat.shows_expressions(pianist), chat.show_clap)
	menu = MenuWiring.new(gameplay.modes, game_menu, wardrobe_screen, toast)
	menu_pages = MenuPages.new(gameplay, game_menu, clock_panel, minigames.basketball, minigames.piano, settings_path)
	menu_pages.stars = minigames.stars
	menu.fill_page = menu_pages.fill
	online.menu = menu
	menu_pages.logout_requested.connect(online.logout)
	menu_pages.logout_everywhere_requested.connect(online.logout_everywhere)
	menu_pages.account_deletion_requested.connect(online.delete_account)
	menu_pages.switch_room_requested.connect(online.switch_room)
	# The menu's sibling is the host the stage stands in, not the stage.
	minigames.settings_requested.connect(menu_pages.open_settings_over.bind(minigame_host.get_parent() as Control))
	if key_hints is KeyHints:
		(key_hints as KeyHints).map_pressed.connect(func() -> void: menu.open(GameMenu.Tab.MAP))
		(key_hints as KeyHints).menu_pressed.connect(func() -> void: menu.open(GameMenu.Tab.CARD))
	(game_menu.page(GameMenu.Tab.SETTINGS) as SettingsPage).touch_mode_changed.connect(_refresh_bottom_hud)
	(game_menu.page(GameMenu.Tab.SETTINGS) as SettingsPage).chat_settings_changed.connect(func() -> void:
		chat.apply_settings(LocalSettings.new(settings_path))
		_fit_text())
	_fit_text()
	discord = DiscordWiring.new(net, game_menu.page(GameMenu.Tab.SETTINGS) as SettingsPage, toast, game_menu,
			wardrobe_screen)
	menu_pages.friends = FriendsWiring.new(net, game_menu.page(GameMenu.Tab.FRIENDS) as FriendsPage, menu_pages, toast, minigames.basketball.versus)
	menu_pages.friends.whisper_requested.connect(_on_whisper_requested)
	menu_pages.friends.meet_requested.connect(_on_meet_requested)
	menu_pages.friends.wardrobe = wardrobe_screen
	menu_pages.friends.page.match_code_requested.connect(func() -> void:
		menu.close()
		_join_private_match.call_deferred(""))
	gameplay.quest_event.connect(func(_kind: StringName, _id: StringName) -> void: menu_pages.refresh_explored())
	connection = ConnectionWiring.new(net, connection_screen, gameplay.modes)
	if MobilePlatform.is_android():
		connection.update_url = ConnectionWiring.ANDROID_UPDATE_URL
	online.bind_connection(connection)
	online.bind_character(character_screen)
	online.bind_locked(locked_screen)
	locked_screen.visibility_changed.connect(_on_locked_screen_shown)
	locked_screen.title_requested.connect(_return_to_title)
	locked_screen.login_requested.connect(_on_login_again)
	if quest_hud is QuestHud:
		daily = DailyWiring.new(net, quest_hud as QuestHud, toast)
		daily.changed.connect(_refresh_bottom_hud)
		daily.changed.connect(_show_decor)
	if mini_card != null and player_picker != null:
		greet = GreetWiring.new(net, chat, toast, func() -> Array: return player_picker.candidates.call(),
				func() -> Player: return gameplay.player)
		player_card = PlayerCardWiring.new(net, player_picker, mini_card, toast, chat, greet)
		player_card.friend_account = menu_pages.friends.account_of_peer
		player_card.ask_friend = menu_pages.friends.request
		player_card.whisper_requested.connect(_on_whisper_requested)
		chat_panel.name_pressed.connect(player_card.show_member)
		meet = MeetWiring.new(net, mini_card, invite_card, toast,
				func() -> LevelFacade: return _facade if _facade != null and is_instance_valid(_facade) else null,
				func() -> GuidanceWiring: return gameplay.guidance,
				func() -> bool: return _in_room and gameplay.modes.is_exploring(),
				func() -> Player: return gameplay.player)
		meet.level_name = chat.level_name
		meet.close_menu = menu.close
		meet.bind_page(game_menu.page(GameMenu.Tab.FRIENDS) as FriendsPage)
		meet.versus_requested.connect(func(court: StringName, match_mode: StringName) -> void:
			if gameplay.allow_student_activity():
				minigames.basketball.versus.accept_invite(court, match_mode))
		minigames.basketball.versus.invited.connect(meet.receive_match)
		minigames.lobbies.invitation.connect(meet.inbox.receive_private_match)
		minigames.lobbies.revoked.connect(meet.inbox.revoke_private_match)
		meet.private_match_requested.connect(_join_private_match)
		meet.private_match_declined.connect(minigames.lobbies.decline)
		if bubble_arranger != null:
			bubble_arranger.pointer_at = player_picker.pointer_world
		player_picker.candidates = func() -> Array:
			if not _in_room or not gameplay.modes.is_exploring():
				return []
			return PlayerCardWiring.members_here(net, _facade.presence if _facade != null and is_instance_valid(_facade) else null)
		tips = TipWiring.new(settings_path, toast, {
			"members": func() -> Array: return player_picker.candidates.call(),
			"player": func() -> Player: return gameplay.player,
			"free": func() -> bool: return gameplay.modes.is_exploring() and gameplay.state.has_student_card and not gameplay.is_transition_locked(),
			"can_travel": func() -> bool: return _facade != null and is_instance_valid(_facade) and _facade.net_lobby != null \
					and QuickTravel.unlocked(gameplay.quest_tracker, _in_room),
			"name_of": func(peer: int) -> String: return net.room.player_node(peer).display_name,
		})
		net.member_count_changed.connect(tips.count_changed)
		chat_panel.message_submitted.connect(func(_text: String) -> void: tips.learned(TipWiring.CHAT))
		mini_card.visibility_changed.connect(func() -> void: tips.learned(TipWiring.CARD))
	if news_view != null:
		news = NewsWiring.new(net, news_view, gameplay)
		news.daily = daily
	drl = DrlWiring.new(net, toast)
	drl.holds_quiet = func() -> bool: return not gameplay.state.has_student_card
	drl.told_elsewhere = minigames.tells_gains
	gameplay.inventory.item_added.connect(func(id: StringName) -> void:
		if id == GameState.STUDENT_CARD:
			drl.release_quiet())
	menu_pages.drl = drl
	menu_pages.daily = daily
	drl.changed.connect(_refresh_bottom_hud)
	gameplay.dialogue.memory.settings = LocalSettings.new(settings_path)
	gameplay.dialogue.memory.clock = func() -> int: return int(clock_panel.clock.call())
	NpcTalkWiring.bind(gameplay.dialogue.memory, net, drl, daily, minigames)
	wardrobe = WardrobeWiring.new(net, gameplay, wardrobe_screen, character_screen, game_menu, toast,
			reward_dialog, celebration, online, settings_path)
	wardrobe.refresh_hud = _refresh_bottom_hud
	wardrobe.open_wardrobe_tab = func() -> void: menu.open(GameMenu.Tab.WARDROBE)
	wardrobe.bind_progression(drl, daily)
	menu.open_wardrobe = wardrobe.open
	welcome = WelcomeWiring.new(gameplay, celebration, wardrobe.card_data, settings_path)
	if daily != null and return_card != null:
		returning = ReturnWiring.new(net, gameplay, daily, return_card, settings_path)
		returning.player_name = func() -> String: return online.display_name
		returning.travel = travel.bind(true, false)
		minigames.lobbies.host_gone.connect(returning.show_gone)
		invite_card.visibility_changed.connect(func() -> void:
			if invite_card.visible:
				return_card.dismiss())
	minigames.items_received.connect(wardrobe.notify_items)
	minigames.played_offline.connect(gameplay.count_game)
	net.announcement.connect(func(text: String, here: bool) -> void:
		chat_panel.add_system(text)
		toast.show_message(text)
		wardrobe.celebrate_announcement(text, here))
	hud = ShellHudWiring.new(gameplay, online, wardrobe, menu, menu_pages, connection_screen, {
		"room_panel": room_panel, "clock_panel": clock_panel, "quest_hud": quest_hud, "toast": toast,
		"chat_panel": chat_panel, "invite_card": invite_card, "invite_badge": invite_badge, "clap_card": clap_card,
		"mini_card": mini_card, "return_card": return_card, "key_hints": key_hints, "touch_hud": touch_hud, "player_picker": player_picker,
		"net_stats": net_stats,
	}, settings_path)
	hud.bind_systems(drl, daily, minigames.basketball, minigames.piano, [
		minigames.basketball, minigames.basketball.versus, minigames.piano, minigames.football,
		minigames.badminton, minigames.classroom, minigames.pool, minigames.pingpong,
	], meet)
	for screen: Control in [game_menu, wardrobe_screen]:
		screen.visibility_changed.connect(hud.refresh_invite_badge)
	if meet != null:
		meet.waiting_changed.connect(hud.on_invites_waiting)
	hud.apply_viewport_safe_area()
	net_stats.ping = func() -> int: return net.ping_ms
	net_stats.enabled = SettingsPage.shows_net_stats(LocalSettings.new(settings_path))
	(game_menu.page(GameMenu.Tab.SETTINGS) as SettingsPage).net_stats_changed.connect(func() -> void:
		net_stats.enabled = SettingsPage.shows_net_stats(LocalSettings.new(settings_path)))
	ui_audio.bind(toast, gameplay.inventory, gameplay.quest_tracker)
	if campus_audio != null:
		campus_audio.bind(level_host, gameplay.modes, net, ui_audio, minigames.piano.is_open, _match_audio)
		if not CampusAudio.is_complete():
			_fetch_campus_audio()
	if gate_opening != null:
		gate_opening.bind(gameplay, level_host, campus_audio, settings_path)
	connection.offline_started.connect(_on_offline_started)
	_measure = MeasureWiring.new(net, "match" if not _match_link.is_empty() else ("room" if not online.room_link.is_empty() else ""))
	if not net.server_url.is_empty():
		connection.show_startup()
	level_host.load_level(start_level)


func _cover_under_login() -> void:
	level_host.cover(login_screen.visible or locked_screen.visible, LevelHost.COVER_LOGIN)


## What would go on by itself under the lock's screen goes: a minigame with its sound, and a conversation or a reward,
## whose buttons would take the keyboard. The way out of that screen leaves this scene.
func _on_locked_screen_shown() -> void:
	_cover_under_login()
	if not locked_screen.visible:
		return
	for covered: Control in [minigame_host, gameplay.dialogue_box, reward_dialog]:
		covered.hide()
		covered.process_mode = Node.PROCESS_MODE_DISABLED


## After logout or an expired lock, start a fresh shell without the previous account's state.
func _on_login_again() -> void:
	if handle_navigation:
		TitleScreen.enter_game(get_tree())


## Restore the fixed stage before a minigame lays out its court, even on the mode-change frame.
func _fit_view() -> void:
	var campus := is_instance_valid(_facade) and _facade.level_id == &"level_campus"
	WindowFit.apply(get_window(), campus and gameplay.modes.is_exploring())


func _process(delta: float) -> void:
	_fit_view()
	if tips != null:
		tips.advance(delta)
	# A link waits through login, character creation and onboarding. It then
	# takes the seat at once, but never interrupts a match being recovered after a drop.
	if not _match_link.is_empty() and _in_room and gameplay.modes.is_exploring():
		if _waiting_for_card and not gameplay.state.has_student_card:
			return
		if not gameplay.allow_student_activity():
			_waiting_for_card = true
			return
		minigames.lobbies.join_from_menu("", _match_link)
		_forget_match_link(_match_link)


func _forget_match_link(code: String) -> void:
	if code == _match_link and not code.is_empty():
		_match_link = ""
		WebShare.clear_fragment()


func _on_level_loaded(facade: LevelFacade) -> void:
	_facade = facade
	_fit_view()
	if _spawn == Vector2.INF and facade.net_lobby != null and facade.player != null:
		_spawn = facade.player.global_position
	# The first swipe of the student card at the gate each day is the day's check-in (G12c); the server decides.
	if facade.gate != null and not facade.gate.card_presented.is_connected(net.report_checkin):
		facade.gate.card_presented.connect(net.report_checkin)
	if returning != null:
		returning.bind_level(facade)
	_show_decor()
	gameplay.bind_level(facade, level_host.away_map())
	net.bind_level(facade)
	if news != null:
		news.bind_level(facade)
	if greet != null:
		greet.bind_level(facade)
	if meet != null:
		meet.level_loaded(facade)
	var seats := facade.bench_seats
	if seats != null and not seats.release_requested.is_connected(net.release_seat):
		seats.request_seat = net.request_seat
		seats.release_requested.connect(net.release_seat)
		seats.refused.connect(toast.show_message)
		net.bench_answered.connect(seats.confirm)
		net.bench_reset.connect(seats.stand)
	net.set_level(&"" if facade.net_lobby != null else facade.level_id)
	menu.bind_level(facade, level_host.away_map())
	menu_pages.level_id = facade.level_id
	minigames.bind_level(facade)
	# Indoors the clock names the building and floor (improvement review item 9).
	var place := level_host.find_level(facade.level_id)
	clock_panel.show_place(place.display_name if place != null and facade.net_lobby == null else "")
	# M opens the level's map, or indoors the campus map the cached campus lends.
	(key_hints as KeyHints).set_map_available(gameplay.overlay_map != null)
	for door in facade.exits:
		if not door.exit_requested.is_connected(_on_exit_requested):
			door.exit_requested.connect(_on_exit_requested)
	for entry in facade.minigame_entries:
		if not entry.minigame_requested.is_connected(_on_minigame_requested):
			entry.minigame_requested.connect(_on_minigame_requested)
	hud.bind_level(facade)
	wardrobe.apply_look()
	_refresh_bottom_hud()


func _input(event: InputEvent) -> void:
	if login_screen.visible and event.is_action_pressed(&"pause") and not online.is_settings_open():
		get_viewport().set_input_as_handled()
		handle_back_request()
		return
	if hud != null:
		hud.note_touch_event(event, _in_room, _room_shown, _chat_holds_menu)


func _on_minigame_requested(game_id: StringName, court_id: StringName) -> void:
	if gameplay.player == null or not gameplay.allow_student_activity():
		return
	minigames.open(game_id, court_id)


## Đi nhanh to QuickTravel target `target`: the menu closes and, a frame later (the dialogue or the row that asked
## may belong to the level being left), the player stands on the target's spawn, through LevelHost.enter as at a door,
## so the server places it near that level's arrival points and nobody sees it slide. In the level the player is in it
## is only moved, and online the server is asked to move its copy (a court on the campus, QuickTravel.can_go). `open_game` opens the target's game there: its easiest
## match at once (`first`, play_first) or its menu. A closed gate is passed with the card on the way: the day's check-in
## counts (PX-46). False when the move cannot be made now (or online before Đi nhanh is unlocked, QuickTravel.unlocked).
func travel(target: StringName, open_game: bool = false, first: bool = true) -> bool:
	var here := _facade.level_id if _facade != null and is_instance_valid(_facade) else &""
	if gameplay.player == null or gameplay.is_transition_locked() or (scene_transition != null and scene_transition.is_playing()) \
			or not QuickTravel.can_go(target, here, _in_room) or not QuickTravel.unlocked(gameplay.quest_tracker, _in_room) \
			or not gameplay.allow_student_activity(QuickTravel.level_of(target)):
		return false
	menu.close()
	if tips != null:
		tips.learned(TipWiring.TRAVEL)
	if gameplay.gate != null:
		gameplay.gate.swipe()
	_travel_now.call_deferred(target, open_game, first)
	return true


func _travel_now(target: StringName, open_game: bool, first: bool) -> void:
	var level := QuickTravel.level_of(target)
	var spawn := QuickTravel.spawn_of(target)
	if _facade != null and is_instance_valid(_facade) and _facade.level_id == level:
		_facade.place_player(spawn)
		if _in_room:
			net.travel(target)
		if _facade.camera is Camera2D:
			(_facade.camera as Camera2D).reset_smoothing()
	elif level_host.enter(level, spawn) == null:
		return
	var court := QuickTravel.court_of(target)
	if not open_game or court.is_empty():
		return
	for entry in _facade.minigame_entries:
		if entry.court_id == court:
			if first:
				minigames.play_first(entry.game_id, entry.court_id)
			else:
				minigames.open(entry.game_id, entry.court_id)
			return


func _return_to_title() -> void:
	if login_screen.visible:
		login_screen.close()
	net.disconnect_from_server()
	back_to_title_requested.emit()
	if handle_navigation:
		get_tree().change_scene_to_file(PauseMenu.TITLE_SCENE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready() and MobilePlatform.claim_go_back_request():
		handle_back_request()


## Handles Android system Back: closes open TouchComposeBar, Cài đặt over the online screens, Đổi phòng, leaves
## onboarding screens, preserves active NPC dialogue, or emits `pause` for menus, overlays, and minigames.
func handle_back_request() -> bool:
	if scene_transition != null and scene_transition.is_playing():
		return true
	if locked_screen.visible:
		_return_to_title()
		return true
	var friends := game_menu.page(GameMenu.Tab.FRIENDS)
	var compose_hosts: Array[Node] = [login_screen, character_screen, room_screen, friends]
	if minigame_host != null:
		compose_hosts.append_array(minigame_host.get_children())
	if MobilePlatform.dismiss_open_compose_bar(compose_hosts):
		return true
	if online != null and online.is_settings_open():
		menu.close()
		return true
	if online != null and online.is_switching_room():
		online.close_room_switch()
		return true
	if connection_screen.visible or login_screen.visible or character_screen.visible or room_screen.visible:
		_return_to_title()
		return true
	if mini_card != null and mini_card.visible:
		mini_card.hide()
		return true
	if gameplay.dialogue_box != null and gameplay.dialogue_box.visible:
		return false
	MobilePlatform.trigger_back()
	return true


func _on_login_offline_requested() -> void:
	_stop_waiting_for_menu()
	login_screen.close()
	net.go_offline()
	gameplay.modes.release(ModeController.Mode.MENU)
	_on_offline_started()


## Swapping levels inside the door's own signal would free the interior under it: wait for the end of the frame,
## or run the stepped curtain transition for doors that ask for one (PD-091). The door's sound plays at once; a stair
## or a lift has none (AUD-02).
func _on_exit_requested(level_id: StringName, spawn_id: StringName) -> void:
	if scene_transition != null and scene_transition.is_playing():
		return
	if not gameplay.allow_student_activity(level_id):
		return
	var door := _exit_door(level_id, spawn_id)
	if door != null and not door.sound.is_empty():
		ui_audio.play(door.sound)
	if door != null and door.transition and scene_transition != null:
		gameplay.set_transition_locked(true)
		_refresh_bottom_hud()
		var started := scene_transition.play(
			func() -> void: level_host.enter(level_id, spawn_id),
			func() -> void:
				gameplay.set_transition_locked(false)
				_refresh_bottom_hud()
		)
		if started:
			return
		gameplay.set_transition_locked(false)
		_refresh_bottom_hud()
	level_host.enter.call_deferred(level_id, spawn_id)


## The current level's exit that leads to `spawn_id` in `level_id` (null when there is none).
func _exit_door(level_id: StringName, spawn_id: StringName) -> LevelExit:
	if _facade == null or not is_instance_valid(_facade):
		return null
	for door in _facade.exits:
		if door.target_level == level_id and door.target_spawn == spawn_id:
			return door
	return null


## The login screen holds the controls from here on. Another overlay may hold them now (a dialogue, ONB-05): MENU is
## taken as soon as it gives them back, so the player never walks under the login or room screen.
func _on_connected() -> void:
	if not gameplay.modes.request(ModeController.Mode.MENU) \
			and not gameplay.modes.mode_changed.is_connected(_take_menu_when_free):
		gameplay.modes.mode_changed.connect(_take_menu_when_free)


## Connected after the systems' own listeners, so they have seen EXPLORE before MENU is taken.
func _take_menu_when_free(mode: ModeController.Mode) -> void:
	if mode == ModeController.Mode.EXPLORE and gameplay.modes.request(ModeController.Mode.MENU):
		_stop_waiting_for_menu()


## A room joined, the connection gone or the game offline: nothing waits for the controls any more.
func _stop_waiting_for_menu() -> void:
	if gameplay.modes.mode_changed.is_connected(_take_menu_when_free):
		gameplay.modes.mode_changed.disconnect(_take_menu_when_free)


## An account without a look goes to the character creator first (G4); otherwise into its last room or the room screen
## (OnlineScreensWiring.enter, ONB-02). A new account without a name falls back to the name saved on this machine.
func _on_logged_in(display_name: String, major: String, _is_new: bool, avatar_json: String) -> void:
	login_screen.close()
	var player_display_name := display_name if not display_name.is_empty() else LocalSettings.new(settings_path).display_name()
	online.display_name = player_display_name
	if wardrobe.bind_character_login(player_display_name, major, avatar_json):
		if connection != null:
			connection.give_up()
		return
	if connection != null and connection.is_resuming() and connection.resume_room():
		return
	online.enter(player_display_name)


## The player's display name for the minigames' player rows ("Bạn" before there is one).
func _player_name() -> String:
	var local_name := online.display_name if not online.display_name.is_empty() else LocalSettings.new(settings_path).display_name()
	return local_name if not local_name.is_empty() else "Bạn"


func _on_room_joined(code: String) -> void:
	_stop_waiting_for_menu()
	room_screen.close()
	gameplay.modes.release(ModeController.Mode.MENU)
	room_panel.share_base = WebShare.page(net.server_url)
	room_panel.show_room(code)
	_room_shown = true
	_in_room = true
	menu_pages.in_room = true
	_spread_pending = true
	# A lost connection picked up again rejoins the same room: its lines stay (P1-9); another room starts empty.
	if code != _last_room:
		chat_panel.clear_log()
	_last_room = code
	_refresh_bottom_hud()


## The count sent with the join says how many stand in the room: a new member steps off the spawn to its own slot,
## once the members already there have arrived (SPREAD_DELAY), skipping the slots they stand on.
func _on_member_count(count: int) -> void:
	if not _spread_pending:
		return
	_spread_pending = false
	get_tree().create_timer(SPREAD_DELAY).timeout.connect(func() -> void:
		# A match restored immediately after login has already stopped the level's physics bodies.
		if level_host.is_covered():
			return
		var taken: Array[Vector2] = []
		if net.room != null:
			for node in net.room.players.get_children():
				var member := node as RemotePlayer
				if member != null and not net.is_me(member.peer_id):
					taken.append(member.net_position)
		SpawnSpread.step_aside(gameplay.player, _spawn, count - 1, taken))


func _on_left_room() -> void:
	_stop_waiting_for_menu()
	login_screen.close()
	wardrobe.close_screens()
	room_screen.close()
	room_panel.clear()
	_room_shown = false
	_in_room = false
	if tips != null:
		tips.left_room()
	menu_pages.in_room = false
	if daily != null:
		daily.clear()
	drl.clear()
	chat_panel.close()
	gameplay.modes.release(ModeController.Mode.MENU)
	_refresh_bottom_hud()


## Xem thử trường (ConnectionScreen): the room panel says the game is offline and that nothing is saved.
func _on_offline_started() -> void:
	_stop_waiting_for_menu()
	minigames.basketball.versus.went_offline()
	minigames.football.went_offline()
	minigames.badminton.went_offline()
	minigames.pool.went_offline()
	minigames.pingpong.went_offline()
	room_panel.show_offline()
	_room_shown = true
	_refresh_bottom_hud()


## Nhắn riêng in the Bạn bè tab or on a friend's card: the chat opens to that friend.
func _on_whisper_requested(account_id: int, display_name: String) -> void:
	menu.close()
	chat_panel.start_whisper.call_deferred(account_id, display_name)


func _on_chat_opened() -> void:
	_chat_holds_menu = gameplay.modes.request(ModeController.Mode.MENU)
	# In an online match the room chat stays usable (PD-054): the match keeps its mode, the field takes the keys.
	if not _chat_holds_menu and not minigames.basketball.versus.is_online_match():
		chat_panel.close()
	_refresh_bottom_hud()


func _on_chat_closed() -> void:
	if _chat_holds_menu:
		_chat_holds_menu = false
		gameplay.modes.release(ModeController.Mode.MENU)
	_refresh_bottom_hud()


## Rủ gặp in the Bạn bè tab: that friend's card, at the places to meet.
func _on_meet_requested(peer_id: int, display_name: String) -> void:
	menu.close()
	if player_card != null:
		player_card.show_member.call_deferred(peer_id, display_name, CARD_AT + menu.menu.global_position, true)


func _refresh_bottom_hud() -> void:
	if hud != null:
		hud.refresh(_in_room, _room_shown, _chat_holds_menu)


func apply_safe_area(insets: Dictionary) -> void:
	if hud != null:
		hud.apply_safe_area(insets)


## The level's seasonal decor shows while the server runs its event (G12e).
func _show_decor() -> void:
	if _facade == null or not is_instance_valid(_facade):
		return
	for decor in _facade.decorations:
		decor.show_event(daily.event if daily != null else &"")


## The hosted Web page starts without the campus's music, ambience and footsteps (PD-121).
func _fetch_campus_audio() -> void:
	var pack := WebPack.new(WebPack.url_of("campus_audio"), "/tmp/campus_audio.pck")
	pack.added.connect(func() -> void: campus_audio.use_config(load(CampusAudio.CONFIG) as CampusAudioConfig))
	add_child(pack)


func _match_audio() -> CampusAudio.Situation:
	var screen := minigames.basketball.screen
	if screen is ShootoutScreen and screen.rules != null and screen.rules.running and not screen.paused:
		return CampusAudio.Situation.SHOOTOUT
	if screen is VersusScreen or minigames.football.screen is FootballVersusScreen or minigames.badminton.screen is BadmintonVersusScreen:
		return CampusAudio.Situation.SCORED_MATCH
	# A hot seat turn has its own music (PD-112); in the lobby the campus music plays on, lowered.
	if minigames.classroom.screen != null and minigames.classroom.screen.music.in_turn():
		return CampusAudio.Situation.SCORED_MATCH
	return CampusAudio.Situation.MINIGAME


## Cài đặt › Cỡ chữ for the texts that are on the screen all the time; the result cards ask by themselves (UiTextSize).
func _fit_text() -> void:
	if quest_hud is QuestHud:
		(quest_hud as QuestHud).fit_text()
	if gameplay.dialogue_box != null:
		gameplay.dialogue_box.fit_text()


func _join_private_match(code: String) -> void:
	if gameplay.allow_student_activity():
		minigames.lobbies.join_from_menu(code)
