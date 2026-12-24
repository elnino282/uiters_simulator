class_name NetStats
extends PanelContainer
## The small line "Ping 45 ms · 60 FPS" at the bottom centre, between the joystick and the action buttons, when
## Cài đặt > "Hiện ping và FPS" is on (off by default). It takes no touch. Offline there is only the frame rate.
## ShellHudWiring says when the place is free (set_free).

const BOTH := "Ping %d ms · %d FPS"
const FPS_ONLY := "%d FPS"
const UPDATE_SECONDS := 0.5

## Milliseconds, -1 when not known (NetClient.ping_ms); the shell sets it.
var ping: Callable = func() -> int: return -1
var enabled := false:
	set(value):
		enabled = value
		_refresh()
var _free := false
var _since := 0.0

@onready var _text: Label = %Text


func _ready() -> void:
	_refresh()


func _process(delta: float) -> void:
	_since += delta
	if _since >= UPDATE_SECONDS:
		_since = 0.0
		_show_numbers()


## Whether the bottom of the screen is the campus HUD's now (no dialogue, menu or minigame over it).
func set_free(free: bool) -> void:
	_free = free
	_refresh()


func _refresh() -> void:
	visible = enabled and _free
	set_process(visible)
	if visible and is_node_ready():
		_show_numbers()


func _show_numbers() -> void:
	var fps := int(Engine.get_frames_per_second())
	var ms := int(ping.call())
	_text.text = BOTH % [ms, fps] if ms >= 0 else FPS_ONLY % fps
