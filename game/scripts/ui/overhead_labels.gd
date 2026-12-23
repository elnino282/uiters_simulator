class_name OverheadLabels
extends Node2D
## The name tag, the title over it and the chat bubbles above a character's head (G2c, Figma 57:76 "Tên", "Bong bóng chat"). Place it at the
## top of the sprite: the tag sits GAP px above that point, centred, and the bubble GAP px above the tag (or above the
## head when there is no tag). A bubble shows at most BUBBLE_MAX_LINES lines, with a small tail pointing at the head.
## A new message pushes the previous one up, its text in the secondary colour (two at most; no alpha, UI_STYLE.md
## section 1); each hides after its time, longer for longer lines.
## BubbleArranger may lift the bubbles clear of other characters' (the tail then runs down to the head) or fold them
## to "…" in a crowd, raise the name above a nearer character's (set_name_lift) and hide it in a crowd of name tags
## (set_name_hidden). clap() shows the clapping hands between the name and the bubble for CLAP_SECONDS. Presentation only; it draws above the world (z_index) and takes no input.

const GAP := 2.0
const BUBBLE_MAX_WIDTH := 160.0
const BUBBLE_MAX_LINES := 2
## A bubble's time: BUBBLE_BASE + BUBBLE_PER_CHAR per character, between BUBBLE_MIN and BUBBLE_MAX seconds.
const BUBBLE_BASE := 2.5
const BUBBLE_PER_CHAR := 0.06
const BUBBLE_MIN := 3.0
const BUBBLE_MAX := 8.0
## Shown instead of the text when the bubble is folded in a crowd.
const COLLAPSED_TEXT := "…"
## The school-year badges before the name (G12b): index 1 to 4 the years, 5 graduated.
const BADGES: Array[Texture2D] = [null, preload("res://assets/ui/progression/badge_year_1.png"),
		preload("res://assets/ui/progression/badge_year_2.png"), preload("res://assets/ui/progression/badge_year_3.png"),
		preload("res://assets/ui/progression/badge_year_4.png"), preload("res://assets/ui/progression/badge_year_grad.png")]
## How long the clapping hands show, and how long each of their two frames.
const CLAP_SECONDS := 2.0
const CLAP_BEAT := 0.16
## Between the badge and the name tag.
const BADGE_GAP := 2.0

## Seconds every bubble shows; 0 times each one by its length (BUBBLE_BASE…).
@export var bubble_seconds: float = 0.0

var _bubble_left: float = 0.0
var _older_left: float = 0.0
var _clap_left: float = 0.0
## Counts every line said, by anyone: a later one has a higher number.
static var _said_count: int = 0
var _said_order: int = 0
## A previous message is up (the label hides while the bubbles are folded).
var _older_shown: bool = false
var _year: int = 0
## The newest message (the label may show COLLAPSED_TEXT instead).
var _text: String = ""
var _lift: float = 0.0
var _collapsed: bool = false
## The name, badge and title are hidden in a crowd (BubbleArranger); they keep their place.
var _name_hidden: bool = false
## The name is put away while the player stands by someone to talk to (GameplayRoot, PX-08), whatever the crowd does.
var _quiet: bool = false
## How far the name, and all that stands on it, is raised above its place (BubbleArranger).
var _name_lift: float = 0.0
## The stack of bubbles as it stands unlifted, local to this node: what BubbleArranger lays out.
var _stack_rect: Rect2 = Rect2()
## Where the tail meets the head (the bottom of the bubbles when they are not lifted).
var _anchor_y: float = 0.0
var _tail: Node2D

@onready var _tag: Label = $Tag
@onready var _title: Label = $Title
@onready var _bubble: Label = $Bubble
@onready var _older: Label = $Older
@onready var _badge: TextureRect = $Badge
@onready var _clap: Sprite2D = $Clap


## Keep labels on the window canvas even when the actor's draw subtree goes
## into PixelSurface. The server interpolates the world transform with the actor.
func _enter_tree() -> void:
	if get_canvas_layer_node() == null:
		RenderingServer.canvas_item_set_parent(get_canvas_item(), get_canvas())
		set_notify_transform(true)
		_sync_label()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_TRANSFORM_CHANGED, NOTIFICATION_VISIBILITY_CHANGED] and is_inside_tree() and is_transform_notification_enabled():
		_sync_label()


func _sync_label() -> void:
	RenderingServer.canvas_item_set_transform(get_canvas_item(), global_transform)
	RenderingServer.canvas_item_set_visible(get_canvas_item(), is_visible_in_tree())


func _ready() -> void:
	_bubble.hide()
	_older.hide()
	# The tail draws after the bubbles so it covers the bubble's bottom border where they meet.
	_tail = Node2D.new()
	_tail.name = "Tail"
	_tail.draw.connect(_draw_tail)
	add_child(_tail)
	set_process(false)
	_layout()


func set_display_name(text: String) -> void:
	_tag.text = text
	_layout()


## A line over the name; "" hides it. It shows only with a name. In the world it is a status only ("Đang đàn");
## a player's title shows on the cards and in the wardrobe preview, not over the head (owner, 2026-12-08).
func set_title(text: String) -> void:
	_title.text = text
	_layout()


func title() -> String:
	return _title.text


## The school-year badge before the name (G12b): 1 to 4, 5 graduated, 0 hides it. It shows only with a name.
func set_year(value: int) -> void:
	_year = value if value >= 0 and value < BADGES.size() else 0
	if is_node_ready():
		_badge.texture = BADGES[_year]
	_layout()


func year() -> int:
	return _year


func display_name() -> String:
	return _tag.text


## The name tag with its badge and title, local to this node (empty without a name), hidden or not: the [E] prompt
## stays above it.
func tag_rect() -> Rect2:
	if not is_node_ready() or _tag.text.is_empty() or _quiet:
		return Rect2()
	var rect := _tag.get_rect()
	if _year > 0:
		rect = rect.merge(_badge.get_rect())
	if not _title.text.is_empty():
		rect = rect.merge(_title.get_rect())
	return rect


## Hides the name, its badge and title (BubbleArranger, in a crowd of name tags); the bubbles keep their place.
func set_name_hidden(on: bool) -> void:
	if on != _name_hidden:
		_name_hidden = on
		_layout()


## Puts the name, its badge and title away beside someone to talk to; the bubbles keep their place.
func set_quiet(on: bool) -> void:
	if on != _quiet:
		_quiet = on
		_layout()


## Raises the name, its badge and title, and the bubbles on them, `pixels` above their place (BubbleArranger).
func set_name_lift(pixels: float) -> void:
	pixels = maxf(roundf(pixels), 0.0)
	if pixels != _name_lift:
		_name_lift = pixels
		_layout()


func name_lift() -> float:
	return _name_lift


## Whether the name shows over the head (it has one and neither a crowd nor a conversation hides it).
func name_shown() -> bool:
	return not _tag.text.is_empty() and not _name_hidden and not _quiet


## Shows `text` in a bubble, `scale` times its usual time; a bubble already showing moves up, the one above it goes.
func say(text: String, scale: float = 1.0) -> void:
	if _bubble.visible:
		_older.text = _text
		_older_shown = true
		_older_left = _bubble_left
	_text = text
	_said_count += 1
	_said_order = _said_count
	_bubble.show()
	_bubble_left = bubble_time(text) * scale
	set_process(true)
	_layout()


## Shows the clapping hands for CLAP_SECONDS.
func clap() -> void:
	_clap_left = CLAP_SECONDS
	_clap.show()
	set_process(true)
	_layout()


func is_clapping() -> bool:
	return _clap_left > 0.0


## When the newest line was said, as a number that grows with every line said by anyone.
func said_order() -> int:
	return _said_order


## The text of the newest bubble while it shows, else "".
func bubble_text() -> String:
	return _text if _bubble.visible else ""


## The text of the dimmed previous bubble while it shows, else "".
func older_text() -> String:
	return _older.text if _older_shown and _bubble.visible else ""


## How long a bubble with `text` shows.
func bubble_time(text: String) -> float:
	if bubble_seconds > 0.0:
		return bubble_seconds
	return clampf(BUBBLE_BASE + BUBBLE_PER_CHAR * text.length(), BUBBLE_MIN, BUBBLE_MAX)


func has_bubble() -> bool:
	return _bubble.visible


## The bubbles' stack in global coordinates as it stands unlifted and unfolded (empty without a bubble).
func bubble_rect() -> Rect2:
	if not _bubble.visible:
		return Rect2()
	return Rect2(global_position + _stack_rect.position, _stack_rect.size)


## The newest bubble as it is drawn now, in global coordinates (empty without a bubble).
func shown_bubble_rect() -> Rect2:
	return Rect2(global_position + _bubble.position, _bubble.size) if _bubble.visible else Rect2()


## Raises the bubbles `pixels` above their place (BubbleArranger); the tail runs down to the head.
func set_bubble_lift(pixels: float) -> void:
	pixels = maxf(roundf(pixels), 0.0)
	if pixels != _lift:
		_lift = pixels
		_layout()


func bubble_lift() -> float:
	return _lift


## Folds the bubbles to a small "…" (BubbleArranger, when a crowd leaves no room); the text comes back unfolded.
func set_collapsed(on: bool) -> void:
	if on != _collapsed:
		_collapsed = on
		_layout()


func is_collapsed() -> bool:
	return _collapsed


func _process(delta: float) -> void:
	var relayout := false
	if _clap_left > 0.0:
		_clap_left -= delta
		_clap.frame = int(maxf(_clap_left, 0.0) / CLAP_BEAT) % 2
		if _clap_left <= 0.0:
			_clap.hide()
			relayout = true
	_bubble_left -= delta
	_older_left -= delta
	if _older_shown and _older_left <= 0.0:
		_older_shown = false
		relayout = true
	if _bubble.visible and _bubble_left <= 0.0:
		_bubble.hide()
		_older_shown = false
		_text = ""
		relayout = true
	set_process(_bubble.visible or _clap_left > 0.0)
	if relayout:
		_layout()


func _layout() -> void:
	if not is_node_ready():
		return
	var top := -GAP - _name_lift
	var named := not _tag.text.is_empty()
	_tag.visible = name_shown()
	if named:
		_tag.reset_size()
		_tag.size.x = _even(_tag.size.x)
		_tag.position = Vector2(-_tag.size.x / 2.0, top - _tag.size.y)
		top = _tag.position.y - GAP
	var badged := named and _year > 0
	_badge.visible = badged and name_shown()
	if badged:
		# The badge and the tag are centred together; the badge sits level with the tag's middle.
		var badge_w := _badge.texture.get_width()
		_tag.position.x += floorf((badge_w + BADGE_GAP) / 2.0)
		_badge.size = Vector2(badge_w, _badge.texture.get_height())
		_badge.position = Vector2(_tag.position.x - BADGE_GAP - badge_w,
				_tag.position.y + floorf((_tag.size.y - _badge.size.y) / 2.0))
	var titled := named and not _title.text.is_empty()
	_title.visible = titled and name_shown()
	if titled:
		_title.reset_size()
		_title.size.x = _even(_title.size.x)
		# No gap: the title sits on the name like a ribbon.
		_title.position = Vector2(-_title.size.x / 2.0, _tag.position.y - _title.size.y)
		top = _title.position.y - GAP
	if _clap.visible:
		var height := _clap.texture.get_height()
		_clap.position = Vector2(0.0, top - height / 2.0)
		top -= height + GAP
	_anchor_y = top
	_stack_rect = Rect2()
	if _bubble.visible:
		# Measure with the real text so a folded bubble keeps its place in the arranger's layout.
		var full := _fit(_bubble, _text)
		var older_size := _fit(_older, _older.text) if _older_shown else Vector2.ZERO
		var height := full.y + (GAP + older_size.y if _older_shown else 0.0)
		var width := maxf(full.x, older_size.x)
		_stack_rect = Rect2(-width / 2.0, top - height, width, height)
		if _collapsed:
			_fit(_bubble, COLLAPSED_TEXT)
		_bubble.position = Vector2(-_bubble.size.x / 2.0, top - _lift - _bubble.size.y)
	_older.visible = _bubble.visible and _older_shown and not _collapsed
	if _older.visible:
		_older.position = Vector2(-_older.size.x / 2.0, _bubble.position.y - GAP - _older.size.y)
	if _tail != null:
		_tail.queue_redraw()


## Sizes `label` to `text`: one line up to BUBBLE_MAX_WIDTH, then wrapped. Returns its size.
func _fit(label: Label, text: String) -> Vector2:
	label.text = text
	var style := label.get_theme_stylebox(&"normal")
	var font_size := label.get_theme_font_size(&"font_size")
	var natural := label.get_theme_font(&"font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x \
			+ style.get_minimum_size().x
	label.autowrap_mode = TextServer.AUTOWRAP_OFF if natural <= BUBBLE_MAX_WIDTH else TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = minf(_even(natural), BUBBLE_MAX_WIDTH)
	label.size = Vector2(label.custom_minimum_size.x, 0)
	label.reset_size()
	return label.size


## A 3×2 pixel tail under the newest bubble, in the bubble's colours, filling the GAP above the tag; while lifted,
## a 1 px line runs on down to the head.
func _draw_tail() -> void:
	if not _bubble.visible:
		return
	var style := _bubble.get_theme_stylebox(&"normal") as StyleBoxFlat
	if style == null:
		return
	var fill := style.bg_color
	var line := style.border_color
	var y := _bubble.position.y + _bubble.size.y
	# Open the bubble's bottom border where the tail joins it.
	_tail.draw_rect(Rect2(0, y - 1, 1, 1), fill)
	_tail.draw_rect(Rect2(-1, y, 1, 1), line)
	_tail.draw_rect(Rect2(0, y, 1, 1), fill)
	_tail.draw_rect(Rect2(1, y, 1, 1), line)
	_tail.draw_rect(Rect2(0, y + 1, 1, 1), line)
	if y + 2.0 < _anchor_y:
		_tail.draw_rect(Rect2(0, y + 2, 1, _anchor_y - y - 2.0), line)


## Centred widths stay even so the labels sit on whole pixels.
static func _even(width: float) -> float:
	return ceilf(width / 2.0) * 2.0
