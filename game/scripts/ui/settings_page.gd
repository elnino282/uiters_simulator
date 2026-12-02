class_name SettingsPage
extends PanelContainer
## The menu's Cài đặt tab (G10, Figma 60:168, half scale). Âm thanh: Nhạc nền, Hiệu ứng, Đàn piano (the Music, SFX and
## Piano buses). Hiển thị: Toàn màn hình. Điều khiển: the keys. Minigame: the piano's latency with Hiệu chỉnh. Tài
## khoản: the player's name and Đăng xuất. Lưu keeps the values on this device (LocalSettings; PD-048: settings are
## the only thing the client saves), Khôi phục mặc định puts the defaults back. "Ánh sáng theo giờ thật" is shown locked
## ("Sắp có"). Chat (chat audit P1-8): Cỡ chữ chat (Thường, Lớn) for the chat box, and whether chat shows bubbles over
## heads and the "X đã vào phòng" lines; Lưu applies them at once (`chat_settings_changed`).

signal calibrate_requested
signal logout_requested
signal touch_mode_changed
signal chat_settings_changed

const SECTION := "settings"
const BUSES := {&"Music": "music", &"SFX": "sfx", &"Piano": "piano"}
const DEFAULT_VOLUME := 80
const PERCENT_FORMAT := "%d%%"
const OFFSET_FORMAT := "Độ trễ âm thanh: %+d ms"
const SOON := "Sắp có"
const SAVED := "Đã lưu"
## LocalSettings keys of the chat settings (SECTION), and their defaults: normal text, bubbles and join lines on.
const CHAT_LARGE := "chat_text_large"
const CHAT_BUBBLES := "chat_bubbles"
const CHAT_PRESENCE := "chat_presence"

var settings := LocalSettings.new()
var _touch_enabled: bool = false
var _touch_guide: VBoxContainer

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


func _ready() -> void:
	var group := ButtonGroup.new()
	_fullscreen_on.button_group = group
	_fullscreen_off.button_group = group
	var text_group := ButtonGroup.new()
	_text_normal.button_group = text_group
	_text_large.button_group = text_group
	var touch_group := ButtonGroup.new()
	for btn: Button in [_touch_auto, _touch_on, _touch_off]:
		btn.button_group = touch_group
	for bus: StringName in _sliders:
		_sliders[bus].value_changed.connect(func(percent: float) -> void:
			_percents[bus].text = PERCENT_FORMAT % int(percent)
			apply_volume(bus, int(percent)))
	(%Save as Button).pressed.connect(save)
	(%Defaults as Button).pressed.connect(restore_defaults)
	(%Calibrate as Button).pressed.connect(calibrate_requested.emit)
	(%Logout as Button).pressed.connect(logout_requested.emit)
	for locked: Button in [%LightOn, %LightOff]:
		locked.disabled = true
		locked.tooltip_text = SOON
	_build_touch_guide()


## Swaps the PC key legend for the touch controls summary when touch is enabled (Figma A17).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	var right := get_node_or_null("Columns/Right")
	if right == null:
		return
	for i in 5:
		var row := right.get_node_or_null("Key%d" % i) as Control
		if row != null:
			row.visible = not on
	if _touch_guide != null:
		_touch_guide.visible = on


func _build_touch_guide() -> void:
	var right := get_node_or_null("Columns/Right")
	var keys_title := get_node_or_null("Columns/Right/KeysTitle")
	if right == null or keys_title == null:
		return
	_touch_guide = VBoxContainer.new()
	_touch_guide.name = "TouchGuide"
	_touch_guide.visible = false
	_touch_guide.add_theme_constant_override(&"separation", 2)
	for line_text: String in [
		"Tự động: bật khi chạm hoặc trên điện thoại.",
		"• Trái: cần gạt di chuyển 8 hướng",
		"• Phải: Chat, Bản đồ, Menu, Tương tác [E]",
	]:
		var lbl := Label.new()
		lbl.text = line_text
		lbl.theme_type_variation = &"OnlineMeta"
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_touch_guide.add_child(lbl)
	right.add_child(_touch_guide)
	right.move_child(_touch_guide, keys_title.get_index() + 1)


## Reads the saved settings into the controls; `display_name` is the account's name.
func open(local: LocalSettings, display_name: String) -> void:
	settings = local
	for bus: StringName in _sliders:
		_sliders[bus].value = int(settings.value(SECTION, BUSES[bus], DEFAULT_VOLUME))
		_percents[bus].text = PERCENT_FORMAT % int(_sliders[bus].value)
	var fullscreen := bool(settings.value(SECTION, "fullscreen", false))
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
	(%Offset as Label).text = OFFSET_FORMAT % settings.piano_offset_ms()
	(%Account as Label).text = display_name
	(%Status as Label).text = ""


func focus_default() -> void:
	(%Save as Button).grab_focus()


func save() -> void:
	for bus: StringName in _sliders:
		settings.set_value(SECTION, BUSES[bus], int(_sliders[bus].value))
	settings.set_value(SECTION, "fullscreen", _fullscreen_on.button_pressed)
	apply_fullscreen(_fullscreen_on.button_pressed)
	var touch_mode := TouchSettings.Mode.AUTO
	if _touch_on.button_pressed:
		touch_mode = TouchSettings.Mode.ON
	elif _touch_off.button_pressed:
		touch_mode = TouchSettings.Mode.OFF
	TouchSettings.set_mode(settings, touch_mode)
	settings.set_value(SECTION, CHAT_LARGE, _text_large.button_pressed)
	settings.set_value(SECTION, CHAT_BUBBLES, _chat_bubbles.button_pressed)
	settings.set_value(SECTION, CHAT_PRESENCE, _chat_presence.button_pressed)
	touch_mode_changed.emit()
	chat_settings_changed.emit()
	(%Status as Label).text = SAVED


func restore_defaults() -> void:
	for bus: StringName in _sliders:
		_sliders[bus].value = DEFAULT_VOLUME
	_fullscreen_off.button_pressed = true
	_touch_auto.button_pressed = true
	_text_normal.button_pressed = true
	_chat_bubbles.button_pressed = true
	_chat_presence.button_pressed = true


## Applies the saved settings when the game starts.
static func apply_saved(local: LocalSettings) -> void:
	for bus: StringName in BUSES:
		apply_volume(bus, int(local.value(SECTION, BUSES[bus], DEFAULT_VOLUME)))
	if bool(local.value(SECTION, "fullscreen", false)):
		apply_fullscreen(true)


static func apply_volume(bus: StringName, percent: int) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_mute(index, percent <= 0)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(percent, 1) / 100.0))


static func apply_fullscreen(on: bool) -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
