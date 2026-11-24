class_name SettingsPage
extends PanelContainer
## The menu's Cài đặt tab (G10, Figma 60:168, half scale). Âm thanh: Nhạc nền, Hiệu ứng, Đàn piano (the Music, SFX and
## Piano buses). Hiển thị: Toàn màn hình. Điều khiển: the keys. Minigame: the piano's latency with Hiệu chỉnh. Tài
## khoản: the player's name and Đăng xuất. Lưu keeps the values on this device (LocalSettings; PD-048: settings are
## the only thing the client saves), Khôi phục mặc định puts the defaults back. "Ánh sáng theo giờ thật" and "Cỡ chữ"
## are shown locked ("Sắp có"): the game has neither yet.

signal calibrate_requested
signal logout_requested
signal touch_mode_changed

const SECTION := "settings"
const BUSES := {&"Music": "music", &"SFX": "sfx", &"Piano": "piano"}
const DEFAULT_VOLUME := 80
const PERCENT_FORMAT := "%d%%"
const OFFSET_FORMAT := "Độ trễ âm thanh: %+d ms"
const SOON := "Sắp có"
const SAVED := "Đã lưu"

var settings := LocalSettings.new()

@onready var _sliders: Dictionary[StringName, HSlider] = {&"Music": %MusicSlider, &"SFX": %SfxSlider, &"Piano": %PianoSlider}
@onready var _percents: Dictionary[StringName, Label] = {&"Music": %MusicPercent, &"SFX": %SfxPercent, &"Piano": %PianoPercent}
@onready var _fullscreen_on: Button = %FullscreenOn
@onready var _fullscreen_off: Button = %FullscreenOff
@onready var _touch_auto: Button = %TouchAuto
@onready var _touch_on: Button = %TouchOn
@onready var _touch_off: Button = %TouchOff


func _ready() -> void:
	var group := ButtonGroup.new()
	_fullscreen_on.button_group = group
	_fullscreen_off.button_group = group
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
	for locked: Button in [%LightOn, %LightOff, %TextNormal, %TextLarge]:
		locked.disabled = true
		locked.tooltip_text = SOON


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
	touch_mode_changed.emit()
	(%Status as Label).text = SAVED


func restore_defaults() -> void:
	for bus: StringName in _sliders:
		_sliders[bus].value = DEFAULT_VOLUME
	_fullscreen_off.button_pressed = true
	_touch_auto.button_pressed = true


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
