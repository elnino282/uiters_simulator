class_name GameShell
extends Node
## Root of scenes/main/game.tscn, the persistent shell (PD-018): it outlives levels and holds GameplayRoot (with the
## GameState), the network client and the gameplay HUD. On start it loads the first level under LevelHost; every
## loaded level is handed to the systems through its LevelFacade.
## Online (G2b, G3): once the client connects it holds the controls (MENU): the login screen first (G3), then the
## room screen until a room is joined; the
## joined room shows in the top-left panel and the quest card moves below it.
## Chat (G2c, Figma 57:76): in a room the chat box and the emote bar show at the bottom, with "Bạn" above the player's
## head; typing holds MENU. The bottom HUD (with the key hints) hides while another overlay holds the controls.
## Doors (G5): a level's exits ask LevelHost to enter another level; inside a level without a NetLobby (an interior)
## the player is away for the room. Progress (G5, PD-048): quest events go to the server, which answers with the
## account's progress and look; items with an avatar option (the polo) and the student card's lanyard show at once.
## Wardrobe (G5b): I opens Tủ đồ while exploring (holding MENU); Lưu saves the look through the G4 profile
## protocol online (with the account's name and major), or applies it at once offline.
## Minigames (G6): a level's minigame entries open the basketball flow (BasketballWiring) in MinigameHost; the piano
## in Tòa A opens the piano flow (PianoWiring, G7). The seats of the classroom in Tòa C open the classroom
## (ClassroomWiring, PD-067).
## Daily challenges (PD-070): in a room the server sends the day's three challenges; DailyWiring shows them on the
## quest card once the quests are done, and the title they earn sits over the player's own name tag.
## Sessions (PD-088): a saved session token logs in without the login screen (SessionWiring); the login and room
## screens, Đăng xuất and Đổi phòng are OnlineScreensWiring.

signal back_to_title_requested

## Space between the room panel and the quest card.
const QUEST_GAP := 4.0
## The tag above the player's own head (Figma 57:89).
const SELF_NAME := "Bạn"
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
@export var game_menu: GameMenu
@export var clock_panel: ClockPanel
@export var connection_screen: ConnectionScreen
@export var ui_audio: UiAudio
@export var room_screen: RoomScreen
@export var room_panel: RoomPanel
@export var quest_hud: Control
@export var toast: Toast
@export var chat_panel: ChatPanel
@export var emote_bar: EmoteBar
@export var invite_card: InviteCard
@export var invite_badge: InviteBadge
## Vỗ tay after someone nearby finished a song (PD-094).
@export var clap_card: ClapCard
@export var key_hints: Control
@export var touch_hud: CampusTouchHud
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

var _quest_top: float = 0.0
var _safe_insets: Dictionary = {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
var _in_room: bool = false
## True while the room panel has something to say: the joined room, or "Ngoại tuyến".
var _room_shown: bool = false
## True while the chat field holds MENU (the room screen holds it too, so a close must not release theirs).
var _chat_holds_menu: bool = false
## The account's look (AvatarLook JSON), drawn on the local player; kept for the next level.
var _avatar_json: String = ""
## The account's major, sent again with the display name when the wardrobe saves the look.
var _major: String = ""
var basketball: BasketballWiring
var piano: PianoWiring
var piano_audience: PianoAudience
var football: FootballWiring
var badminton: BadmintonWiring
var classroom: ClassroomWiring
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
## The login and room screens, Đăng xuất and Đổi phòng (PD-088); it holds the account's display name.
var online: OnlineScreensWiring
## Where Đăng xuất goes; tests clear it to stay in the shell (read once, when the shell is ready).
var logout_scene: String = PauseMenu.TITLE_SCENE
## The wardrobe sent a look to the server and waits for its answer (it saves when it closes, G12d).
var _saving_look := false
var player_card: PlayerCardWiring
## The chat box, the emote bar and the bubbles over the speakers (G2c).
var chat: ChatWiring
## Meeting invitations: Rủ gặp on the mini card, the invitations waiting and the pointer to the place (PD-085, PD-098).
var meet: MeetWiring
## Milestone rewards waiting until the player is free to see them (not in a minigame or a menu).
var _pending_rewards: Array[Dictionary] = []
var _just_graduated := false
## The level the shell is bound to (its seasonal decor follows the daily state, G12e).
var _facade: LevelFacade
## Where the player starts on the online level, and whether the next member count (sent with the join) should step
## the player aside from it (SpawnSpread).
var _spawn: Vector2 = Vector2.INF
var _spread_pending := false
## The room the player last joined.
var _last_room: String = ""


func _ready() -> void:
	PixelScale.apply(get_window())
	_quest_top = quest_hud.offset_top
	if get_viewport() != null:
		get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()
	if MobilePlatform.is_android():
		get_tree().set_auto_accept_quit(false)
	level_host.level_loaded.connect(_on_level_loaded)
	net.connected.connect(_on_connected)
	net.logged_in.connect(_on_logged_in)
	session = SessionWiring.new(net, LocalSettings.new(settings_path), persist_session, AndroidSignIn.find())
	online = OnlineScreensWiring.new(net, session, login_screen, room_screen, gameplay.modes, settings_path)
	online.logout_scene = logout_scene
	online.in_room = func() -> bool: return _in_room
	online.refresh_hud = _refresh_bottom_hud
	login_screen.offline_requested.connect(_on_login_offline_requested)
	character_screen.profile_submitted.connect(net.save_profile)
	net.profile_saved.connect(_on_profile_saved)
	net.profile_refused.connect(func(reason: LoginRules.Refusal) -> void:
		# The wardrobe saves when it closes (G12d): a refused look is told in a notice.
		if _saving_look:
			_saving_look = false
			wardrobe_screen.show_refusal(LoginRules.refusal_text(reason))
			toast.show_message(LoginRules.refusal_text(reason))
			return
		var screen: Variant = wardrobe_screen if wardrobe_screen.visible else character_screen
		screen.show_refusal(LoginRules.refusal_text(reason)))
	wardrobe_screen.settings_path = settings_path
	wardrobe_screen.closed.connect(_on_wardrobe_closed)
	wardrobe_screen.look_saved.connect(_on_wardrobe_saved)
	net.disconnected.connect(_on_left_room)
	net.room_joined.connect(_on_room_joined)
	net.member_count_changed.connect(room_panel.set_count)
	net.member_count_changed.connect(_on_member_count)
	room_panel.code_copied.connect(func(_code: String) -> void: toast.show_message(RoomPanel.COPIED_TEXT))
	chat = ChatWiring.new(net, chat_panel, emote_bar, bubble_arranger, func() -> Player: return gameplay.player,
			func() -> LevelPresence: return _facade.presence if _facade != null and is_instance_valid(_facade) else null,
			touch_hud)
	chat.level_name = func(level: StringName) -> String:
		var definition := level_host.find_level(&"level_campus" if level == &"" else level)
		return definition.display_name if definition != null else ""
	chat.apply_settings(LocalSettings.new(settings_path))
	chat_panel.opened.connect(_on_chat_opened)
	chat_panel.closed.connect(_on_chat_closed)
	gameplay.modes.mode_changed.connect(func(_mode: ModeController.Mode) -> void: _refresh_bottom_hud())
	if quest_hud is QuestHud:
		(quest_hud as QuestHud).view_changed.connect(_refresh_bottom_hud)
	gameplay.quest_event.connect(net.report_quest_event)
	basketball = BasketballWiring.new(gameplay.modes, minigame_host)
	basketball.bind_net(net)
	basketball.has_item = gameplay.inventory.has_item
	basketball.items_received.connect(_on_items_received)
	basketball.settings = LocalSettings.new(settings_path)
	basketball.versus.notice.connect(toast.show_message)
	basketball.versus.player_look = func() -> AvatarLook: return gameplay.player.paperdoll().look
	basketball.player_look = basketball.versus.player_look
	basketball.player_name = _player_name
	basketball.versus.settings = LocalSettings.new(settings_path)
	basketball.versus.online_changed.connect(_refresh_bottom_hud)
	piano = PianoWiring.new(gameplay.modes, minigame_host)
	piano.settings = LocalSettings.new(settings_path)
	piano.bind_net(net)
	piano.has_item = gameplay.inventory.has_item
	piano.items_received.connect(_on_items_received)
	piano.player_look = func() -> AvatarLook: return gameplay.player.paperdoll().look
	piano.player_name = _player_name
	piano.notice.connect(toast.show_message)
	piano_audience = PianoAudience.new(net, clap_card, func(pianist: int) -> bool:
		return _in_room and gameplay.modes.is_exploring() and chat.shows_expressions(pianist), chat.show_clap)
	football = FootballWiring.new(gameplay.modes, minigame_host)
	football.player_look = func() -> AvatarLook: return gameplay.player.paperdoll().look
	football.settings = LocalSettings.new(settings_path)
	football.bind_net(net)
	badminton = BadmintonWiring.new(gameplay.modes, minigame_host)
	badminton.player_look = func() -> AvatarLook: return gameplay.player.paperdoll().look
	badminton.settings = LocalSettings.new(settings_path)
	badminton.settings_path = settings_path
	badminton.bind_net(net)
	classroom = ClassroomWiring.new(gameplay.modes, minigame_host)
	classroom.settings = LocalSettings.new(settings_path)
	classroom.bind_net(net)
	classroom.player = func() -> Player: return gameplay.player
	classroom.notice.connect(toast.show_message)
	menu = MenuWiring.new(gameplay.modes, game_menu, wardrobe_screen, toast)
	menu.open_wardrobe = _on_wardrobe_requested
	menu_pages = MenuPages.new(gameplay, game_menu, clock_panel, basketball, piano, settings_path)
	menu.fill_page = menu_pages.fill
	online.menu = menu
	menu_pages.logout_requested.connect(online.logout)
	menu_pages.account_deletion_requested.connect(online.delete_account)
	menu_pages.switch_room_requested.connect(online.switch_room)
	if key_hints is KeyHints:
		(key_hints as KeyHints).map_pressed.connect(func() -> void: menu.open(GameMenu.Tab.MAP))
		(key_hints as KeyHints).menu_pressed.connect(func() -> void: menu.open(GameMenu.Tab.CARD))
	(game_menu.page(GameMenu.Tab.SETTINGS) as SettingsPage).touch_mode_changed.connect(_refresh_bottom_hud)
	(game_menu.page(GameMenu.Tab.SETTINGS) as SettingsPage).chat_settings_changed.connect(func() -> void:
		chat.apply_settings(LocalSettings.new(settings_path)))
	menu_pages.friends = FriendsWiring.new(net, game_menu.page(GameMenu.Tab.FRIENDS) as FriendsPage, menu_pages, toast, basketball.versus)
	menu_pages.friends.whisper_requested.connect(_on_whisper_requested)
	menu_pages.friends.meet_requested.connect(_on_meet_requested)
	menu_pages.friends.wardrobe = wardrobe_screen
	for screen: Control in [game_menu, wardrobe_screen]:
		screen.visibility_changed.connect(_refresh_invite_badge)
	gameplay.quest_event.connect(func(_kind: StringName, _id: StringName) -> void: menu_pages.refresh_explored())
	gameplay.inventory.item_added.connect(_on_item_added)
	net.progress_received.connect(_on_progress_received)
	connection = ConnectionWiring.new(net, connection_screen, gameplay.modes)
	online.bind_connection(connection)
	if quest_hud is QuestHud:
		daily = DailyWiring.new(net, quest_hud as QuestHud, toast)
		daily.changed.connect(_refresh_bottom_hud)
		daily.changed.connect(_show_decor)
	if mini_card != null and player_picker != null:
		player_card = PlayerCardWiring.new(net, player_picker, mini_card, toast, chat)
		player_card.friend_account = menu_pages.friends.account_of_peer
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
		meet.waiting_changed.connect(_on_invites_waiting)
		meet.versus_requested.connect(func(court: StringName, match_mode: StringName) -> void:
			basketball.versus.accept_invite(court, match_mode))
		basketball.versus.invited.connect(meet.receive_match)
		player_picker.candidates = func() -> Array:
			if not _in_room or not gameplay.modes.is_exploring():
				return []
			return PlayerCardWiring.members_here(net, _facade.presence if _facade != null and is_instance_valid(_facade) else null)
	drl = DrlWiring.new(net, toast)
	menu_pages.drl = drl
	menu_pages.daily = daily
	drl.changed.connect(_refresh_bottom_hud)
	drl.changed.connect(_refresh_wardrobe)
	if daily != null:
		daily.changed.connect(_refresh_wardrobe)
	net.announcement.connect(func(text: String, here: bool) -> void:
		chat_panel.add_system(text)
		toast.show_message(text)
		if celebration != null:
			celebration.celebrate(text, here, _just_graduated)
			_just_graduated = false)
	drl.reward_received.connect(func(reward: Dictionary) -> void:
		_just_graduated = _just_graduated or bool(reward.graduated)
		_pending_rewards.append(reward)
		_show_rewards())
	if reward_dialog != null:
		reward_dialog.closed.connect(func() -> void:
			gameplay.modes.release(ModeController.Mode.MENU)
			_refresh_bottom_hud())
		reward_dialog.wardrobe_requested.connect(func() -> void:
			gameplay.modes.release(ModeController.Mode.MENU)
			menu.open(GameMenu.Tab.WARDROBE))
	ui_audio.bind(toast, gameplay.inventory, gameplay.quest_tracker, level_host)
	connection.offline_started.connect(_on_offline_started)
	level_host.load_level(start_level)


## The window may be resized at any time and sends nothing when it is (PixelScale).
func _process(_delta: float) -> void:
	PixelScale.apply(get_window())


func _on_level_loaded(facade: LevelFacade) -> void:
	_facade = facade
	if _spawn == Vector2.INF and facade.net_lobby != null and facade.player != null:
		_spawn = facade.player.global_position
	# The first swipe of the student card at the gate each day is the day's check-in (G12c); the server decides.
	if facade.gate != null and not facade.gate.card_shown.is_connected(net.report_checkin):
		facade.gate.card_shown.connect(net.report_checkin)
	_show_decor()
	gameplay.bind_level(facade)
	net.bind_level(facade)
	if meet != null:
		meet.level_loaded(facade)
	if facade.bench_seats != null and not facade.bench_seats.seated_changed.is_connected(net.set_on_bench):
		facade.bench_seats.seated_changed.connect(net.set_on_bench)
		facade.bench_seats.occupied = func(at: Vector2) -> bool:
			if net.room == null:
				return false
			return net.room.players.get_children().any(func(node: Node) -> bool:
				return node is RemotePlayer and (node as RemotePlayer).on_bench \
						and (node as RemotePlayer).net_position.distance_to(at) < 4.0)
	net.set_level(&"" if facade.net_lobby != null else facade.level_id)
	menu.bind_level(facade)
	classroom.bind_level(facade)
	# Indoors the clock names the building and floor (improvement review item 9).
	var place := level_host.find_level(facade.level_id)
	clock_panel.show_place(place.display_name if place != null and facade.net_lobby == null else "")
	# M opens the map only where the level has one (not indoors).
	(key_hints as KeyHints).set_map_available(facade.campus_map != null)
	for door in facade.exits:
		if not door.exit_requested.is_connected(_on_exit_requested):
			door.exit_requested.connect(_on_exit_requested)
	for entry in facade.minigame_entries:
		if not entry.minigame_requested.is_connected(_on_minigame_requested):
			entry.minigame_requested.connect(_on_minigame_requested)
	if touch_hud != null and facade.detector != null and not facade.detector.focus_changed.is_connected(_on_detector_focus_changed):
		facade.detector.focus_changed.connect(_on_detector_focus_changed)
	_apply_look()
	_refresh_bottom_hud()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		var was := TouchSettings.is_enabled(LocalSettings.new(settings_path))
		TouchSettings.note_touch_event(event)
		if not was and TouchSettings.is_enabled(LocalSettings.new(settings_path)):
			_refresh_bottom_hud()


func _on_detector_focus_changed(target: Interactable) -> void:
	if touch_hud != null:
		if target != null:
			touch_hud.set_has_focus(true, target.interact_action, target.display_key())
		else:
			touch_hud.set_has_focus(false)


func _on_minigame_requested(game_id: StringName, court_id: StringName) -> void:
	if gameplay.player == null:
		return
	match game_id:
		&"basketball":
			basketball.open(court_id)
		&"piano":
			piano.open(court_id)
		&"football":
			football.open(court_id)
		&"badminton":
			badminton.open(court_id)
		&"classroom":
			classroom.open(court_id)


func _return_to_title() -> void:
	net.disconnect_from_server()
	back_to_title_requested.emit()
	if handle_navigation:
		get_tree().change_scene_to_file(PauseMenu.TITLE_SCENE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		handle_back_request()


## Handles Android system Back: closes open TouchComposeBar, closes Đổi phòng, leaves onboarding screens,
## preserves active NPC dialogue, or emits `pause` for menus, overlays, and minigames.
func handle_back_request() -> bool:
	if scene_transition != null and scene_transition.is_playing():
		return true
	var friends := game_menu.page(GameMenu.Tab.FRIENDS)
	if MobilePlatform.dismiss_open_compose_bar([login_screen, character_screen, room_screen, friends]):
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
	login_screen.close()
	net.disconnect_from_server()
	gameplay.modes.release(ModeController.Mode.MENU)
	_on_offline_started()


## A minigame gave items (the headband, the headphones): one toast each.
func _on_items_received(ids: Array[StringName]) -> void:
	for id in ids:
		toast.show_message(Toast.ITEM_FORMAT % gameplay.inventory.definition(id).display_name)


## Swapping levels inside the door's own signal would free the interior under it: wait for the end of the frame,
## or run the stepped curtain transition for doors that ask for one (PD-091).
func _on_exit_requested(level_id: StringName, spawn_id: StringName) -> void:
	if scene_transition != null and scene_transition.is_playing():
		return
	if _wants_transition(level_id, spawn_id):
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


func _wants_transition(level_id: StringName, spawn_id: StringName) -> bool:
	if scene_transition == null or _facade == null or not is_instance_valid(_facade):
		return false
	for door in _facade.exits:
		if door.target_level == level_id and door.target_spawn == spawn_id and door.transition:
			return true
	return false


## The server's progress (after login and after each reported event) and the look that goes with it.
func _on_progress_received(progress_json: String, avatar_json: String) -> void:
	gameplay.load_progress(progress_json)
	_refresh_wardrobe.call_deferred()
	if not avatar_json.is_empty():
		_avatar_json = avatar_json
		_apply_look()


## The card brings the lanyard and clothes are worn at once (GDD §2a). Online the server does the same and its look
## replaces this one; offline this is the only look.
func _on_item_added(item_id: StringName) -> void:
	if gameplay.player == null:
		return
	var doll := gameplay.player.paperdoll()
	var look := doll.look.duplicate_look() if _avatar_json.is_empty() else AvatarLook.from_json(_avatar_json, doll.catalog)
	if look.receive_item(item_id, gameplay.inventory, doll.catalog):
		_avatar_json = look.to_json()
		_apply_look()
	var item := gameplay.inventory.definition(item_id)
	if item != null and item.icon != null and gameplay.modes.current() != ModeController.Mode.MINIGAME:
		doll.celebrate_item(item.icon)


func _on_connected() -> void:
	gameplay.modes.request(ModeController.Mode.MENU)


## An account without a look goes to the character creator first (G4); otherwise straight to the room screen.
## A new account without a name falls back to the name saved on this machine.
func _on_logged_in(display_name: String, major: String, _is_new: bool, avatar_json: String) -> void:
	login_screen.close()
	var name := display_name if not display_name.is_empty() else LocalSettings.new(settings_path).display_name()
	online.display_name = name
	_major = major
	if avatar_json.is_empty():
		if connection != null:
			connection.give_up()
		character_screen.open(name, StringName(major))
		return
	_avatar_json = avatar_json
	_apply_look()
	if connection != null and connection.is_resuming() and connection.resume_room():
		return
	online.open_rooms(name)


func _on_profile_saved(display_name: String, major: String, avatar_json: String) -> void:
	_avatar_json = avatar_json
	online.display_name = display_name
	_major = major
	_apply_look()
	if _saving_look or wardrobe_screen.visible:
		_saving_look = false
		wardrobe_screen.close()
		return
	character_screen.close()
	online.open_rooms(display_name)


## The player's display name for the minigames' player rows ("Bạn" before there is one).
func _player_name() -> String:
	var name := online.display_name if not online.display_name.is_empty() else LocalSettings.new(settings_path).display_name()
	return name if not name.is_empty() else "Bạn"


## Opens the Thẻ SV / Tủ đồ screen (MenuWiring picks the page) with the player's look, card details and owned items.
func _on_wardrobe_requested() -> void:
	if gameplay.player == null or not gameplay.modes.is_exploring() or not gameplay.modes.request(ModeController.Mode.MENU):
		return
	var name := online.display_name if not online.display_name.is_empty() else LocalSettings.new(settings_path).display_name()
	wardrobe_screen.items = gameplay.inventory.definitions()
	wardrobe_screen.show_drl(drl.state, daily.title if daily != null else "")
	wardrobe_screen.open(gameplay.player.paperdoll().look, name, StringName(_major), gameplay.state.has_student_card, _owned_items())
	_refresh_bottom_hud()


## The wardrobe's data that changes while it is closed: the ĐRL, the title, the items owned (the red dots, G12d).
func _refresh_wardrobe() -> void:
	wardrobe_screen.show_drl(drl.state if drl != null else {}, daily.title if daily != null else "")
	wardrobe_screen.items = gameplay.inventory.definitions()
	wardrobe_screen.set_owned(_owned_items())
	game_menu.set_tab_dot(GameMenu.Tab.WARDROBE, wardrobe_screen.has_new())


func _owned_items() -> Array[ItemDefinition]:
	var owned: Array[ItemDefinition] = []
	for item_id in gameplay.state.items:
		var item := gameplay.inventory.definition(item_id)
		if item != null:
			owned.append(item)
	return owned


func _on_wardrobe_closed() -> void:
	game_menu.set_tab_dot(GameMenu.Tab.WARDROBE, wardrobe_screen.has_new())
	gameplay.modes.release(ModeController.Mode.MENU)
	_refresh_bottom_hud()


## Online the server checks and stores the look (profile_saved closes the wardrobe); offline it applies at once.
func _on_wardrobe_saved(avatar_json: String) -> void:
	if net.is_online():
		_saving_look = true
		net.save_profile(online.display_name, StringName(_major), avatar_json)
		return
	_avatar_json = avatar_json
	_apply_look()
	wardrobe_screen.close()


func _apply_look() -> void:
	if gameplay.player != null and not _avatar_json.is_empty():
		var doll := gameplay.player.paperdoll()
		doll.apply(AvatarLook.from_json(_avatar_json, doll.catalog))


func _on_room_joined(code: String) -> void:
	room_screen.close()
	gameplay.modes.release(ModeController.Mode.MENU)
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
		var taken: Array[Vector2] = []
		if net.room != null:
			for node in net.room.players.get_children():
				var member := node as RemotePlayer
				if member != null and not net.is_me(member.peer_id):
					taken.append(member.net_position)
		SpawnSpread.step_aside(gameplay.player, _spawn, count - 1, taken))


func _on_left_room() -> void:
	login_screen.close()
	character_screen.close()
	wardrobe_screen.close()
	room_screen.close()
	room_panel.clear()
	_room_shown = false
	_in_room = false
	menu_pages.in_room = false
	if daily != null:
		daily.clear()
	drl.clear()
	chat_panel.close()
	gameplay.modes.release(ModeController.Mode.MENU)
	_refresh_bottom_hud()


## Xem thử trường (ConnectionScreen): the room panel says the game is offline and that nothing is saved.
func _on_offline_started() -> void:
	basketball.versus.went_offline()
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
	if not _chat_holds_menu and not basketball.versus.is_online_match():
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
		player_card.show_member.call_deferred(peer_id, display_name, CARD_AT, true)


## Invitations wait for an answer (PD-098): a badge on the menu and its Bạn bè tab, and over a screen that covers both.
func _on_invites_waiting(count: int) -> void:
	menu_pages.friends.invites_waiting = count
	(key_hints as KeyHints).set_waiting(count > 0)
	if touch_hud != null:
		touch_hud.set_menu_badge(count)
	invite_badge.count = count


## The badge is for a screen without the menu's tab bar, whose Bạn bè tab has a dot.
func _refresh_invite_badge() -> void:
	invite_badge.busy = not (gameplay.modes.is_exploring() or _chat_holds_menu or menu.is_open())


## The bottom HUD shows while exploring (or typing); the chat box and emote bar only in a room, the
## emote bar not while typing.
func _refresh_bottom_hud() -> void:
	var free := gameplay.modes.is_exploring() or _chat_holds_menu
	if player_picker != null and (not free or not _in_room):
		player_picker.clear()
	if free and not _pending_rewards.is_empty():
		_show_rewards.call_deferred()
	var in_match := basketball != null and basketball.versus.is_online_match()
	var touch := TouchSettings.is_enabled(LocalSettings.new(settings_path))
	_sync_touch_ui(touch)
	chat_panel.enabled = _in_room and (gameplay.modes.is_exploring() or in_match)
	chat_panel.visible = _in_room and (free or in_match)
	# Nói nhanh on the HUD speaks to the room; the open chat box has its own, to where it writes.
	emote_bar.visible = _in_room and gameplay.modes.is_exploring()
	if meet != null:
		meet.refresh()
	_refresh_invite_badge()
	if not (_in_room and free):
		clap_card.dismiss()
	# The top-left corner holds one big panel at a time: the open quest card, or the room with the quest chip under
	# it. Neither shows under an overlay (a menu, the map, a minigame).
	var tracker := quest_hud as QuestHud
	var card := tracker != null and tracker.visible and tracker.view == QuestHud.View.CARD
	room_panel.visible = _room_shown and free and not card
	_refresh_quest_hud_position()
	key_hints.visible = free and not touch
	if touch_hud != null:
		touch_hud.configure(touch, gameplay.modes.is_exploring() and not gameplay.is_transition_locked() and not _chat_holds_menu,
				_in_room, gameplay.campus_map != null)
	_apply_safe_area()
	clock_panel.visible = free


func _sync_touch_ui(touch: bool) -> void:
	gameplay.touch_enabled = touch
	if gameplay.campus_map != null:
		gameplay.campus_map.touch_enabled = touch
	if gameplay.prompt != null and gameplay.prompt.has_method(&"set_touch_enabled"):
		gameplay.prompt.set_touch_enabled(touch)
	if gameplay.dialogue_box != null and gameplay.dialogue_box.has_method(&"set_touch_enabled"):
		gameplay.dialogue_box.set_touch_enabled(touch)
	if gameplay.sign_view != null and gameplay.sign_view.has_method(&"set_touch_enabled"):
		gameplay.sign_view.set_touch_enabled(touch)
	if quest_hud is QuestHud:
		(quest_hud as QuestHud).set_touch_enabled(touch)
	chat_panel.set_touch_enabled(touch)
	emote_bar.set_touch_enabled(touch)
	clap_card.set_touch_enabled(touch)
	game_menu.set_touch_enabled(touch)
	wardrobe_screen.set_touch_enabled(touch)
	login_screen.set_touch_enabled(touch)
	connection_screen.set_touch_enabled(touch)
	character_screen.set_touch_enabled(touch)
	room_screen.set_touch_enabled(touch)
	var active_settings := LocalSettings.new(settings_path)
	if basketball != null:
		basketball.settings = active_settings
		basketball.versus.settings = active_settings
	if piano != null:
		piano.settings = active_settings
	if football != null:
		football.settings = active_settings
	if badminton != null:
		badminton.settings = active_settings
	if classroom != null:
		classroom.settings = active_settings
	menu_pages.display_name = online.display_name
	menu_pages.refresh_explored()
	if gameplay.player != null:
		gameplay.player.overhead().set_display_name(SELF_NAME if _in_room else "")
		gameplay.player.overhead().set_title(daily.title if _in_room and daily != null else "")
		gameplay.player.overhead().set_year(drl.badge() if _in_room and drl != null else 0)


## Shows the waiting milestone rewards once the player explores (G12b): the box holds the game while it is open.
func _show_rewards() -> void:
	if reward_dialog == null or _pending_rewards.is_empty() or reward_dialog.visible or not gameplay.modes.is_exploring():
		return
	if not gameplay.modes.request(ModeController.Mode.MENU):
		return
	for reward in _pending_rewards:
		var items: Array[ItemDefinition] = []
		for item_id: String in reward.items:
			var item := gameplay.inventory.definition(StringName(item_id))
			if item != null:
				items.append(item)
		reward_dialog.add_reward(items, int(reward.badge), int(reward.milestone))
	_pending_rewards.clear()
	if not reward_dialog.visible:
		gameplay.modes.release(ModeController.Mode.MENU)


## The level's seasonal decor shows while the server runs its event (G12e).
func _show_decor() -> void:
	if _facade == null or not is_instance_valid(_facade):
		return
	for decor in _facade.decorations:
		decor.show_event(daily.event if daily != null else &"")


## Moves the quest card to `top`, keeping its height (it grows downward with its lines).
func _move_quest_hud(top: float) -> void:
	var delta := top - quest_hud.offset_top
	quest_hud.offset_top += delta
	quest_hud.offset_bottom += delta


func _refresh_quest_hud_position() -> void:
	var top_inset := float(_safe_insets.get("top", 0.0))
	_move_quest_hud(room_panel.bottom() + QUEST_GAP if room_panel.visible else _quest_top + top_inset)


func _apply_safe_area() -> void:
	apply_safe_area(MobilePlatform.viewport_safe_insets(self))


func apply_safe_area(insets: Dictionary) -> void:
	_safe_insets = insets
	if touch_hud != null:
		touch_hud.apply_safe_area(insets)
	MobilePlatform.apply_anchored_safe_area(room_panel, insets, 1, 1)
	MobilePlatform.apply_anchored_safe_area(clock_panel, insets, -1, 1)
	MobilePlatform.apply_anchored_safe_area(quest_hud, insets, 1, 0)
	_refresh_quest_hud_position()
