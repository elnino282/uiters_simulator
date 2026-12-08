class_name VersusHowTo
extends Control
## 15 · Hướng dẫn điều khiển (G8; v2 G8R, Figma 109:522, half scale): the six actions of a side-view match and their
## keys on PC (Chạy, Nhảy, Ném | Cướp, Lướt, Siêu ném) and the six Mẹo chơi lines (118:296, with "Siêu ném không bị
## chặn" 120:178). Before
## a match "Đã hiểu, vào trận" starts it; opened from the pause it only goes back. The page shows the controls of this
## device only: the PC keys, or on a touch screen the touch buttons (Figma A20/A22) and the tips in their words; a game
## without touch controls (`android_enabled` false) says so instead and offers no way into a match it cannot be played
## in. Esc (or Quay lại) goes back. A view only.

signal start_requested
signal back_requested
## Học chơi (G8T-5, PD-065), shown with Đã hiểu, vào trận.
signal tutorial_requested

enum LayoutKind { BASKETBALL, FOOTBALL, BADMINTON }

const INK := Color("222034")
const COURT_GREEN := Color("527a49")
const BTN_FACE := Color("dfbf8a")
const SUPER_RED := Color("c46c56")

## Which control layout diagram MiniLayout draws on touch screens.
@export var layout_kind: LayoutKind = LayoutKind.BASKETBALL
## The game has touch controls; false: a touch screen gets %TouchSoon instead of the controls.
@export var android_enabled: bool = true
## The Mẹo chơi lines on a touch screen, in Tips order, naming the touch buttons; empty: the PC lines on both. A typed
## Array, not a PackedStringArray: the Godot 4.7.2 Web export drops PackedStringArray overrides (see VersusResult).
@export var touch_tips: Array[String] = []

@onready var _pc_columns: Control = $Panel/Rows/Columns
@onready var _android_columns: Control = %AndroidColumns
@onready var _touch_soon: Control = %TouchSoon
@onready var _panel: Control = $Panel
@onready var _panel_bottom: float = $Panel.offset_bottom
var _touch_enabled: bool = false
var _can_start: bool = true
var _mini_layout: Control
var _tip_labels: Array[Label] = []
var _pc_tips: Array[String] = []


func _ready() -> void:
	(%Start as Button).pressed.connect(start_requested.emit)
	(%Tutorial as Button).pressed.connect(tutorial_requested.emit)
	(%Back as Button).pressed.connect(back_requested.emit)
	for tip in $Panel/Rows/Tips.get_children():
		var text := tip.get_node_or_null("Text") as Label
		if text != null:
			_tip_labels.append(text)
			_pc_tips.append(text.text)
	_build_android_diagram()
	_show_scheme(_touch_enabled)


## Adapts the Back button, >= 44 px action buttons, and shows this device's controls: the touch ones on a touch screen (Figma A20/A22).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	TouchUi.apply_back_panel(get_node_or_null("BackPanel") as Control, get_node_or_null("BackPanel/Row/EscKey") as Control,
			get_node_or_null("BackPanel/Row/BackLabel") as Label, on)
	for path: String in ["%Start", "%Tutorial"]:
		TouchUi.apply_min_height(get_node_or_null(path) as Control, on)
	if is_node_ready():
		_show_scheme(on)


func _build_android_diagram() -> void:
	if _android_columns == null or _mini_layout != null:
		return
	var wrap := VBoxContainer.new()
	wrap.name = "DiagramWrap"
	wrap.theme_type_variation = &"UiVStackTight"
	_mini_layout = Control.new()
	_mini_layout.name = "MiniLayout"
	_mini_layout.custom_minimum_size = Vector2(170, 96)
	_mini_layout.draw.connect(_draw_mini_layout)
	wrap.add_child(_mini_layout)
	var note := Label.new()
	note.text = "Đa chạm: giữ nhiều nút cùng lúc."
	note.theme_type_variation = &"OnlineMeta"
	note.custom_minimum_size = Vector2(170, 0)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wrap.add_child(note)
	_android_columns.add_child(wrap)
	_android_columns.move_child(wrap, 0)
	for side_name: String in ["Left", "Right"]:
		var col := _android_columns.get_node_or_null(side_name)
		if col == null:
			continue
		for child in col.get_children():
			if child is Label:
				(child as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _draw_mini_layout() -> void:
	if _mini_layout == null:
		return
	var r := Rect2(Vector2.ZERO, _mini_layout.size)
	_mini_layout.draw_rect(r, INK)
	_mini_layout.draw_rect(r.grow(-1), COURT_GREEN)
	var font := _mini_layout.get_theme_default_font()
	var fsize := 16
	# Left directions
	_mini_box(_mini_layout, Rect2(4, r.size.y - 20, 14, 14), BTN_FACE)
	_mini_box(_mini_layout, Rect2(20, r.size.y - 20, 14, 14), BTN_FACE)
	match layout_kind:
		LayoutKind.BADMINTON:
			# Top-right II pause (leaves top-left level strip clear)
			_mini_box(_mini_layout, Rect2(r.size.x - 18, 4, 14, 14), BTN_FACE)
			# Bottom-right row: Trượt, Nhảy, Đánh (primary)
			_mini_box(_mini_layout, Rect2(r.size.x - 58, r.size.y - 20, 14, 14), BTN_FACE)
			_mini_box(_mini_layout, Rect2(r.size.x - 42, r.size.y - 20, 14, 14), BTN_FACE)
			_mini_box(_mini_layout, Rect2(r.size.x - 24, r.size.y - 24, 20, 20), SUPER_RED)
			_mini_layout.draw_string(font, Vector2(r.size.x - 16, 16), "II", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, INK)
		LayoutKind.FOOTBALL:
			_mini_box(_mini_layout, Rect2(4, 4, 14, 14), BTN_FACE)
			_mini_box(_mini_layout, Rect2(r.size.x - 24, r.size.y - 24, 20, 20), BTN_FACE)
			_mini_box(_mini_layout, Rect2(r.size.x - 42, r.size.y - 20, 14, 14), BTN_FACE)
			_mini_box(_mini_layout, Rect2(r.size.x - 42, r.size.y - 40, 14, 14), SUPER_RED)
			_mini_layout.draw_string(font, Vector2(6, 30), "II", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, INK)
		_:
			_mini_box(_mini_layout, Rect2(4, 4, 14, 14), BTN_FACE)
			_mini_box(_mini_layout, Rect2(12, r.size.y - 36, 14, 14), BTN_FACE)
			_mini_box(_mini_layout, Rect2(r.size.x - 24, r.size.y - 24, 20, 20), BTN_FACE)
			_mini_box(_mini_layout, Rect2(r.size.x - 42, r.size.y - 20, 14, 14), BTN_FACE)
			_mini_box(_mini_layout, Rect2(r.size.x - 22, r.size.y - 42, 14, 14), BTN_FACE)
			_mini_box(_mini_layout, Rect2(r.size.x - 60, r.size.y - 20, 14, 14), BTN_FACE)
			_mini_box(_mini_layout, Rect2(r.size.x - 42, r.size.y - 40, 14, 14), SUPER_RED)
			_mini_layout.draw_string(font, Vector2(6, 30), "II", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, INK)


static func _mini_box(canvas: Control, rect: Rect2, fill: Color) -> void:
	canvas.draw_rect(rect, INK)
	canvas.draw_rect(rect.grow(-1), fill)


func _show_scheme(touch: bool) -> void:
	var use_android := touch and android_enabled
	_pc_columns.visible = not touch
	_android_columns.visible = use_android
	_touch_soon.visible = touch and not android_enabled
	var tips := touch_tips if use_android and touch_tips.size() == _tip_labels.size() else _pc_tips
	for i in _tip_labels.size():
		_tip_labels[i].text = tips[i]
	_show_start()


## Đã hiểu, vào trận and Học chơi when the page may start a match that this device can play (owner, 2026-12-02).
func _show_start() -> void:
	var playable := not _touch_enabled or android_enabled
	(%Start as Button).visible = _can_start and playable
	if not playable:
		(%Tutorial as Button).hide()
	# Nothing to start: no button row, and the paper ends under the tips instead of leaving half of it empty.
	$Panel/Rows/Actions.visible = playable
	$Panel/Rows/Spacer.visible = playable
	if _panel == null:
		return
	_panel.offset_bottom = _panel_bottom
	if not playable:
		_shorten_panel.call_deferred()


## After the rows are sorted: a wrapping line that was hidden has no width before, and measures one word per line.
func _shorten_panel() -> void:
	if _touch_enabled and not android_enabled:
		_panel.size = Vector2(_panel.size.x, 0.0)


## `can_start` shows "Đã hiểu, vào trận" and Học chơi; false when the page is read during a match (only back). A
## touch screen in a game without touch controls never shows them.
func setup(can_start: bool) -> void:
	_can_start = can_start
	(%Tutorial as Button).visible = can_start
	_show_start()


## Keyboard focus on Đã hiểu, vào trận when it shows.
func focus_default() -> void:
	if (%Start as Button).visible:
		(%Start as Button).grab_focus()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
