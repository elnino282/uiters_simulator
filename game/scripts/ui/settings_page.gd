class_name SettingsPage
extends PanelContainer
## The menu's Cài đặt tab (G10, Figma 60:168, half scale). Âm thanh: Nhạc nền, Hiệu ứng, Đàn piano (the Music, SFX and
## Piano buses). Hiển thị: Toàn màn hình, Hiện ping và FPS (NetStats, `net_stats_changed`). Điều khiển: the keys. Minigame: the piano's latency with Hiệu chỉnh. Tài
## khoản: the player's name, Đổi phòng (online only) and Đăng xuất, which asks once more (PD-088). Every change is
## kept on this device at once (LocalSettings; PD-048: settings are the only thing the client saves) and applied at
## once; a volume slider is kept when it is let go and when the page closes. Khôi phục mặc định puts the defaults back
## and keeps them. "Ánh sáng theo giờ thật" is shown locked ("Sắp có"). Chat (chat audit P1-8): Cỡ chữ (chat, and with UiTextSize the quest card, dialogue and results) (Thường,
## Lớn) for the chat box, and whether chat shows bubbles over heads and the "X đã vào phòng" lines
## (`chat_settings_changed`). Quyền riêng tư (PD-100) shows what the game keeps in place of the settings, with the
## privacy page's link, Ghi công (the credits and licences page, audit LEGAL-01) and, in a room, Đăng xuất mọi nơi (the
## account's sessions end on every device, SEC-L2) and Xóa tài khoản, each of which asks once more. Biểu cảm, apart from the bubbles: Giảm (no claps over heads, no offer to clap) and Chỉ bạn
## bè (only those of friends). Minigame also has "Giảm chuyển động
## (mọi môn)" for every sport and the classroom (no shake, hit-stop, slow motion or bouncing words; fewer particles) and,
## with touch controls only (a computer never vibrates), "Rung điện thoại". Gợi ý turns the tips of TipWiring off (PX-10). Liên kết (PD-105) shows, in place of the settings,
## a card each for the Google account and the Discord link (DiscordWiring fills it with show_discord; Ngắt kết nối asks
## once more), with their brand logos, and the community card's Tham gia, which opens the server and links nothing.

signal calibrate_requested
signal logout_requested
## Đăng xuất mọi nơi was pressed twice (SEC-L2).
signal logout_everywhere_requested
## Xóa tài khoản was pressed twice (PD-100).
signal account_deletion_requested
## Đổi phòng: the room screen over the game, to join another room (PD-088).
signal switch_room_requested
signal touch_mode_changed
signal chat_settings_changed
signal net_stats_changed
## The Discord card's buttons (DiscordLinkState.ACTION_*): Ngắt kết nối only after its second press.
signal discord_action_requested(action: String)
## Tham gia: the community invite.
signal community_requested

const SECTION := "settings"
const BUSES := {&"Music": "music", &"SFX": "sfx", &"Piano": "piano"}
const DEFAULT_VOLUME := 80
## Each bus's default (percent): the music under the sounds (Nhạc nền 60%, Hiệu ứng and Đàn piano DEFAULT_VOLUME).
const DEFAULT_VOLUMES: Dictionary[StringName, int] = {&"Music": 60, &"SFX": DEFAULT_VOLUME, &"Piano": DEFAULT_VOLUME}
const PERCENT_FORMAT := "%d%%"
const OFFSET_FORMAT := "Độ trễ âm thanh: %+d ms"
const SAVED := "Đã lưu"
const LOGOUT := "Đăng xuất"
const LOGOUT_CONFIRM := "Bấm lần nữa để thoát"
const EVERYWHERE := "Đăng xuất mọi nơi"
const EVERYWHERE_CONFIRM := "Bấm lần nữa để thoát mọi nơi"
const DELETE := "Xóa tài khoản"
const DELETE_CONFIRM := "Bấm lần nữa để xóa hẳn"
const UNLINK_CONFIRM := "Bấm lần nữa để ngắt"
## LocalSettings keys of the chat settings (SECTION), and their defaults: normal text, bubbles and join lines on.
const CHAT_LARGE := "chat_text_large"
const CHAT_BUBBLES := "chat_bubbles"
const CHAT_PRESENCE := "chat_presence"
## LocalSettings keys (SECTION) of fewer expressions and of friends' only, off by default; ChatWiring reads them.
const EXPRESSIONS_REDUCED := "expressions_reduced"
const EXPRESSIONS_FRIENDS := "expressions_friends"
## LocalSettings key (SECTION) of less motion in every minigame, off by default (the key keeps its first name);
## FootballVersusScreen, BadmintonVersusScreen, ShootoutScreen, VersusScreen, PoolScreen, PingpongScreen and
## ClassroomScreen read it.
const FOOTBALL_REDUCED := "football_reduced_motion"
## LocalSettings key (SECTION) of the phone's vibration in minigames, on by default (GameFeel.vibrate asks vibrates()).
const VIBRATION := "vibration"

## LocalSettings key (SECTION) of the tips shown once each (TipWiring), on by default.
const TIPS := "tips"
## LocalSettings key (SECTION) of the ping and frame rate line (NetStats), off by default.
const NET_STATS := "net_stats"

var settings := LocalSettings.new()
var _touch_enabled: bool = false
## True once open() read a settings file: before that nothing is written.
var _opened: bool = false
var _volumes_dirty: bool = false
## Đăng xuất was pressed once and waits for the second press.
var _logout_armed: bool = false
var _everywhere_armed: bool = false
var _delete_armed: bool = false
var _unlink_armed: bool = false
## The Discord row as DiscordLinkState.view() gave it last.
var _discord_view: Dictionary = {}

@onready var _sliders: Dictionary[StringName, HSlider] = {&"Music": %MusicSlider, &"SFX": %SfxSlider, &"Piano": %PianoSlider}
@onready var _percents: Dictionary[StringName, Label] = {&"Music": %MusicPercent, &"SFX": %SfxPercent, &"Piano": %PianoPercent}
@onready var _fullscreen_on: Button = %FullscreenOn
@onready var _fullscreen_off: Button = %FullscreenOff
@onready var _touch_auto: Button = %TouchAuto
@onready var _touch_on: Button = %TouchOn
@onready var _touch_off: Button = %TouchOff
@onready var _text_normal: Button = %TextNormal
@onready var _text_large: Button = %TextLarge
@onready var _chat_bubbles: Button = %ChatBubbles
@onready var _chat_presence: Button = %ChatPresence
@onready var _expressions_reduced: Button = %ExpressionsReduced
@onready var _expressions_friends: Button = %ExpressionsFriends
@onready var _football_reduced: Button = %FootballReduced
@onready var _football_full: Button = %FootballFull
@onready var _vibration_on: Button = %VibrationOn
@onready var _vibration_off: Button = %VibrationOff
@onready var _tips_on: Button = %TipsOn
@onready var _tips_off: Button = %TipsOff
@onready var _stats_on: Button = %StatsOn
@onready var _stats_off: Button = %StatsOff
@onready var _logout: Button = %Logout
@onready var _everywhere: Button = %LogoutEverywhere
@onready var _switch_room: Button = %SwitchRoom
@onready var _columns: Control = %Columns
@onready var _scroll: ScrollContainer = %SettingsScroll
@onready var _privacy: Control = %PrivacyInfo
@onready var _delete: Button = %DeleteAccount
@onready var _linked: Control = %LinkedInfo
@onready var _linked_scroll: ScrollContainer = %LinkedScroll
@onready var _discord_action: Button = %DiscordAction
@onready var _discord_cancel: Button = %DiscordCancel


func _ready() -> void:
	_scroll.get_v_scroll_bar().theme_type_variation = &"SongScrollBar"
	_linked_scroll.get_v_scroll_bar().theme_type_variation = &"SongScrollBar"
	var group := ButtonGroup.new()
	_fullscreen_on.button_group = group
	_fullscreen_off.button_group = group
	var text_group := ButtonGroup.new()
	_text_normal.button_group = text_group
	_text_large.button_group = text_group
	var touch_group := ButtonGroup.new()
	for btn: Button in [_touch_auto, _touch_on, _touch_off]:
		btn.button_group = touch_group
	# HSlider takes its track height from the style's content margins. Keep the shared progress bar untouched.
	var track := get_theme_stylebox(&"background", &"OnlineBar").duplicate() as StyleBox
	track.content_margin_top = 4.0
	track.content_margin_bottom = 4.0
	var fill := get_theme_stylebox(&"fill", &"OnlineBar")
	for bus: StringName in _sliders:
		var slider := _sliders[bus]
		slider.add_theme_stylebox_override(&"slider", track)
		for state in [&"grabber_area", &"grabber_area_highlight"]:
			slider.add_theme_stylebox_override(state, fill)
		slider.focus_entered.connect(_percents[bus].set.bind(&"theme_type_variation", &"UiSpeakerLabel"))
		slider.focus_exited.connect(_percents[bus].set.bind(&"theme_type_variation", &"OnlineTitle"))
		slider.value_changed.connect(func(percent: float) -> void:
			_volumes_dirty = true
			(%Status as Label).text = ""
			_percents[bus].text = PERCENT_FORMAT % int(percent)
			apply_volume(bus, int(percent)))
		slider.drag_ended.connect(func(changed: bool) -> void:
			if changed:
				_store({}))
	var motion_group := ButtonGroup.new()
	_football_reduced.button_group = motion_group
	_football_full.button_group = motion_group
	var vibration_group := ButtonGroup.new()
	_vibration_on.button_group = vibration_group
	_vibration_off.button_group = vibration_group
	var tips_group := ButtonGroup.new()
	_tips_on.button_group = tips_group
	_tips_off.button_group = tips_group
	var stats_group := ButtonGroup.new()
	_stats_on.button_group = stats_group
	_stats_off.button_group = stats_group
	for toggle: Button in [_fullscreen_on, _fullscreen_off, _touch_auto, _touch_on, _touch_off, _text_normal,
			_text_large, _chat_bubbles, _chat_presence, _expressions_reduced, _expressions_friends, _football_reduced, _football_full,
			_vibration_on, _vibration_off, _tips_on, _tips_off, _stats_on, _stats_off]:
		toggle.toggled.connect(func(on: bool) -> void:
			# A button group toggles two buttons: save once, for the one turned on (or a lone toggle).
			if on or toggle.button_group == null:
				save(toggle))
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree() and _opened and _volumes_dirty:
			_store({}))
	(%Defaults as Button).pressed.connect(restore_defaults)
	(%Calibrate as Button).pressed.connect(calibrate_requested.emit)
	_logout.pressed.connect(_on_logout_pressed)
	_everywhere.pressed.connect(_on_everywhere_pressed)
	_switch_room.pressed.connect(switch_room_requested.emit)
	(%Privacy as Button).pressed.connect(show_privacy.bind(true))
	(%PrivacyBack as Button).pressed.connect(show_privacy.bind(false))
	(%PrivacyPage as Button).pressed.connect(PrivacyPage.open)
	(%Credits as Button).pressed.connect(CreditsPage.open)
	_delete.pressed.connect(_on_delete_pressed)
	(%Linked as Button).pressed.connect(show_linked.bind(true))
	(%LinkedBack as Button).pressed.connect(show_linked.bind(false))
	(%JoinServer as Button).pressed.connect(community_requested.emit)
	_discord_action.pressed.connect(_on_discord_action)
	_discord_cancel.pressed.connect(func() -> void: discord_action_requested.emit(DiscordLinkState.ACTION_CANCEL))
	var page := MobilePlatform.web_screen()
	apply_platform(MobilePlatform.is_android(), page == null or bool(page.canFullscreen()))


## Hides the fullscreen toggle row on Android, where the app is natively immersive fullscreen, and in a browser that
## has no fullscreen for a page (an iPhone's Safari).
func apply_platform(is_android: bool, can_fullscreen: bool = true) -> void:
	var row := _columns.get_node_or_null("Left/FullscreenRow") as Control
	if row != null:
		row.visible = not is_android and can_fullscreen


## Swaps the PC key legend for the touch controls summary and expands action touch targets when touch is enabled (Figma A17).
func set_touch_enabled(on: bool) -> void:
	if _touch_enabled == on:
		return
	_touch_enabled = on
	for path: String in ["%PrivacyBack", "%PrivacyPage", "%Credits", "%DeleteAccount", "%LogoutEverywhere"]:
		TouchUi.apply_min_height(get_node_or_null(path) as Control, on, TouchUi.DEFAULT_TOUCH_MIN_HEIGHT)
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if on else ScrollContainer.SCROLL_MODE_DISABLED
	(_columns.get_node("ScrollGap") as Control).visible = on
	(_columns.get_node("Right/TipsRow") as BoxContainer).vertical = on
	(_columns.get_node("Left/StatsRow") as BoxContainer).vertical = on
	# One row more than the right column with a mouse; on touch the headings of both columns line up.
	(_columns.get_node("Left") as Control).add_theme_constant_override(&"separation", 2 if on else 1)
	# The rows down to Hiện ping và FPS fit above the fold. The last four and the account actions fit at the bottom.
	for path: String in ["Left/SoundTitle", "Left/StatsRow/DisplayTitle", "Right/TipsRow/KeysTitle", "Right/MinigameTitle"]:
		TouchUi.apply_min_height(_columns.get_node(path) as Control, on, 30.0)
	for slider: HSlider in _sliders.values():
		TouchUi.apply_min_height(slider, on, 52.0)
	for button: Button in [_fullscreen_on, _fullscreen_off, _touch_auto, _touch_on, _touch_off, _tips_on, _tips_off,
			_text_normal, _text_large, _chat_bubbles, _chat_presence, _expressions_reduced, _expressions_friends,
			_football_reduced, _football_full, _vibration_on, _vibration_off, _stats_on, _stats_off, %Defaults, %Privacy, %Linked, %Calibrate, _switch_room, _logout]:
		var upper_row := button in [_touch_auto, _touch_on, _touch_off, _tips_on, _tips_off]
		TouchUi.apply_min_height(button, on, 52.0 if upper_row else 50.0)
		button.mouse_filter = Control.MOUSE_FILTER_PASS if on else Control.MOUSE_FILTER_STOP
	for path: String in ["%LinkedBack", "%DiscordAction", "%DiscordCancel", "%JoinServer"]:
		var button := get_node(path) as Button
		TouchUi.apply_min_height(button, on)
		button.custom_minimum_size.x = TouchUi.DEFAULT_TOUCH_MIN_HEIGHT if on else 0.0
	_linked_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if on else ScrollContainer.SCROLL_MODE_DISABLED
	var right := _columns.get_node("Right")
	for i in 5:
		(right.get_node("Key%d" % i) as Control).visible = not on
	(%VibrationRow as Control).visible = on
	(right.get_node("TouchGuide") as Control).visible = on


## Reads the saved settings into the controls; `display_name` is the account's name. `online`: in a room, so Đổi
## phòng shows. `in_match`: alone over a match's pause (MENU-02) or over the login and room screens (MENU-03), where Đổi
## phòng, Đăng xuất, Đăng xuất mọi nơi and Xóa tài khoản do not show.
func open(local: LocalSettings, display_name: String, online: bool = false, in_match: bool = false) -> void:
	settings = local
	_opened = true
	_logout_armed = false
	_logout.text = LOGOUT
	_logout.visible = not in_match
	(_columns.get_node("Right/AccountRow") as Control).visible = not in_match
	(_columns.get_node("Right/AccountActions") as Control).visible = not in_match
	(%EverywhereRow as Control).visible = online and not in_match
	_switch_room.visible = online and not in_match
	_delete.visible = online and not in_match
	show_privacy(false)
	_scroll.scroll_vertical = 0
	for bus: StringName in _sliders:
		_sliders[bus].value = int(settings.value(SECTION, BUSES[bus], DEFAULT_VOLUMES[bus]))
		_percents[bus].text = PERCENT_FORMAT % int(_sliders[bus].value)
	_volumes_dirty = false
	var fullscreen := bool(settings.value(SECTION, "fullscreen", false))
	var page := MobilePlatform.web_screen()
	if page != null:
		# A phone's page enters fullscreen by itself and the player may leave it with Back: show what is true now.
		fullscreen = bool(page.isFullscreen())
	_fullscreen_on.set_pressed_no_signal(fullscreen)
	_fullscreen_off.set_pressed_no_signal(not fullscreen)
	var touch_mode := TouchSettings.mode_of(settings)
	_touch_auto.set_pressed_no_signal(touch_mode == TouchSettings.Mode.AUTO)
	_touch_on.set_pressed_no_signal(touch_mode == TouchSettings.Mode.ON)
	_touch_off.set_pressed_no_signal(touch_mode == TouchSettings.Mode.OFF)
	var large := bool(settings.value(SECTION, CHAT_LARGE, false))
	_text_normal.set_pressed_no_signal(not large)
	_text_large.set_pressed_no_signal(large)
	_chat_bubbles.set_pressed_no_signal(bool(settings.value(SECTION, CHAT_BUBBLES, true)))
	_chat_presence.set_pressed_no_signal(bool(settings.value(SECTION, CHAT_PRESENCE, true)))
	_expressions_reduced.set_pressed_no_signal(bool(settings.value(SECTION, EXPRESSIONS_REDUCED, false)))
	_expressions_friends.set_pressed_no_signal(bool(settings.value(SECTION, EXPRESSIONS_FRIENDS, false)))
	var reduced := bool(settings.value(SECTION, FOOTBALL_REDUCED, false))
	_football_reduced.set_pressed_no_signal(reduced)
	_football_full.set_pressed_no_signal(not reduced)
	_vibration_on.set_pressed_no_signal(vibrates(settings))
	_vibration_off.set_pressed_no_signal(not vibrates(settings))
	_tips_on.set_pressed_no_signal(shows_tips(settings))
	_tips_off.set_pressed_no_signal(not shows_tips(settings))
	_stats_on.set_pressed_no_signal(shows_net_stats(settings))
	_stats_off.set_pressed_no_signal(not shows_net_stats(settings))
	(%Offset as Label).text = OFFSET_FORMAT % settings.piano_offset_ms()
	(%Account as Label).text = display_name
	(%Status as Label).text = ""


static func shows_tips(from: LocalSettings) -> bool:
	return bool(from.value(SECTION, TIPS, true))


static func shows_net_stats(from: LocalSettings) -> bool:
	return bool(from.value(SECTION, NET_STATS, false))


func focus_default() -> void:
	_sliders[&"Music"].grab_focus()


## Picking Cài đặt again leaves the subpage without reloading the current settings.
func return_to_main() -> void:
	if _privacy.visible:
		show_privacy(false)
	elif _linked.visible:
		show_linked(false)
	else:
		return
	focus_default()
	_scroll.scroll_vertical = 0


## A toggle refreshes only the affected controls. Restoring defaults applies all groups together.
func save(changed: Button = null) -> void:
	var touch_mode := TouchSettings.Mode.AUTO
	if _touch_on.button_pressed:
		touch_mode = TouchSettings.Mode.ON
	elif _touch_off.button_pressed:
		touch_mode = TouchSettings.Mode.OFF
	_store({
		"fullscreen": _fullscreen_on.button_pressed,
		TouchSettings.KEY: TouchSettings.MODE_NAMES[touch_mode],
		CHAT_LARGE: _text_large.button_pressed,
		CHAT_BUBBLES: _chat_bubbles.button_pressed,
		CHAT_PRESENCE: _chat_presence.button_pressed,
		EXPRESSIONS_REDUCED: _expressions_reduced.button_pressed,
		EXPRESSIONS_FRIENDS: _expressions_friends.button_pressed,
		FOOTBALL_REDUCED: _football_reduced.button_pressed,
		VIBRATION: _vibration_on.button_pressed,
		TIPS: _tips_on.button_pressed,
		NET_STATS: _stats_on.button_pressed,
	})
	if changed == null or changed in [_fullscreen_on, _fullscreen_off]:
		apply_fullscreen(_fullscreen_on.button_pressed)
	if changed == null or changed in [_touch_auto, _touch_on, _touch_off]:
		touch_mode_changed.emit()
	if changed == null or changed in [_text_normal, _text_large, _chat_bubbles, _chat_presence, _expressions_reduced, _expressions_friends]:
		UiTextSize.large = _text_large.button_pressed
		chat_settings_changed.emit()
	if changed == null or changed in [_stats_on, _stats_off]:
		net_stats_changed.emit()


func restore_defaults() -> void:
	for bus: StringName in _sliders:
		_sliders[bus].value = DEFAULT_VOLUMES[bus]
	# Without signals a button group does not let go of the other button: set each one.
	for pair: Array in [[_fullscreen_off, true], [_fullscreen_on, false], [_touch_auto, true], [_touch_on, false],
			[_touch_off, false], [_text_normal, true], [_text_large, false], [_football_full, true], [_football_reduced, false],
			[_vibration_on, true], [_vibration_off, false], [_tips_on, true], [_tips_off, false],
			[_stats_on, false], [_stats_off, true]]:
		(pair[0] as Button).set_pressed_no_signal(pair[1])
	_chat_bubbles.set_pressed_no_signal(true)
	_chat_presence.set_pressed_no_signal(true)
	_expressions_reduced.set_pressed_no_signal(false)
	_expressions_friends.set_pressed_no_signal(false)
	save()


## Slider release and closing after a keyboard adjustment only need to save the volumes.
func _store(values: Dictionary) -> void:
	for bus: StringName in _sliders:
		values[BUSES[bus]] = int(_sliders[bus].value)
	var saved := settings.set_values(SECTION, values) == OK
	_volumes_dirty = not saved
	(%Status as Label).text = SAVED if saved else "Chưa lưu"


## The first press only asks again (as Xóa bạn and Chặn do); the second logs out.
func _on_logout_pressed() -> void:
	if not _logout_armed:
		_logout_armed = true
		_logout.text = LOGOUT_CONFIRM
		return
	_logout_armed = false
	_logout.text = LOGOUT
	logout_requested.emit()


## As Đăng xuất: the first press only asks again; the second ends every session of the account.
func _on_everywhere_pressed() -> void:
	if not _everywhere_armed:
		_everywhere_armed = true
		_everywhere.text = EVERYWHERE_CONFIRM
		return
	_everywhere_armed = false
	_everywhere.text = EVERYWHERE
	logout_everywhere_requested.emit()


## What the game keeps, in place of the settings (PD-100), or the settings again.
func show_privacy(on: bool) -> void:
	_delete_armed = false
	_delete.text = DELETE
	_everywhere_armed = false
	_everywhere.text = EVERYWHERE
	_linked.visible = false
	_columns.visible = not on
	_scroll.visible = not on
	_privacy.visible = on
	(%Status as Label).visible = not on
	if is_visible_in_tree():
		(%PrivacyBack if on else %Privacy).grab_focus()


## The linked accounts and the community (PD-105), in place of the settings, or the settings again.
func show_linked(on: bool) -> void:
	_privacy.visible = false
	_columns.visible = not on
	_scroll.visible = not on
	_linked.visible = on
	(%Status as Label).visible = not on
	if on:
		_linked_scroll.scroll_vertical = 0
	_disarm_unlink()
	if is_visible_in_tree():
		(_discord_action if on and not _discord_action.disabled else (%LinkedBack if on else %Linked)).grab_focus()


## The Discord row (DiscordLinkState.view()).
func show_discord(view: Dictionary) -> void:
	_discord_view = view
	(%DiscordState as Label).text = str(view.get("status", ""))
	var hint := %DiscordHint as Label
	hint.text = str(view.get("hint", ""))
	hint.visible = not hint.text.is_empty()
	_discord_cancel.visible = bool(view.get("cancel_visible", false))
	_discord_action.disabled = not bool(view.get("action_enabled", false))
	# Kết nối and Thử lại stand out; Mở lại trang Discord and Ngắt kết nối do not.
	_discord_action.theme_type_variation = &"OnlinePrimary" \
			if str(view.get("action", "")) == DiscordLinkState.ACTION_CONNECT else &"OnlineButton"
	_disarm_unlink()


func _on_discord_action() -> void:
	var action := str(_discord_view.get("action", ""))
	if action == DiscordLinkState.ACTION_UNLINK and not _unlink_armed:
		_unlink_armed = true
		_discord_action.text = UNLINK_CONFIRM
		return
	discord_action_requested.emit(action)


func _disarm_unlink() -> void:
	_unlink_armed = false
	_discord_action.text = str(_discord_view.get("action_text", DiscordLinkState.CONNECT))


func _on_delete_pressed() -> void:
	if not _delete_armed:
		_delete_armed = true
		_delete.text = DELETE_CONFIRM
		return
	show_privacy(false)
	account_deletion_requested.emit()


## Whether minigames may vibrate the phone (no settings yet: they may).
static func vibrates(local: LocalSettings) -> bool:
	return local == null or bool(local.value(SECTION, VIBRATION, true))


## Applies the saved settings when the game starts.
static func apply_saved(local: LocalSettings) -> void:
	UiTextSize.large = bool(local.value(SECTION, CHAT_LARGE, false))
	for bus: StringName in BUSES:
		apply_volume(bus, int(local.value(SECTION, BUSES[bus], DEFAULT_VOLUMES[bus])))
	# A browser grants fullscreen only inside a gesture: at the start the page asks by itself (web/shell.html).
	if bool(local.value(SECTION, "fullscreen", false)) and not OS.has_feature("web"):
		apply_fullscreen(true)


static func apply_volume(bus: StringName, percent: int) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_mute(index, percent <= 0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(percent, 1) / 100.0))


static func apply_fullscreen(on: bool) -> void:
	var page := MobilePlatform.web_screen()
	if page != null:
		# The player's choice also decides whether a phone's page enters fullscreen by itself next time.
		page.choose(on)
	elif DisplayServer.get_name() != "headless" and not MobilePlatform.is_android():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
