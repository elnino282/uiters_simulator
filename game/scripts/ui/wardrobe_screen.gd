class_name WardrobeScreen
extends Control
## Thẻ SV & Tủ đồ, the first tab of the menu (G12c/G12d, PD-076; Figma 25 "Thẻ SV" 195:4218 and 26 "Tủ đồ" 195:4306,
## half scale). Two sub-tabs:
## - Thẻ SV: the shared StudentCard and the "Hồ sơ Uiter" strip (year badge, title and Đổi, the badges of the years),
##   then the ĐRL (total, the bar to the next year, the road of nine milestones) and Hôm nay (today's ĐRL against the
##   day's target, the week's check-ins).
## - Tủ đồ: the preview (×4, turns, the name tag as in the world, the year's bar), what is worn in seven slots (Mũ, Áo,
##   Quần, Balo, Cầm tay, Thẻ, Danh hiệu), and the store: a category row, "đã có x/y", a grid of six columns where items
##   not owned show greyed with a lock and their condition, worn items a tick, new ones a red dot, event items
##   "Giới hạn"; and the chosen item's details. Pressing an item wears it at once; closing the menu saves the look once
##   (`look_saved`). Q / E change the category, the arrows move, Enter wears. Hair, hair colour and skin stay as created.
## Only a view: the shell opens it with the player's data and the server's ĐRL state.

signal open_requested
signal look_saved(avatar_json: String)
signal closed
## Another tab of the menu was picked (G10): the shell closes this screen and opens that tab.
signal tab_requested(tab: int)

enum Page { CARD, WARDROBE }

const CARD_HINT := "ĐRL chỉ tăng, không bao giờ giảm · mỗi năm cần 200 ĐRL"
const WEAR_HINT := "Nhấn vào món để mặc ngay · đóng menu là tự lưu"
const KEYS_HINT := "Q / E đổi mục · Enter mặc"
const COUNT_FORMAT := "%s · đã có %d/%d"
const NEXT_YEAR_FORMAT := "Còn %d ĐRL lên %s"
const YEAR_FORMAT := "Năm %d"
const GRADUATED := "Tốt nghiệp"
const TODAY_FORMAT := "%d / %d ĐRL"
const WEEK_FORMAT := "%d/5 · +15 ĐRL"
const BAR_FORMAT := "%d / %d ĐRL"
const WORN_FORMAT := "Đang mặc: %s"
const NEXT := "Tiếp theo"
const EMPTY := "Trống"
const AUTO_TITLE := "Tự động"
const WEAR := "Mặc"
const TAKE_OFF := "Cởi"
const LIMITED := "Giới hạn"
const DAYS: Array[String] = ["T2", "T3", "T4", "T5", "T6", "T7", "CN"]
## Categories in order: (kind, label). Indices 0..6 keep G12d shortcuts; 7..9 add Kính, Kiểu tóc & Màu tóc (PD-078).
const CATEGORIES: Array = [
	[&"accessory", "Mũ"], [&"top", "Áo"], [&"bottom", "Quần"], [&"bag", "Balo"],
	[&"held", "Cầm tay"], [&"card", "Thẻ"], [&"title", "Danh hiệu"],
	[&"glasses", "Kính"], [&"hair_style", "Tóc"], [&"hair_colour", "Màu"],
]
## Kinds that may be empty (nothing worn): pressing a worn item takes it off.
const OPTIONAL: Array[StringName] = [&"accessory", &"glasses", &"bag", &"held"]
const TITLE_ICON := preload("res://assets/ui/wardrobe/icons_v02/icon_title_v02.png")
const SEEN_SECTION := "wardrobe"
const SEEN_KEY := "seen"
const PREVIEW_SCALE := 3
const COLUMNS := 6
const CELL := Vector2(34, 34)
## The palette of Figma's "UI gỗ" variables.
const PANEL := Color("eee5cf")
const SUB := Color("dfbf8a")
const WOOD := Color("674c3b")
const INK := Color("222034")
const TEXT := Color("3f3f55")
const MUTED := Color("987051")
const HIGHLIGHT := Color("e5ac69")
const KEY := Color("c46c56")
const DONE := Color("527a49")
const PROGRESS := Color("a4bb72")
const LOCKED := Color("c7c7b3")
const LOCKED_EDGE := Color("696a6a")
const LOCKED_TEXT := Color("9b9c91")
const BADGES := OverheadLabels.BADGES
const TICK := preload("res://assets/ui/progression/ui_tick.png")
const LOCK := preload("res://assets/ui/progression/ui_lock.png")
const NEW_DOT := preload("res://assets/ui/progression/ui_new_dot.png")
const BOLD := preload("res://assets/ui/font/be_vietnam_pro_bold.ttf")
const PAPERDOLL := preload("res://scenes/characters/paperdoll.tscn")
const OVERHEAD := preload("res://scenes/ui/overhead_labels.tscn")
const CARD_SCENE := preload("res://scenes/ui/student_card.tscn")
const MILESTONES: DrlMilestoneList = preload("res://data/progression/drl_milestones.tres")

@export var catalog: AvatarCatalog = preload("res://data/avatar/avatar_catalog.tres")
@export var majors: MajorList = preload("res://data/avatar/majors.tres")
## Where the "seen" items are kept (per device).
@export var settings_path: String = LocalSettings.DEFAULT_PATH

## The look being edited, and the one the screen opened with (saved on close when they differ).
var look := AvatarLook.new()
var page: Page = Page.CARD
var category: int = 1
## Every item the game knows (for names, sources and fun lines), and the IDs of the avatar options and title items
## the player owns.
var items: Array[ItemDefinition] = []
var _owned: Array[StringName] = []
var _opened_look := AvatarLook.new()
var _drl: Dictionary = {}
var _name := ""
var _major: StringName = &""
var _title_text := ""
var _turn: int = 0
var _selected: StringName = &""
## The category the grid shows (-1: none yet): its new items count as seen when the player leaves it.
var _shown: int = -1
var _seen: Array = []
var _touch_enabled := false
var _ui: Dictionary = {}

@onready var _tabs: TabBar = %Tabs
@onready var _body: Control = $MenuPanel


func _ready() -> void:
	hide()
	_tabs.current_tab = 0
	_tabs.tab_changed.connect(func(tab: int) -> void:
		if tab != 0:
			_tabs.set_block_signals(true)
			_tabs.current_tab = 0
			_tabs.set_block_signals(false)
			tab_requested.emit(tab))
	(%Close as Button).pressed.connect(close)
	_build()


## Adapts the close button and the tab bar for touch screens (Figma A13).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	TouchUi.apply_close_button(get_node_or_null("CloseHint") as Control, get_node_or_null("%Close") as Button, on)
	if _tabs != null:
		_tabs.custom_minimum_size.y = 40.0 if on else 0.0
		_tabs.offset_top = 12.0 if on else 23.0
		_tabs.offset_bottom = 52.0


func _input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed(&"toggle_bag") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()
	elif page == Page.WARDROBE and event.is_action_pressed(&"wardrobe_prev"):
		get_viewport().set_input_as_handled()
		show_category(posmod(category - 1, CATEGORIES.size()))
	elif page == Page.WARDROBE and event.is_action_pressed(&"wardrobe_next"):
		get_viewport().set_input_as_handled()
		show_category(posmod(category + 1, CATEGORIES.size()))


func _unhandled_input(event: InputEvent) -> void:
	if not visible and not event.is_echo() and event.is_action_pressed(&"toggle_bag"):
		get_viewport().set_input_as_handled()
		open_requested.emit()


## Opens the screen for a player: its look, name and major, whether it has the student card, and the items it owns.
func open(current: AvatarLook, display_name: String, major: StringName, _has_card: bool,
		owned_items: Array[ItemDefinition]) -> void:
	look = current.duplicate_look()
	_opened_look = current.duplicate_look()
	_name = display_name
	_major = major
	set_owned(owned_items)
	_seen = LocalSettings.new(settings_path).value(SEEN_SECTION, SEEN_KEY, [])
	_turn = 0
	show()
	show_page(page)
	_refresh()


## The items the player owns (their avatar options and title items become wearable here).
func set_owned(owned_items: Array[ItemDefinition]) -> void:
	_owned.clear()
	for item in owned_items:
		if not item.avatar_option.is_empty():
			_owned.append(item.avatar_option)
		if not item.title_text.is_empty():
			_owned.append(item.item_id)
		if not items.has(item):
			items.append(item)
	_tabs.set_tab_icon(0, NEW_DOT if has_new() else null)


## The server's ĐRL state (ServerDrl.state) and the title over the player's name.
func show_drl(state: Dictionary, title_text: String = "") -> void:
	_drl = state
	_title_text = title_text
	if visible:
		_refresh()


func close() -> void:
	if not visible:
		return
	if _shown >= 0:
		_mark_seen(_entries(CATEGORIES[_shown][0]))
	_shown = -1
	hide()
	_tabs.set_tab_icon(0, NEW_DOT if has_new() else null)
	if not look.equals(_opened_look):
		_opened_look = look.duplicate_look()
		look_saved.emit(look.to_json())
	closed.emit()


## A refused look (the server's word): the screen shows the look it opened with again.
func show_refusal(_text: String) -> void:
	look = _opened_look.duplicate_look()
	if visible:
		_refresh()


func show_page(which: Page) -> void:
	page = which
	(_ui.card_page as Control).visible = which == Page.CARD
	(_ui.wear_page as Control).visible = which == Page.WARDROBE
	(_ui.hint as Label).text = CARD_HINT if which == Page.CARD else WEAR_HINT
	(_ui.card_tab as Button).set_pressed_no_signal(which == Page.CARD)
	(_ui.wear_tab as Button).set_pressed_no_signal(which == Page.WARDROBE)
	if which == Page.WARDROBE:
		show_category(category)


func show_category(index: int) -> void:
	if _shown >= 0 and _shown != index:
		_mark_seen(_entries(CATEGORIES[_shown][0]))
	_shown = index
	category = index
	_selected = _worn(CATEGORIES[index][0])
	_refresh()


## Wears entry `id` of the shown category (or takes it off when it is worn and the slot may be empty). Items the
## player does not own do nothing but show their details.
func press(id: StringName) -> void:
	var kind: StringName = CATEGORIES[category][0]
	_selected = id
	var entry := _entry(kind, id)
	if entry.is_empty() or not bool(entry.owned):
		_refresh()
		return
	if kind == &"title":
		look.title = id
	elif _worn(kind) == id and OPTIONAL.has(kind):
		look.set_id(kind, &"")
	else:
		look.set_id(kind, &"" if kind == &"card" and id == &"student" else id)
	_refresh()


## What a slot wears now (the student card for an empty card, AUTO for the title).
func worn_name(kind: StringName) -> String:
	if kind == &"title":
		var entry := _entry(&"title", look.title)
		return str(entry.get("name", AUTO_TITLE))
	var option := catalog.find(kind, _worn(kind))
	return option.display_name if option != null else EMPTY


## The entries of a category: [{id, name, icon, owned, hint, item, limited, new}], owned first.
func entries(kind: StringName) -> Array[Dictionary]:
	return _entries(kind)


## Whether an owned item has not been seen yet (the red dot here and on the menu's tab).
func has_new() -> bool:
	_seen = LocalSettings.new(settings_path).value(SEEN_SECTION, SEEN_KEY, [])
	for pair: Array in CATEGORIES:
		for entry in _entries(pair[0]):
			if bool(entry.new):
				return true
	return false


func facing() -> StringName:
	return CharacterScreen.TURN_ORDER[_turn]


# --- model -------------------------------------------------------------------------------------------------------

func _worn(kind: StringName) -> StringName:
	if kind == &"title":
		return look.title
	var id := look.get_id(kind)
	return &"student" if kind == &"card" and id.is_empty() else id


func _item_for(option_id: StringName) -> ItemDefinition:
	for item in items:
		if item.avatar_option == option_id or item.item_id == option_id:
			return item
	return null


func _entries(kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kind == &"title":
		for pair: Array in [[TitleRules.AUTO, AUTO_TITLE], [TitleRules.DILIGENT, DailyRules.TITLE], [TitleRules.CHAMPION, "Thủ khoa"]]:
			out.append({"id": pair[0], "name": pair[1], "icon": TITLE_ICON, "owned": true, "hint": "", "item": null,
					"limited": false, "new": false})
		for item_id in MILESTONES.reward_order():
			var item := _find_item(item_id)
			if item != null and not item.title_text.is_empty():
				var owned := _owned.has(item.item_id)
				out.append({"id": item.item_id, "name": item.title_text, "icon": item.icon if item.icon != null else TITLE_ICON, "owned": owned,
						"hint": item.received_at, "item": item, "limited": false, "new": owned and not _seen.has(String(item.item_id))})
	else:
		for option in catalog.player_options(kind):
			var owned := not option.locked or _owned.has(option.id)
			var item := _item_for(option.id)
			var opt_icon: Texture2D = option.icon if option.icon != null else (item.icon if item != null else null)
			out.append({"id": option.id, "name": option.display_name, "icon": opt_icon,
					"swatch": option.swatch() if not option.ramp.is_empty() else Color.TRANSPARENT,
					"owned": owned, "hint": option.unlock_hint.trim_prefix("Khóa · "), "item": item,
					"limited": item != null and item.limited,
					"new": owned and option.locked and not _seen.has(String(option.id))})
	var sorted: Array[Dictionary] = out.filter(func(e: Dictionary) -> bool: return e.owned)
	sorted.append_array(out.filter(func(e: Dictionary) -> bool: return not e.owned))
	return sorted


func _entry(kind: StringName, id: StringName) -> Dictionary:
	for entry in _entries(kind):
		if entry.id == id:
			return entry
	return {}


func _find_item(item_id: StringName) -> ItemDefinition:
	for item in items:
		if item.item_id == item_id:
			return item
	var path := "res://data/items/%s.tres" % item_id
	return load(path) as ItemDefinition if ResourceLoader.exists(path) else null


func _category_index(target_kind: StringName) -> int:
	for i in CATEGORIES.size():
		if CATEGORIES[i][0] == target_kind:
			return i
	return 0


func _mark_seen(list: Array[Dictionary]) -> void:
	var changed := false
	for entry in list:
		if bool(entry.new):
			_seen.append(String(entry.id))
			changed = true
	if changed:
		LocalSettings.new(settings_path).set_value(SEEN_SECTION, SEEN_KEY, _seen)


# --- view --------------------------------------------------------------------------------------------------------

func _refresh() -> void:
	if not is_node_ready():
		return
	_refresh_card()
	_refresh_wear()


func _refresh_card() -> void:
	var drl := int(_drl.get("drl", 0))
	var badge := int(_drl.get("badge", 1))
	var card := _ui.card as StudentCard
	var intern := look.get_id(&"card") == &"intern"
	card.show_card({"name": _name, "major": majors.name_of(_major), "mssv": str(_drl.get("mssv", "")),
			"cohort": int(_drl.get("cohort", 0)), "intern": intern})
	card.show_look(look)
	(_ui.badge as TextureRect).texture = BADGES[clampi(badge, 1, 5)]
	(_ui.year as Label).text = GRADUATED if badge > DrlRules.MAX_YEAR else YEAR_FORMAT % badge
	(_ui.title as Label).text = _title_text if not _title_text.is_empty() else worn_name(&"title")
	for i in 5:
		var reached := badge > i
		var slot := _ui.badges[i] as TextureRect
		slot.texture = BADGES[i + 1] if reached else LOCK
		slot.modulate = Color.WHITE if reached else Color(1, 1, 1, 0.6)
	(_ui.drl_total as Label).text = str(drl)
	var next := int(_drl.get("next_year_at", DrlRules.next_year_at(drl)))
	(_ui.next_year as Label).text = "" if next < 0 else NEXT_YEAR_FORMAT % [next - drl,
			GRADUATED if next >= DrlRules.GRADUATION else YEAR_FORMAT % (next / DrlRules.PER_YEAR + 1)]
	_set_bar(_ui.year_bar, float(drl % DrlRules.PER_YEAR) / DrlRules.PER_YEAR if next >= 0 else 1.0)
	var next_step := MILESTONES.next_after(drl)
	for i in MILESTONES.milestones.size() - 1:
		var step := MILESTONES.milestones[i + 1]
		var row := _ui.road[i] as Dictionary
		var done := drl >= step.drl
		var is_next := step == next_step
		(row.state as Label).text = NEXT if is_next else ""
		(row.mark as TextureRect).texture = TICK if done else (null if is_next else LOCK)
		var colour := INK if done or is_next else LOCKED_TEXT
		for part: StringName in [&"drl", &"label"]:
			(row[part] as Label).add_theme_color_override(&"font_color", colour)
		(row.panel as PanelContainer).add_theme_stylebox_override(&"panel", _box(HIGHLIGHT if is_next else (SUB if i % 2 == 0 else PANEL), Color.TRANSPARENT, 0))
	var today := int(_drl.get("today_drl", 0))
	var cap := int(_drl.get("today_cap", DrlRules.DAY_TARGET))
	(_ui.today as Label).text = TODAY_FORMAT % [today, cap]
	_set_bar(_ui.today_bar, float(today) / maxf(cap, 1))
	var checked: Array = _drl.get("week_checkins", [])
	var weekday := posmod(DailyRules.day_of(int(Time.get_unix_time_from_system())) + 3, 7)
	for i in 7:
		var cell := _ui.days[i] as Label
		var on := checked.has(i) or checked.has(float(i))
		cell.add_theme_color_override(&"font_color", PANEL if on else INK)
		cell.add_theme_stylebox_override(&"normal", _box(DONE if on else PANEL, INK if i == weekday else WOOD, 2 if i == weekday else 1))
	(_ui.week as Label).text = WEEK_FORMAT % mini(checked.size(), 5)


func _refresh_wear() -> void:
	var doll := _ui.doll as Paperdoll
	doll.apply(look)
	doll.set_facing(facing())
	var tag := _ui.tag as OverheadLabels
	tag.set_display_name(_name)
	tag.set_year(int(_drl.get("badge", 1)))
	tag.set_title(_title_text if not _title_text.is_empty() else (worn_name(&"title") if look.title != TitleRules.AUTO else ""))
	(_ui.wearing as Label).text = WORN_FORMAT % worn_name(&"top")
	var drl := int(_drl.get("drl", 0))
	var badge := int(_drl.get("badge", 1))
	(_ui.wear_year as Label).text = GRADUATED if badge > DrlRules.MAX_YEAR else YEAR_FORMAT % badge
	var top := (badge if badge <= DrlRules.MAX_YEAR else DrlRules.MAX_YEAR) * DrlRules.PER_YEAR
	(_ui.wear_bar_text as Label).text = BAR_FORMAT % [drl, top]
	_set_bar(_ui.wear_bar, float(drl % DrlRules.PER_YEAR) / DrlRules.PER_YEAR if badge <= DrlRules.MAX_YEAR else 1.0)
	for i in CATEGORIES.size():
		var kind: StringName = CATEGORIES[i][0]
		var slot := _ui.slots[i] as Dictionary
		(slot.value as Label).text = worn_name(kind)
		var worn_entry := _entry(kind, _worn(kind))
		(slot.icon as TextureRect).texture = worn_entry.get("icon") if not worn_entry.is_empty() and (not OPTIONAL.has(kind) or not _worn(kind).is_empty()) else null
		(slot.button as Button).set_pressed_no_signal(i == category)
		(_ui.categories[i] as Button).set_pressed_no_signal(i == category)
	_build_grid()


func _build_grid() -> void:
	var kind: StringName = CATEGORIES[category][0]
	var list := _entries(kind)
	var owned := list.filter(func(e: Dictionary) -> bool: return e.owned).size()
	(_ui.count as Label).text = COUNT_FORMAT % [CATEGORIES[category][1], owned, list.size()]
	var grid := _ui.grid as GridContainer
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var worn := _worn(kind)
	for entry in list:
		var cell := Button.new()
		cell.name = "Item_" + String(entry.id)
		cell.custom_minimum_size = CELL
		cell.focus_mode = Control.FOCUS_ALL
		var is_worn: bool = entry.id == worn
		var fill := SUB if bool(entry.owned) else LOCKED
		var edge := INK if is_worn else (WOOD if bool(entry.owned) else LOCKED_EDGE)
		for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
			cell.add_theme_stylebox_override(state, _box(fill.lightened(0.1) if state == &"hover" else fill, HIGHLIGHT if state == &"focus" else edge, 2 if is_worn or state == &"focus" else 1))
		var icon := TextureRect.new()
		icon.texture = entry.icon
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not bool(entry.owned):
			icon.modulate = Color(0.55, 0.55, 0.55, 0.7)
		cell.add_child(icon)
		if entry.icon == null:
			var swatch: Color = entry.get("swatch", Color.TRANSPARENT)
			if swatch.a > 0.0:
				var rect := ColorRect.new()
				rect.color = swatch
				rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
				rect.position = Vector2(6, 6)
				rect.size = Vector2(CELL.x - 12, CELL.y - 12)
				cell.add_child(rect)
			else:
				var label := _label(str(entry.name).left(6), 7, INK if bool(entry.owned) else LOCKED_TEXT)
				label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				cell.add_child(label)
		if is_worn:
			cell.add_child(_corner(TICK, Vector2(CELL.x - 9, CELL.y - 9)))
		if bool(entry.new):
			cell.add_child(_corner(NEW_DOT, Vector2(1, 1)))
		if not bool(entry.owned):
			cell.add_child(_corner(LOCK, Vector2(CELL.x - 9, 2)))
			var hint := _label(str(entry.hint).trim_prefix("Mốc "), 6, LOCKED_EDGE)
			hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			hint.clip_text = true
			cell.add_child(hint)
			hint.position = Vector2(1, CELL.y - 9)
			hint.size = Vector2(CELL.x - 2, 8)
		if bool(entry.limited):
			var tag := _label(LIMITED, 6, PANEL)
			tag.add_theme_stylebox_override(&"normal", _box(KEY, Color.TRANSPARENT, 0))
			tag.position = Vector2(1, 1)
			cell.add_child(tag)
		cell.pressed.connect(press.bind(entry.id))
		cell.focus_entered.connect(func() -> void:
			_selected = entry.id
			_show_detail(kind))
		grid.add_child(cell)
	_show_detail(kind)


func _show_detail(kind: StringName) -> void:
	var entry := _entry(kind, _selected)
	if entry.is_empty():
		entry = _entry(kind, _worn(kind))
	var box := _ui.detail as Dictionary
	(box.icon as TextureRect).texture = entry.get("icon")
	(box.name as Label).text = str(entry.get("name", EMPTY))
	var item: ItemDefinition = entry.get("item")
	(box.source as Label).text = item.received_at if item != null else (str(entry.get("hint", "")) if not bool(entry.get("owned", true)) else "")
	(box.source as Label).visible = not (box.source as Label).text.is_empty()
	(box.line as Label).text = item.description if item != null else ""
	var button := box.button as Button
	var worn: bool = not entry.is_empty() and entry.id == _worn(kind)
	button.text = TAKE_OFF if worn and OPTIONAL.has(kind) else WEAR
	button.disabled = entry.is_empty() or not bool(entry.owned) or (worn and not OPTIONAL.has(kind))
	for connection in button.pressed.get_connections():
		button.pressed.disconnect(connection.callable)
	if not entry.is_empty():
		button.pressed.connect(press.bind(entry.id))


func _rotate(step: int) -> void:
	_turn = posmod(_turn + step, CharacterScreen.TURN_ORDER.size())
	(_ui.doll as Paperdoll).set_facing(facing())


func _set_bar(bar: Dictionary, share: float) -> void:
	bar.share = clampf(share, 0.0, 1.0)
	_fill_bar(bar)


func _fill_bar(bar: Dictionary) -> void:
	var back := bar.back as Control
	(bar.fill as Control).size = Vector2(roundf(maxf(back.size.x - 4, 0) * float(bar.get("share", 0.0))), maxf(back.size.y - 4, 0))


# --- building ----------------------------------------------------------------------------------------------------

func _build() -> void:
	for child in _body.get_children():
		child.queue_free()
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	_body.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 2)
	margin.add_child(rows)
	var head := HBoxContainer.new()
	rows.add_child(head)
	_ui.card_tab = _toggle("Thẻ SV", func() -> void: show_page(Page.CARD))
	_ui.card_tab.name = "CardTab"
	_ui.wear_tab = _toggle("Tủ đồ", func() -> void: show_page(Page.WARDROBE))
	_ui.wear_tab.name = "WardrobeTab"
	head.add_child(_ui.card_tab)
	head.add_child(_ui.wear_tab)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	_ui.hint = _label(CARD_HINT, 8, MUTED)
	_ui.hint.name = "Hint"
	head.add_child(_ui.hint)
	_ui.card_page = _build_card_page()
	_ui.wear_page = _build_wear_page()
	rows.add_child(_ui.card_page)
	rows.add_child(_ui.wear_page)


func _build_card_page() -> Control:
	var page_box := HBoxContainer.new()
	page_box.name = "CardPage"
	page_box.add_theme_constant_override(&"separation", 12)
	var left := VBoxContainer.new()
	left.add_theme_constant_override(&"separation", 6)
	left.custom_minimum_size.x = 250
	page_box.add_child(left)
	var card := CARD_SCENE.instantiate() as StudentCard
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(card)
	_ui.card = card
	var strip := PanelContainer.new()
	strip.name = "Profile"
	strip.add_theme_stylebox_override(&"panel", _box(SUB, INK, 1, 4))
	left.add_child(strip)
	var strip_rows := VBoxContainer.new()
	strip_rows.add_theme_constant_override(&"separation", 3)
	strip.add_child(strip_rows)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 4)
	strip_rows.add_child(line)
	_ui.badge = _texture(null, Vector2(14, 14))
	line.add_child(_ui.badge)
	_ui.year = _label("", 11, INK, true)
	line.add_child(_ui.year)
	line.add_child(_label("· Danh hiệu:", 8, MUTED))
	_ui.title = _label("", 10, INK, true)
	line.add_child(_ui.title)
	var change := Button.new()
	change.name = "ChangeTitle"
	change.text = "Đổi"
	change.add_theme_font_size_override(&"font_size", 8)
	change.pressed.connect(func() -> void:
		category = _category_index(&"title")
		show_page(Page.WARDROBE))
	line.add_child(change)
	var badges := HBoxContainer.new()
	badges.add_theme_constant_override(&"separation", 4)
	strip_rows.add_child(badges)
	badges.add_child(_label("Huy hiệu", 8, MUTED))
	_ui.badges = []
	for i in 5:
		var slot := _texture(null, Vector2(14, 14))
		_ui.badges.append(slot)
		badges.add_child(slot)
	var right := VBoxContainer.new()
	right.add_theme_constant_override(&"separation", 3)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_box.add_child(right)
	right.add_child(_label("Điểm rèn luyện", 13, INK, true))
	var total_line := HBoxContainer.new()
	right.add_child(total_line)
	_ui.drl_total = _label("0", 20, INK, true)
	_ui.drl_total.name = "DrlTotal"
	total_line.add_child(_ui.drl_total)
	total_line.add_child(_label("ĐRL", 10, INK, true))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	total_line.add_child(gap)
	_ui.next_year = _label("", 9, MUTED)
	total_line.add_child(_ui.next_year)
	_ui.year_bar = _bar(8)
	right.add_child(_ui.year_bar.back)
	var road := VBoxContainer.new()
	road.name = "Road"
	road.add_theme_constant_override(&"separation", 0)
	right.add_child(road)
	_ui.road = []
	for i in MILESTONES.milestones.size() - 1:
		var step := MILESTONES.milestones[i + 1]
		var panel := PanelContainer.new()
		panel.name = "Milestone%d" % step.drl
		road.add_child(panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 6)
		panel.add_child(row)
		var drl_label := _label(str(step.drl), 9, INK, true)
		drl_label.custom_minimum_size.x = 22
		row.add_child(drl_label)
		var label := _label(step.label, 8, INK)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		row.add_child(label)
		var state := _label("", 8, INK, true)
		row.add_child(state)
		var mark := _texture(null, Vector2(7, 7))
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(mark)
		_ui.road.append({"panel": panel, "drl": drl_label, "label": label, "state": state, "mark": mark})
	var today := PanelContainer.new()
	today.name = "Today"
	today.add_theme_stylebox_override(&"panel", _box(SUB, INK, 1, 4))
	right.add_child(today)
	var today_rows := VBoxContainer.new()
	today_rows.add_theme_constant_override(&"separation", 3)
	today.add_child(today_rows)
	var today_head := HBoxContainer.new()
	today_rows.add_child(today_head)
	var today_title := _label("Hôm nay", 10, INK, true)
	today_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	today_head.add_child(today_title)
	_ui.today = _label("", 9, INK, true)
	today_head.add_child(_ui.today)
	_ui.today_bar = _bar(6)
	today_rows.add_child(_ui.today_bar.back)
	var week := HBoxContainer.new()
	week.add_theme_constant_override(&"separation", 2)
	today_rows.add_child(week)
	week.add_child(_label("Điểm danh tuần", 8, MUTED))
	_ui.days = []
	for day in DAYS:
		var cell := _label(day, 7, INK, true)
		cell.custom_minimum_size = Vector2(15, 11)
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_ui.days.append(cell)
		week.add_child(cell)
	_ui.week = _label("", 8, INK, true)
	week.add_child(_ui.week)
	return page_box


func _build_wear_page() -> Control:
	var page_box := HBoxContainer.new()
	page_box.name = "WardrobePage"
	page_box.add_theme_constant_override(&"separation", 10)
	# Xem trước.
	var preview := VBoxContainer.new()
	preview.custom_minimum_size.x = 140
	preview.add_theme_constant_override(&"separation", 3)
	page_box.add_child(preview)
	preview.add_child(_label("Xem trước", 12, INK, true))
	var stage := PanelContainer.new()
	stage.custom_minimum_size = Vector2(140, 150)
	stage.add_theme_stylebox_override(&"panel", _box(SUB, INK, 1))
	stage.clip_contents = true
	preview.add_child(stage)
	var holder := Control.new()
	stage.add_child(holder)
	var doll := PAPERDOLL.instantiate() as Paperdoll
	doll.scale = Vector2.ONE * PREVIEW_SCALE
	doll.position = Vector2(70, 140 - 8 * PREVIEW_SCALE)
	holder.add_child(doll)
	_ui.doll = doll
	var tag := OVERHEAD.instantiate() as OverheadLabels
	tag.position = Vector2(70, doll.position.y - Paperdoll.HEAD_TOP * PREVIEW_SCALE - 2)
	holder.add_child(tag)
	_ui.tag = tag
	var turns := HBoxContainer.new()
	preview.add_child(turns)
	var left := Button.new()
	left.name = "RotateLeft"
	left.text = "<"
	left.pressed.connect(_rotate.bind(-1))
	turns.add_child(left)
	var right := Button.new()
	right.name = "RotateRight"
	right.text = ">"
	right.pressed.connect(_rotate.bind(1))
	turns.add_child(right)
	_ui.wearing = _label("", 7, MUTED)
	_ui.wearing.clip_text = true
	_ui.wearing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	turns.add_child(_ui.wearing)
	var year_line := HBoxContainer.new()
	preview.add_child(year_line)
	_ui.wear_year = _label("", 10, INK, true)
	_ui.wear_year.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	year_line.add_child(_ui.wear_year)
	_ui.wear_bar_text = _label("", 8, MUTED)
	year_line.add_child(_ui.wear_bar_text)
	_ui.wear_bar = _bar(6)
	preview.add_child(_ui.wear_bar.back)
	# Đang mặc.
	var worn := VBoxContainer.new()
	worn.name = "Worn"
	worn.custom_minimum_size.x = 120
	worn.add_theme_constant_override(&"separation", 1)
	page_box.add_child(worn)
	worn.add_child(_label("Đang mặc", 11, INK, true))
	_ui.slots = []
	for i in CATEGORIES.size():
		var button := Button.new()
		button.name = "Slot_" + String(CATEGORIES[i][0])
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(120, 21)
		for state: StringName in [&"normal", &"hover", &"focus"]:
			button.add_theme_stylebox_override(state, _box(SUB, INK, 1))
		button.add_theme_stylebox_override(&"pressed", _box(HIGHLIGHT, INK, 1))
		button.pressed.connect(func() -> void:
			show_page(Page.WARDROBE)
			show_category(i))
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 3
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(row)
		var icon := _texture(null, Vector2(16, 16))
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override(&"separation", -2)
		texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(texts)
		texts.add_child(_label(CATEGORIES[i][1], 6, MUTED))
		var value := _label("", 8, INK, true)
		value.clip_text = true
		value.custom_minimum_size.x = 92
		texts.add_child(value)
		worn.add_child(button)
		_ui.slots.append({"button": button, "icon": icon, "value": value})
	# Kho đồ.
	var store := VBoxContainer.new()
	store.name = "Store"
	store.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	store.add_theme_constant_override(&"separation", 3)
	page_box.add_child(store)
	var cats := HBoxContainer.new()
	cats.add_theme_constant_override(&"separation", 1)
	store.add_child(cats)
	_ui.categories = []
	for i in CATEGORIES.size():
		var tab := Button.new()
		tab.name = "Category_" + String(CATEGORIES[i][0])
		tab.text = CATEGORIES[i][1]
		tab.toggle_mode = true
		tab.add_theme_font_size_override(&"font_size", 7)
		tab.add_theme_stylebox_override(&"normal", _box(SUB, INK, 1, 1))
		tab.add_theme_stylebox_override(&"hover", _box(SUB.lightened(0.1), INK, 1, 1))
		tab.add_theme_stylebox_override(&"pressed", _box(HIGHLIGHT, INK, 1, 1))
		tab.add_theme_stylebox_override(&"focus", _box(Color.TRANSPARENT, HIGHLIGHT, 1, 1))
		tab.pressed.connect(show_category.bind(i))
		cats.add_child(tab)
		_ui.categories.append(tab)
	var info := HBoxContainer.new()
	store.add_child(info)
	_ui.count = _label("", 8, INK, true)
	_ui.count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_ui.count)
	info.add_child(_label(KEYS_HINT, 7, MUTED))
	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.columns = COLUMNS
	grid.add_theme_constant_override(&"h_separation", 3)
	grid.add_theme_constant_override(&"v_separation", 3)
	store.add_child(grid)
	_ui.grid = grid
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	store.add_child(spacer)
	var detail := PanelContainer.new()
	detail.name = "Detail"
	detail.add_theme_stylebox_override(&"panel", _box(SUB, INK, 1, 4))
	store.add_child(detail)
	var detail_row := HBoxContainer.new()
	detail_row.add_theme_constant_override(&"separation", 6)
	detail.add_child(detail_row)
	var big := _texture(null, Vector2(36, 36))
	big.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	detail_row.add_child(big)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override(&"separation", 0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_row.add_child(texts)
	var name_line := HBoxContainer.new()
	texts.add_child(name_line)
	var item_name := _label("", 11, INK, true)
	name_line.add_child(item_name)
	var source := _label("", 7, INK)
	source.add_theme_stylebox_override(&"normal", _box(PANEL, MUTED, 1, 1))
	name_line.add_child(source)
	var fun_line := _label("", 8, TEXT)
	fun_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fun_line.custom_minimum_size.x = 160
	texts.add_child(fun_line)
	var wear := Button.new()
	wear.name = "Wear"
	wear.text = WEAR
	wear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	detail_row.add_child(wear)
	_ui.detail = {"icon": big, "name": item_name, "source": source, "line": fun_line, "button": wear}
	return page_box


func _toggle(text: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.toggle_mode = true
	for state: StringName in [&"normal", &"focus"]:
		button.add_theme_stylebox_override(state, _box(SUB, INK, 1, 2))
	button.add_theme_stylebox_override(&"hover", _box(SUB.lightened(0.1), INK, 1, 2))
	button.add_theme_stylebox_override(&"pressed", _box(HIGHLIGHT, INK, 1, 2))
	button.pressed.connect(on_press)
	return button


func _label(text: String, font_size: int, colour: Color, bold: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", colour)
	if bold:
		label.add_theme_font_override(&"font", BOLD)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _texture(texture: Texture2D, at_size: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.custom_minimum_size = at_size
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _corner(texture: Texture2D, at: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.position = at
	rect.size = texture.get_size()
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## A bar: an ink-framed back and a green fill (`back`, `fill`, and the `share` shown).
func _bar(height: int) -> Dictionary:
	var back := Panel.new()
	back.custom_minimum_size.y = height
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override(&"panel", _box(PANEL, INK, 1))
	var fill := ColorRect.new()
	fill.color = PROGRESS
	fill.position = Vector2(2, 2)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(fill)
	var bar := {"back": back, "fill": fill, "share": 0.0}
	back.resized.connect(_fill_bar.bind(bar))
	return bar


func _box(fill: Color, edge: Color, width: int, padding: int = 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_content_margin_all(padding + width)
	return box
