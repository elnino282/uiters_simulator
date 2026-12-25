class_name ShellHudWiring
extends RefCounted
## Top and bottom shell HUD layout, touch UI mode synchronization, and display-cutout safe-area positioning
## (PD-018, PD-068): keeps the room/clock/quest chips, chat box, invite badge, touch controls and overhead labels aligned
## without accumulating safe-area offsets.

## Space between the room panel and the quest card.
const QUEST_GAP := 4.0
## The tag above the player's own head (Figma 57:89).
const SELF_NAME := "Bạn"
## The key hints show how to move, and the open quest card stays, until the player has walked this far in the session (ONB-01).
const MOVE_HINT_DISTANCE := 32.0
## Space for the corner exit, its prompt and a player approaching from the corridor.
const EXIT_CLEARANCE := 144.0

var gameplay: GameplayRoot
var online: OnlineScreensWiring
var wardrobe: WardrobeWiring
var menu: MenuWiring
var menu_pages: MenuPages
var drl: DrlWiring
var daily: DailyWiring
var connection_screen: ConnectionScreen
var room_panel: RoomPanel
var clock_panel: ClockPanel
var quest_hud: Control
var toast: Toast
var chat_panel: ChatPanel
var invite_card: InviteCard
var invite_badge: InviteBadge
var clap_card: ClapCard
var mini_card: MiniCard
var return_card: ReturnCard
var key_hints: Control
var touch_hud: CampusTouchHud
var player_picker: PlayerPicker
var net_stats: NetStats
var basketball: BasketballWiring
var piano: PianoWiring
var meet: MeetWiring
var minigames: Array = []
var settings_path: String

var _quest_top: float = 0.0
## How far the player has walked this session, until MOVE_HINT_DISTANCE.
var _walked: float = 0.0
var _chat_holds_menu: bool = false
var _corner_links := LevelLinks.new()
var _safe_insets: Dictionary = {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}


func _init(gameplay_root: GameplayRoot, online_wiring: OnlineScreensWiring, wardrobe_wiring: WardrobeWiring,
		menu_wiring: MenuWiring, pages: MenuPages, connection_ui: ConnectionScreen,
		hud_nodes: Dictionary, local_settings_path: String) -> void:
	gameplay = gameplay_root
	online = online_wiring
	wardrobe = wardrobe_wiring
	menu = menu_wiring
	menu_pages = pages
	connection_screen = connection_ui
	room_panel = hud_nodes["room_panel"] as RoomPanel
	clock_panel = hud_nodes["clock_panel"] as ClockPanel
	quest_hud = hud_nodes["quest_hud"] as Control
	toast = hud_nodes["toast"] as Toast
	chat_panel = hud_nodes["chat_panel"] as ChatPanel
	invite_card = hud_nodes["invite_card"] as InviteCard
	invite_badge = hud_nodes.get("invite_badge") as InviteBadge
	clap_card = hud_nodes["clap_card"] as ClapCard
	mini_card = hud_nodes.get("mini_card") as MiniCard
	return_card = hud_nodes.get("return_card") as ReturnCard
	key_hints = hud_nodes["key_hints"] as Control
	touch_hud = hud_nodes["touch_hud"] as CampusTouchHud
	player_picker = hud_nodes["player_picker"] as PlayerPicker
	net_stats = hud_nodes.get("net_stats") as NetStats
	settings_path = local_settings_path
	_quest_top = quest_hud.offset_top
	quest_hud.resized.connect(_place_student_card_reminder)
	MobilePlatform.bind_viewport_safe_area(quest_hud, apply_viewport_safe_area)
	if key_hints is KeyHints:
		(key_hints as KeyHints).set_move_hint(true)
	if quest_hud is QuestHud:
		(quest_hud as QuestHud).hold_open(true)


func bind_systems(drl_wiring: DrlWiring, daily_wiring: DailyWiring,
		basketball_wiring: BasketballWiring, piano_wiring: PianoWiring, all_minigames: Array,
		meet_wiring: MeetWiring = null) -> void:
	drl = drl_wiring
	daily = daily_wiring
	basketball = basketball_wiring
	piano = piano_wiring
	minigames = all_minigames
	meet = meet_wiring


## Invitations wait for an answer (PD-098): a badge on the menu and its Bạn bè tab, and over a screen that covers both.
func on_invites_waiting(count: int) -> void:
	menu_pages.friends.invites_waiting = count
	if key_hints is KeyHints:
		(key_hints as KeyHints).set_waiting(count > 0)
	if touch_hud != null:
		touch_hud.set_menu_badge(count)
	if invite_badge != null:
		invite_badge.count = count


## The badge is for a screen without the menu's tab bar, whose Bạn bè tab has a dot.
func refresh_invite_badge() -> void:
	if invite_badge != null:
		invite_badge.busy = not (gameplay.modes.is_exploring() or _chat_holds_menu or menu.is_open())


func bind_level(facade: LevelFacade) -> void:
	if facade.player != null and _walked < MOVE_HINT_DISTANCE and not facade.player.motion_updated.is_connected(_on_player_motion):
		facade.player.motion_updated.connect(_on_player_motion)
	_corner_links.clear()
	var corner := facade.corner_exit
	var sensor := facade.hint_sensor
	_clear_exit_corner(corner != null and sensor != null and sensor.nearby().has(corner))
	if corner != null and sensor != null:
		_corner_links.link(sensor.target_entered, _on_corner_range.bind(corner, true))
		_corner_links.link(sensor.target_exited, _on_corner_range.bind(corner, false))
	if touch_hud == null:
		return
	if facade.detector != null and not facade.detector.focus_changed.is_connected(on_detector_focus_changed):
		facade.detector.focus_changed.connect(on_detector_focus_changed)
	on_detector_focus_changed(facade.detector.focus if facade.detector != null else null)


func _on_corner_range(target: Interactable, corner: LevelExit, nearby: bool) -> void:
	if target == corner:
		_clear_exit_corner(nearby)


## Move the controls at hint range so they stay put while the player chooses an action.
func _clear_exit_corner(nearby: bool) -> void:
	var inset := {"right": EXIT_CLEARANCE if nearby else 0.0}
	MobilePlatform.apply_anchored_safe_area(key_hints, inset, -1, 0)
	if touch_hud != null:
		MobilePlatform.apply_anchored_safe_area(touch_hud.right_buttons, inset, -1, 0)


## Counts the distance actually walked (a spawn step aside does not count); far enough, the move hint goes.
func _on_player_motion(_direction: Vector2, actual_velocity: Vector2) -> void:
	if _walked >= MOVE_HINT_DISTANCE:
		return
	_walked += actual_velocity.length() / float(Engine.physics_ticks_per_second)
	if _walked >= MOVE_HINT_DISTANCE:
		if key_hints is KeyHints:
			(key_hints as KeyHints).set_move_hint(false)
		if touch_hud != null:
			touch_hud.set_move_hint(false)
		if quest_hud is QuestHud:
			(quest_hud as QuestHud).hold_open(false)


func on_detector_focus_changed(target: Interactable) -> void:
	if touch_hud == null:
		return
	if target != null:
		touch_hud.set_has_focus(true, target.interact_action, target.prompt)
	else:
		touch_hud.set_has_focus(false)


func note_touch_event(event: InputEvent, in_room: bool, room_shown: bool, chat_holds_menu: bool) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		var was := TouchSettings.is_enabled(LocalSettings.new(settings_path))
		TouchSettings.note_touch_event(event)
		if not was and TouchSettings.is_enabled(LocalSettings.new(settings_path)):
			refresh(in_room, room_shown, chat_holds_menu)


## The bottom HUD shows while exploring (or typing); the chat box only in a room.
func refresh(in_room: bool, room_shown: bool, chat_holds_menu: bool) -> void:
	_chat_holds_menu = chat_holds_menu
	var free := gameplay.modes.is_exploring() or chat_holds_menu
	if player_picker != null and (not free or not in_room):
		player_picker.clear()
	wardrobe.flush_rewards_if_free(free)
	var in_match := basketball != null and basketball.versus.is_online_match()
	var touch := TouchSettings.is_enabled(LocalSettings.new(settings_path))
	sync_touch_ui(touch, in_room)
	chat_panel.enabled = in_room and (gameplay.modes.is_exploring() or in_match)
	chat_panel.visible = in_room and (free or in_match)
	if meet != null:
		meet.refresh()
	refresh_invite_badge()
	if not (in_room and free):
		clap_card.dismiss()
	# The top-left corner holds one big panel at a time: the open quest card, or the room with the quest chip under
	# it. Neither shows under an overlay (a menu, the map, a minigame).
	var tracker := quest_hud as QuestHud
	var card := tracker != null and tracker.visible and tracker.view == QuestHud.View.CARD
	room_panel.visible = room_shown and free and not card
	_refresh_quest_hud_position()
	key_hints.visible = free and not touch
	if net_stats != null:
		net_stats.set_free(free)
	if touch_hud != null:
		touch_hud.configure(touch, gameplay.modes.is_exploring() and not chat_holds_menu, in_room,
				gameplay.is_transition_locked())
	apply_viewport_safe_area()
	clock_panel.visible = free


func sync_touch_ui(touch: bool, in_room: bool) -> void:
	gameplay.touch_enabled = touch
	if gameplay.overlay_map != null:
		gameplay.overlay_map.touch_enabled = touch
	for control: Variant in [
		gameplay.prompt, gameplay.dialogue_box, gameplay.sign_view, gameplay.student_card_reminder,
		quest_hud as QuestHud, chat_panel, invite_card, return_card, clap_card, mini_card,
		menu.menu, wardrobe.wardrobe, wardrobe.reward_dialog, online.login_screen,
		connection_screen, online.locked_screen, wardrobe.character, online.room_screen, player_picker,
	]:
		if control != null and (control as Object).has_method(&"set_touch_enabled"):
			(control as Object).call(&"set_touch_enabled", touch)
	var active_settings := LocalSettings.new(settings_path)
	for minigame: Variant in minigames:
		if minigame != null:
			minigame.settings = active_settings
	if piano != null:
		piano.sync_touch(touch)
	menu_pages.display_name = online.display_name
	menu_pages.refresh_explored()
	if gameplay.player != null:
		gameplay.player.overhead().set_display_name(SELF_NAME if in_room else "")
		gameplay.player.overhead().set_year(drl.badge() if in_room and drl != null else 0)


func apply_viewport_safe_area() -> void:
	apply_safe_area(MobilePlatform.viewport_safe_insets(quest_hud))


func apply_safe_area(insets: Dictionary) -> void:
	_safe_insets = insets
	if touch_hud != null:
		touch_hud.apply_safe_area(insets)
	MobilePlatform.apply_anchored_safe_area(room_panel, insets, 1, 1)
	var clock_insets := insets.duplicate()
	if touch_hud != null:
		clock_insets["right"] = float(insets.get("right", 0.0)) + touch_hud.menu_gutter()
	MobilePlatform.apply_anchored_safe_area(clock_panel, clock_insets, -1, 1)
	MobilePlatform.apply_anchored_safe_area(quest_hud, insets, 1, 0)
	MobilePlatform.apply_anchored_safe_area(gameplay.student_card_reminder, insets, 1, 0)
	if toast != null:
		toast.apply_safe_area(clock_insets)
	MobilePlatform.apply_anchored_safe_area(invite_card, insets, -1, 1)
	if return_card != null:
		MobilePlatform.apply_anchored_safe_area(return_card, insets, -1, 1)
	if invite_badge != null:
		MobilePlatform.apply_anchored_safe_area(invite_badge, insets, -1, -1)
	MobilePlatform.apply_anchored_safe_area(clap_card, insets, 0, 1)
	if net_stats != null:
		MobilePlatform.apply_anchored_safe_area(net_stats, insets, 0, -1)
	if chat_panel != null:
		chat_panel.apply_safe_area(insets)
	if mini_card != null:
		mini_card.apply_safe_area(insets)
	_refresh_quest_hud_position()


## Moves the quest card to `top`, keeping its height (it grows downward with its lines).
func _move_quest_hud(top: float) -> void:
	var delta := top - quest_hud.offset_top
	quest_hud.offset_top += delta
	quest_hud.offset_bottom += delta


func _refresh_quest_hud_position() -> void:
	var top_inset := float(_safe_insets.get("top", 0.0))
	_move_quest_hud(room_panel.bottom() + QUEST_GAP if room_panel.visible else _quest_top + top_inset)
	_place_student_card_reminder()


func _place_student_card_reminder() -> void:
	var reminder := gameplay.student_card_reminder
	if reminder != null:
		reminder.position.y = quest_hud.get_rect().end.y + QUEST_GAP
