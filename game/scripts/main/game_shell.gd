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
## Wardrobe (G5b): I opens "Thẻ SV & Tủ đồ" while exploring (holding MENU); Lưu saves the look through the G4 profile
## protocol online (with the account's name and major), or applies it at once offline.
## Minigames (G6): a level's minigame entries open the basketball flow (BasketballWiring) in MinigameHost; the piano
## in Tòa A opens the piano flow (PianoWiring, G7). The seats of the classroom in Tòa C open the classroom
## (ClassroomWiring, PD-067).
## Daily challenges (PD-070): in a room the server sends the day's three challenges; DailyWiring shows them on the
## quest card once the quests are done, and the title they earn sits over the player's own name tag.

signal back_to_title_requested

## Space between the room panel and the quest card.
const QUEST_GAP := 4.0
## The tag above the player's own head (Figma 57:89).
const SELF_NAME := "Bạn"
## The emote bar has no emotes yet (GDD §2 #16: the owner designs them): it stays hidden so its empty slots do not
## cover the campus (audit 2026-11-24). Turn it on with the first emote.
const EMOTES_READY := false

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
@export var emote_bar: Control
@export var key_hints: Control
@export var touch_hud: CampusTouchHud
## Where the display name is remembered (tests use their own file).
@export var settings_path: String = LocalSettings.DEFAULT_PATH
## Off in headless tests so Back navigation checks do not swap out the test SceneTree.
@export var handle_navigation: bool = true

var _quest_top: float = 0.0
var _in_room: bool = false
## True while the room panel has something to say: the joined room, or "Ngoại tuyến".
var _room_shown: bool = false
## True while the chat field holds MENU (the room screen holds it too, so a close must not release theirs).
var _chat_holds_menu: bool = false
## The account's look (AvatarLook JSON), drawn on the local player; kept for the next level.
var _avatar_json: String = ""
## The account's display name and major, sent again when the wardrobe saves the look.
var _display_name: String = ""
var _major: String = ""
var basketball: BasketballWiring
var piano: PianoWiring
var football: FootballWiring
var classroom: ClassroomWiring
## The Esc menu (G10): its tabs across the wardrobe, the map and the menu's pages, and what the pages show.
var menu: MenuWiring
## The screen for an unreachable server or a lost connection, and the choice to go on without one.
var connection: ConnectionWiring
var menu_pages: MenuPages
## The day's challenges on the quest card and the title they earn (PD-070).
var daily: DailyWiring


func _ready() -> void:
	PixelScale.apply(get_window())
	if get_viewport() != null:
		get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()
	if MobilePlatform.is_android():
		get_tree().set_auto_accept_quit(false)
	level_host.level_loaded.connect(_on_level_loaded)
	_quest_top = quest_hud.offset_top
	net.connected.connect(_on_connected)
	net.auth_info.connect(_on_auth_info)
	net.logged_in.connect(_on_logged_in)
	net.login_refused.connect(login_screen.show_refusal)
	login_screen.dev_login_requested.connect(net.login_dev)
	login_screen.token_received.connect(net.login_google)
	login_screen.offline_requested.connect(_on_login_offline_requested)
	character_screen.profile_submitted.connect(net.save_profile)
	net.profile_saved.connect(_on_profile_saved)
	net.profile_refused.connect(func(reason: LoginRules.Refusal) -> void:
		var screen: Variant = wardrobe_screen if wardrobe_screen.visible else character_screen
		screen.show_refusal(LoginRules.refusal_text(reason)))
	wardrobe_screen.open_requested.connect(_on_wardrobe_requested)
	wardrobe_screen.closed.connect(_on_wardrobe_closed)
	wardrobe_screen.look_saved.connect(_on_wardrobe_saved)
	net.disconnected.connect(_on_left_room)
	net.room_info.connect(room_screen.set_room_info)
	net.join_refused.connect(room_screen.show_refusal)
	net.room_joined.connect(_on_room_joined)
	net.member_count_changed.connect(room_panel.set_count)
	room_screen.join_requested.connect(_on_join_requested)
	room_screen.create_requested.connect(_on_create_requested)
	room_panel.code_copied.connect(func(_code: String) -> void: toast.show_message(RoomPanel.COPIED_TEXT))
	net.chat_received.connect(_on_chat_received)
	net.system_message.connect(chat_panel.add_system)
	chat_panel.message_submitted.connect(net.send_chat)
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
	basketball.versus.settings = LocalSettings.new(settings_path)
	basketball.versus.online_changed.connect(_refresh_bottom_hud)
	piano = PianoWiring.new(gameplay.modes, minigame_host)
	piano.settings = LocalSettings.new(settings_path)
	piano.bind_net(net)
	piano.has_item = gameplay.inventory.has_item
	piano.items_received.connect(_on_items_received)
	football = FootballWiring.new(gameplay.modes, minigame_host)
	football.player_look = func() -> AvatarLook: return gameplay.player.paperdoll().look
	football.settings = LocalSettings.new(settings_path)
	football.bind_net(net)
	classroom = ClassroomWiring.new(gameplay.modes, minigame_host)
	classroom.settings = LocalSettings.new(settings_path)
	classroom.bind_net(net)
	classroom.player = func() -> Player: return gameplay.player
	classroom.notice.connect(toast.show_message)
	menu = MenuWiring.new(gameplay.modes, game_menu, wardrobe_screen, toast)
	menu.open_wardrobe = _on_wardrobe_requested
	menu_pages = MenuPages.new(gameplay, game_menu, clock_panel, basketball, piano, settings_path)
	menu.fill_page = menu_pages.fill
	menu_pages.logout_requested.connect(_on_logout_requested)
	(game_menu.page(GameMenu.Tab.SETTINGS) as SettingsPage).touch_mode_changed.connect(_refresh_bottom_hud)
	menu_pages.friends = FriendsWiring.new(net, game_menu.page(GameMenu.Tab.FRIENDS) as FriendsPage, menu_pages, toast, basketball.versus)
	gameplay.quest_event.connect(func(_kind: StringName, _id: StringName) -> void: menu_pages.refresh_explored())
	gameplay.inventory.item_added.connect(_on_item_added)
	net.progress_received.connect(_on_progress_received)
	connection = ConnectionWiring.new(net, connection_screen, gameplay.modes)
	if quest_hud is QuestHud:
		daily = DailyWiring.new(net, quest_hud as QuestHud, toast)
		daily.changed.connect(_refresh_bottom_hud)
	ui_audio.bind(toast, gameplay.inventory, gameplay.quest_tracker, level_host)
	connection.offline_started.connect(_on_offline_started)
	level_host.load_level(start_level)


## The window may be resized at any time and sends nothing when it is (PixelScale).
func _process(_delta: float) -> void:
	PixelScale.apply(get_window())


func _on_level_loaded(facade: LevelFacade) -> void:
	gameplay.bind_level(facade)
	net.bind_level(facade)
	net.set_level(&"" if facade.net_lobby != null else facade.level_id)
	menu.bind_level(facade)
	classroom.bind_level(facade)
	# M opens the map only where the level has one (not indoors).
	for hint in [^"Row/MapKey", ^"Row/MapLabel"]:
		(key_hints.get_node(hint) as CanvasItem).visible = facade.campus_map != null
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
		touch_hud.set_has_focus(target != null)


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
		&"classroom":
			classroom.open(court_id)


## Đăng xuất in Cài đặt: leave the server and go back to the title screen (there is no local save, PD-048).
func _on_logout_requested() -> void:
	menu.close()
	_return_to_title()


func _return_to_title() -> void:
	net.disconnect_from_server()
	back_to_title_requested.emit()
	if handle_navigation:
		get_tree().change_scene_to_file(PauseMenu.TITLE_SCENE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		handle_back_request()


## Handles Android system Back: closes open TouchComposeBar, leaves onboarding screens, or emits `pause`.
func handle_back_request() -> bool:
	var friends := game_menu.page(GameMenu.Tab.FRIENDS)
	if MobilePlatform.dismiss_open_compose_bar([login_screen, character_screen, room_screen, friends]):
		return true
	if connection_screen.visible or login_screen.visible or character_screen.visible or room_screen.visible:
		_return_to_title()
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


## Swapping levels inside the door's own signal would free the interior under it: wait for the end of the frame.
func _on_exit_requested(level_id: StringName, spawn_id: StringName) -> void:
	level_host.enter.call_deferred(level_id, spawn_id)


## The server's progress (after login and after each reported event) and the look that goes with it.
func _on_progress_received(progress_json: String, avatar_json: String) -> void:
	gameplay.load_progress(progress_json)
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


func _on_connected() -> void:
	gameplay.modes.request(ModeController.Mode.MENU)


func _on_auth_info(dev_login: bool, client_id: String) -> void:
	login_screen.open(dev_login, client_id, LocalSettings.new(settings_path).display_name())


## An account without a look goes to the character creator first (G4); otherwise straight to the room screen.
## A new account without a name falls back to the name saved on this machine.
func _on_logged_in(display_name: String, major: String, _is_new: bool, avatar_json: String) -> void:
	login_screen.close()
	var name := display_name if not display_name.is_empty() else LocalSettings.new(settings_path).display_name()
	_display_name = name
	_major = major
	if avatar_json.is_empty():
		character_screen.open(name, StringName(major))
		return
	_avatar_json = avatar_json
	_apply_look()
	_open_rooms(name)


func _on_profile_saved(display_name: String, major: String, avatar_json: String) -> void:
	_avatar_json = avatar_json
	_display_name = display_name
	_major = major
	_apply_look()
	if wardrobe_screen.visible:
		wardrobe_screen.close()
		return
	character_screen.close()
	_open_rooms(display_name)


## I while exploring: the wardrobe with the player's look, card details and owned items.
func _on_wardrobe_requested() -> void:
	if gameplay.player == null or not gameplay.modes.is_exploring() or not gameplay.modes.request(ModeController.Mode.MENU):
		return
	var owned: Array[ItemDefinition] = []
	for item_id in gameplay.state.items:
		var item := gameplay.inventory.definition(item_id)
		if item != null:
			owned.append(item)
	var name := _display_name if not _display_name.is_empty() else LocalSettings.new(settings_path).display_name()
	wardrobe_screen.open(gameplay.player.paperdoll().look, name, StringName(_major), gameplay.state.has_student_card, owned)
	_refresh_bottom_hud()


func _on_wardrobe_closed() -> void:
	gameplay.modes.release(ModeController.Mode.MENU)
	_refresh_bottom_hud()


## Online the server checks and stores the look (profile_saved closes the wardrobe); offline it applies at once.
func _on_wardrobe_saved(avatar_json: String) -> void:
	if net.is_online():
		net.save_profile(_display_name, StringName(_major), avatar_json)
		return
	_avatar_json = avatar_json
	_apply_look()
	wardrobe_screen.close()


func _open_rooms(display_name: String) -> void:
	room_screen.open(display_name)
	net.request_rooms()


func _apply_look() -> void:
	if gameplay.player != null and not _avatar_json.is_empty():
		var doll := gameplay.player.paperdoll()
		doll.apply(AvatarLook.from_json(_avatar_json, doll.catalog))


func _on_join_requested(display_name: String, code: String) -> void:
	LocalSettings.new(settings_path).set_display_name(display_name)
	_display_name = display_name
	net.join(display_name, code)


func _on_create_requested(display_name: String, listed: bool) -> void:
	LocalSettings.new(settings_path).set_display_name(display_name)
	_display_name = display_name
	net.create_room(display_name, listed)


func _on_room_joined(code: String) -> void:
	room_screen.close()
	gameplay.modes.release(ModeController.Mode.MENU)
	room_panel.show_room(code)
	_room_shown = true
	_in_room = true
	chat_panel.clear_log()
	_refresh_bottom_hud()


func _on_left_room() -> void:
	login_screen.close()
	character_screen.close()
	wardrobe_screen.close()
	room_screen.close()
	room_panel.clear()
	_room_shown = false
	_in_room = false
	if daily != null:
		daily.clear()
	chat_panel.close()
	gameplay.modes.release(ModeController.Mode.MENU)
	_refresh_bottom_hud()


## Xem thử trường (ConnectionScreen): the room panel says the game is offline and that nothing is saved.
func _on_offline_started() -> void:
	room_panel.show_offline()
	_room_shown = true
	_refresh_bottom_hud()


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


## Adds the message to the log and shows it in a bubble over the sender: the local player, or the sender's node.
func _on_chat_received(sender_id: int, display_name: String, text: String) -> void:
	chat_panel.add_message(display_name, text)
	if net.is_me(sender_id):
		if gameplay.player != null:
			gameplay.player.overhead().say(text)
	elif net.room != null:
		var sender := net.room.players.get_node_or_null(str(sender_id)) as RemotePlayer
		if sender != null:
			sender.say(text)


## The bottom HUD shows while exploring (or typing); the chat box and emote bar only in a room.
func _refresh_bottom_hud() -> void:
	var free := gameplay.modes.is_exploring() or _chat_holds_menu
	var in_match := basketball != null and basketball.versus.is_online_match()
	var touch := TouchSettings.is_enabled(LocalSettings.new(settings_path))
	_sync_touch_ui(touch)
	chat_panel.enabled = _in_room and (gameplay.modes.is_exploring() or in_match)
	chat_panel.visible = _in_room and (free or in_match)
	emote_bar.visible = EMOTES_READY and _in_room and free
	# The top-left corner holds one big panel at a time: the open quest card, or the room with the quest chip under
	# it. Neither shows under an overlay (a menu, the map, a minigame).
	var tracker := quest_hud as QuestHud
	var card := tracker != null and tracker.visible and tracker.view == QuestHud.View.CARD
	room_panel.visible = _room_shown and free and not card
	_move_quest_hud(room_panel.offset_bottom + QUEST_GAP if room_panel.visible else _quest_top)
	key_hints.visible = free and not touch
	if touch_hud != null:
		touch_hud.configure(touch, gameplay.modes.is_exploring() and not _chat_holds_menu, _in_room, gameplay.campus_map != null)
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
	if classroom != null:
		classroom.settings = active_settings
	menu_pages.display_name = _display_name
	menu_pages.refresh_explored()
	if gameplay.player != null:
		gameplay.player.overhead().set_display_name(SELF_NAME if _in_room else "")
		gameplay.player.overhead().set_title(daily.title if _in_room and daily != null else "")


## Moves the quest card to `top`, keeping its height (it grows downward with its lines).
func _move_quest_hud(top: float) -> void:
	var delta := top - quest_hud.offset_top
	quest_hud.offset_top += delta
	quest_hud.offset_bottom += delta


func _apply_safe_area() -> void:
	if touch_hud == null:
		return
	var vp := get_viewport()
	var viewport_size := vp.get_visible_rect().size if vp != null else Vector2(640, 360)
	var window := get_window()
	var window_size := window.size if window != null else Vector2i.ZERO
	touch_hud.apply_safe_area(MobilePlatform.safe_area_insets(viewport_size, window_size))
