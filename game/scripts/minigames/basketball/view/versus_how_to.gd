class_name VersusHowTo
extends Control
## 15 · Hướng dẫn điều khiển (G8; v2 G8R, Figma 109:522, half scale): the six actions of a side-view match and their
## keys on PC (Chạy, Nhảy, Ném | Cướp, Lướt, Siêu ném): what each button does, no tips (owner, 2026-12-08), and under
## them the game's rules in a line or two, on a paper that is as tall as its rows. It is read from the match's menu or
## its pause; no match waits for it (PX-12). The page shows the controls of this device only: the PC keys, or on a touch
## screen the touch buttons (Figma A20/A22); a game without touch controls (`android_enabled` false) says so instead.
## Esc (or Quay lại) goes back. A view only.

signal back_requested

enum LayoutKind { BASKETBALL, FOOTBALL, BADMINTON, POOL, FIVES }

const INK := Color("222034")
const COURT_GREEN := Color("527a49")
const BTN_FACE := Color("dfbf8a")
const SUPER_RED := Color("c46c56")

## Which control layout diagram MiniLayout draws on touch screens.
@export var layout_kind: LayoutKind = LayoutKind.BASKETBALL
## The game has touch controls; false: a touch screen gets %TouchSoon instead of the controls.
@export var android_enabled: bool = true

@onready var _pc_columns: Control = $Panel/Rows/Columns
@onready var _android_columns: Control = %AndroidColumns
@onready var _touch_soon: Control = %TouchSoon
var _touch_enabled: bool = false
var _mini_layout: Control


func _ready() -> void:
	(%Back as Button).pressed.connect(back_requested.emit)
	(_android_columns.get_node("Right/Stance") as Label).visible = layout_kind == LayoutKind.BASKETBALL
	_build_android_diagram()
	_show_scheme(_touch_enabled)


## Adapts the Back button and shows this device's controls: the touch ones on a touch screen (Figma A20/A22).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	TouchUi.apply_back_panel(get_node_or_null("BackPanel") as Control, get_node_or_null("BackPanel/Row/EscKey") as Control,
			get_node_or_null("BackPanel/Row/BackLabel") as Label, on)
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
	note.text = "Chạm thẳng vào bàn, thanh lực và bi xoáy." if layout_kind == LayoutKind.POOL else "Đa chạm: giữ nhiều nút cùng lúc."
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
	var pause := Rect2(r.size.x - 18, 4, 14, 14)
	_mini_box(_mini_layout, pause, BTN_FACE)
	_mini_layout.draw_rect(Rect2(pause.position + Vector2(4, 4), Vector2(2, 6)), INK)
	_mini_layout.draw_rect(Rect2(pause.position + Vector2(8, 4), Vector2(2, 6)), INK)
	if layout_kind == LayoutKind.POOL:
		# Spin and the two turns sit below pause.
		_mini_box(_mini_layout, Rect2(26, 22, r.size.x - 52, r.size.y - 44), INK)
		_mini_box(_mini_layout, Rect2(6, 14, 12, r.size.y - 28), BTN_FACE)
		_mini_box(_mini_layout, Rect2(r.size.x - 18, 22, 14, 14), SUPER_RED)
		_mini_box(_mini_layout, Rect2(r.size.x - 18, 40, 14, 14), BTN_FACE)
		_mini_box(_mini_layout, Rect2(r.size.x - 18, 58, 14, 14), BTN_FACE)
		return
	if layout_kind == LayoutKind.FIVES:
		var font := _mini_layout.get_theme_default_font()
		var stick := Vector2(19, r.size.y - 21)
		_mini_layout.draw_circle(stick, 16, INK)
		_mini_layout.draw_circle(stick, 15, BTN_FACE)
		_mini_layout.draw_circle(stick, 7, INK)
		var x := r.size.x - 129.0
		for title: String in ["Đổi", "Chạy", "Chuyền", "Sút"]:
			var width := 42.0 if title == "Chuyền" else 29.0 if title == "Chạy" else 24.0
			var box := Rect2(x, r.size.y - 26, width, 21)
			_mini_box(_mini_layout, box, SUPER_RED if title == "Sút" else BTN_FACE)
			_mini_layout.draw_string(font, box.position + Vector2(0, 14), title, HORIZONTAL_ALIGNMENT_CENTER, width, 10, INK)
			x += width + 2.0
		return
	# Jump above the left and right direction buttons.
	_mini_box(_mini_layout, Rect2(4, r.size.y - 20, 14, 14), BTN_FACE)
	_mini_box(_mini_layout, Rect2(27, r.size.y - 20, 14, 14), BTN_FACE)
	_mini_box(_mini_layout, Rect2(15, r.size.y - 37, 14, 14), BTN_FACE)
	match layout_kind:
		LayoutKind.BADMINTON:
			# Trượt beside the larger Đánh button.
			_mini_box(_mini_layout, Rect2(r.size.x - 40, r.size.y - 24, 12, 12), BTN_FACE)
			_mini_box(_mini_layout, Rect2(r.size.x - 24, r.size.y - 24, 20, 20), SUPER_RED)
		LayoutKind.FOOTBALL:
			_mini_box(_mini_layout, Rect2(r.size.x - 24, r.size.y - 24, 20, 20), SUPER_RED)
			_mini_box(_mini_layout, Rect2(r.size.x - 46, r.size.y - 36, 18, 18), BTN_FACE)
		_:
			_mini_box(_mini_layout, Rect2(r.size.x - 25, r.size.y - 25, 21, 21), SUPER_RED)
			_mini_box(_mini_layout, Rect2(r.size.x - 50, r.size.y - 32, 12, 12), BTN_FACE)
			_mini_box(_mini_layout, Rect2(r.size.x - 36, r.size.y - 42, 13, 13), BTN_FACE)
			_mini_box(_mini_layout, Rect2(r.size.x - 17, r.size.y - 45, 13, 13), BTN_FACE)


static func _mini_box(canvas: Control, rect: Rect2, fill: Color) -> void:
	canvas.draw_rect(rect, INK)
	canvas.draw_rect(rect.grow(-1), fill)


func _show_scheme(touch: bool) -> void:
	var use_android := touch and android_enabled
	_pc_columns.visible = not touch
	_android_columns.visible = use_android
	_touch_soon.visible = touch and not android_enabled


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and not event.is_echo() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
