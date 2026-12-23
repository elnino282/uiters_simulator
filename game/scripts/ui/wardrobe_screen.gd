class_name WardrobeScreen
extends Control
## Thẻ SV and Tủ đồ, the first two tabs of the menu (G12c/G12d, PD-076; Figma 25 "Thẻ SV" 195:4218 and 26 "Tủ đồ"
## 195:4306, half scale). One screen with two pages, so the look is saved once however the player moves between them:
## - Thẻ SV: the shared StudentCard and the "Hồ sơ" card (year badge, title and Đổi, the badges of the years), then the
##   ĐRL (total, the bar to the next year), Hôm nay (today's ĐRL against the day's goal, the stamps of the check-in
##   card) and the road of nine milestones, where only the next one is filled. Pressing Hôm nay shows the DrlTable.
## - Tủ đồ: the WardrobeStage (room, platform, the doll that faces front until the player turns it, the name tag as in the
##   world) with Đi học / Thể thao and the turn buttons on it; and the store: ten category tabs with their name and what
##   is worn in them, "đã có x/y", a grid of six columns of icons at ×2 where items not owned show dark with a lock (their
##   condition in the tooltip and the details), worn items a tick, new ones a red dot, event items a "Giới hạn" ribbon;
##   and the chosen item's details. Pressing an item wears it at once (the doll faces front, hops and sparkles); closing
##   the menu saves the look once (`look_saved`). Q / E change the category, the arrows move, Enter wears. Skin stays as
##   created.
## Keys 1–6 pick a tab of the menu's bar as a click does (GameMenu.TAB_ACTIONS, MENU-01).
## Only a view: the shell opens it with the player's data and the server's ĐRL state.

signal open_requested
signal look_saved(avatar_json: String)
signal closed
## Another tab of the menu was picked (G10): the shell closes this screen and opens that tab.
signal tab_requested(tab: int)
## Thẻ SV's Bạn bè thấy Bật/Tắt changed (PD-105): DiscordWiring asks the server to flip it.
signal discord_visibility_pressed
## Liên kết in Thẻ SV's Discord row: the shell has opened Cài đặt (tab_requested), the wiring shows Liên kết.
signal discord_settings_requested

## The values are the indices of the menu's first two tabs (GameMenu.Tab).
enum Page { CARD, WARDROBE }

const WEAR_HINT := "Nhấn để mặc · tự lưu khi đóng"
const KEYS_HINT := " · Q / E đổi mục"
const COUNT_FORMAT := "%s · đã có %d/%d"
const NEXT_YEAR_FORMAT := "Còn %d ĐRL lên %s"
const YEAR_FORMAT := "Năm %d"
const GRADUATED := "Tốt nghiệp"
const TODAY_FORMAT := "%d / %d ĐRL"
const STAMPS_FORMAT := "%d/%d dấu · +%d ĐRL"
const TABLE_HINT := "xem cách nhận ›"
const RETURNS_FORMAT := " Quay lại mỗi tháng %d."
const WORN_CHIP := "Đang mặc"
const LOCKED_FORMAT := "Mở khóa: %s"
const BASIC := "Có sẵn"
const BASIC_LINE := "Lựa chọn %s có sẵn từ khi tạo nhân vật."
const NOTHING_LINE := "Đang để trống · chọn một món ở trên để mặc."
const NEXT := "Tiếp theo"
const ROAD_TITLE := "Quà theo mốc ĐRL"
## Beside it: the ĐRL of the game is not the school's (PD-100).
const ROAD_NOTE := "Không phải ĐRL của trường"
const EMPTY := "Trống"
const AUTO_TITLE := "Tự động"
const WEAR := "Mặc"
const TAKE_OFF := "Cởi"
const LIMITED := "Giới hạn"
## Categories in order: (kind, label, tab icon). Indices 0..6 keep G12d shortcuts; 7..9 add Kính, Kiểu tóc & Màu tóc
## (PD-078).
const CATEGORIES: Array = [
	[&"accessory", "Mũ", preload("res://assets/ui/wardrobe/icons_v02/icon_hat_freshman_cap_v02.png")],
	[&"top", "Áo", preload("res://assets/ui/wardrobe/icons_v03/icon_top_tee_v03.png")],
	[&"bottom", "Quần", preload("res://assets/ui/wardrobe/icons_v02/icon_bottom_jeans_v02.png")],
	[&"bag", "Balo", preload("res://assets/ui/wardrobe/icons_v02/icon_bag_uit_red_v02.png")],
	[&"held", "Cầm tay", preload("res://assets/ui/wardrobe/icons_v02/icon_held_diploma_v02.png")],
	[&"card", "Thẻ", preload("res://assets/ui/wardrobe/icons_v02/icon_card_student_v02.png")],
	[&"title", "Danh hiệu", preload("res://assets/ui/wardrobe/icons_v02/icon_title_v02.png")],
	[&"glasses", "Kính", preload("res://assets/ui/wardrobe/icons_v02/icon_glasses_round_v02.png")],
	[&"hair_style", "Tóc", preload("res://assets/ui/wardrobe/icons_v04/icon_hair_short_v04.png")],
	[&"hair_colour", "Màu tóc", preload("res://assets/ui/wardrobe/icons_v03/icon_tab_hair_colour_v03.png")],
]
## Kinds that may be empty (nothing worn): pressing a worn item takes it off.
const OPTIONAL: Array[StringName] = [&"accessory", &"glasses", &"bag", &"held"]
const TITLE_ICON := preload("res://assets/ui/wardrobe/icons_v02/icon_title_v02.png")
const SEEN_SECTION := "wardrobe"
const SEEN_KEY := "seen"
const COLUMNS := 6
const CELL := Vector2(50, 50)
## The turn buttons on the stage.
const TURN := Vector2(28, 24)
const TAB_COLUMNS := 5
const TAB := Vector2(72, 28)
## The worn item's icon in a category tab.
const TAB_ICON := Rect2(1, 2, 24, 24)
const LABEL_COLUMN := 56
## The Hồ sơ rows' right-hand action: Đổi, Liên kết, or the Bật/Tắt pair, one width so the edges line up.
const ACTION_WIDTH := 60
const DISCORD_MARK := preload("res://assets/ui/brand/ui_brand_discord_small_v01.png")
const ROAD_ROW := 17
## A school-year badge (9×9) at twice its size, on Thẻ SV.
const BADGE_SLOT := Vector2(18, 18)
## The tab of a category with nothing worn shows its category's icon in this dark tint (no alpha).
const EMPTY_TINT := Color(0.55, 0.47, 0.4)
## The palette of Figma's "UI gỗ" variables.
const PANEL := Color("eee5cf")
const SUB := Color("dfbf8a")
const WOOD := Color("674c3b")
const INK := Color("222034")
const TEXT := Color("3f3f55")
## Secondary text on paper (6.3:1).
const NOTE := Color("674c3b")
## Thin borders of cards and cells.
const SOFT := Color("c49a6c")
const HIGHLIGHT := Color("e5ac69")
## Đi học / Thể thao on the stage: small (9 px), so the athlete's feet stay clear.
const MODE_FONT := &"UiSmall"
## The top of Đi học / Thể thao on the stage: above the name tag and its title in both modes.
const MODES_Y := 4.0
const KEY := Color("c46c56")
const DONE := Color("527a49")
const PROGRESS := Color("a4bb72")
const LOCKED := Color("c7c7b3")
const LOCKED_EDGE := Color("696a6a")
const LOCKED_LINE := Color("9b9c91")
const BADGES := OverheadLabels.BADGES
const TICK := preload("res://assets/ui/progression/ui_tick.png")
const LOCK := preload("res://assets/ui/progression/ui_lock.png")
const NEW_DOT := preload("res://assets/ui/progression/ui_new_dot.png")
const BOLD := preload("res://assets/ui/font/be_vietnam_pro_bold.ttf")
const CARD_SCENE := preload("res://scenes/ui/student_card.tscn")
const MILESTONES: DrlMilestoneList = preload("res://data/progression/drl_milestones.tres")
const EVENTS: SeasonalEventList = preload("res://data/events/events.tres")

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
var _selected: StringName = &""
## The category the grid shows (-1: none yet): its new items count as seen when the player leaves it.
var _shown: int = -1
var _seen: Array = []
var _touch_enabled := false
var _ui: Dictionary = {}
## The last DiscordLinkState.profile_view(), so a press knows the state it changes.
var _discord_view: Dictionary = {}
## The tabs' titles as the scene has them, without their keys.
var _titles: PackedStringArray = []

@onready var _tabs: TabBar = %Tabs
@onready var _body: Control = $MenuPanel


func _ready() -> void:
	hide()
	_titles = GameMenu.tab_titles(_tabs)
	GameMenu.show_tab_keys(_tabs, _titles, not _touch_enabled)
	_tabs.tab_changed.connect(_on_tab_changed)
	(%Close as Button).pressed.connect(close)
	_build()


## Adapts the close button and the tab bar for touch screens (Figma A13).
func set_touch_enabled(on: bool) -> void:
	_touch_enabled = on
	TouchUi.apply_close_button(get_node_or_null("CloseHint") as Control, get_node_or_null("%Close") as Button, on)
	if _tabs != null:
		_tabs.custom_minimum_size.y = 44.0 if on else 0.0
		_tabs.offset_top = 8.0 if on else 23.0
		_tabs.offset_bottom = 52.0
		GameMenu.show_tab_keys(_tabs, _titles, not on)
	if _ui.has("hint"):
		(_ui.hint as Label).text = WEAR_HINT + ("" if on else KEYS_HINT)
	if _ui.has("detail"):
		var wear := (_ui.detail as Dictionary).get("button") as Button
		if wear != null:
			wear.custom_minimum_size = Vector2(52, 44 if on else 24)
	if _ui.has("change_title"):
		(_ui.change_title as TouchHitButton).touch_hit_enabled = on
		(_ui.profile_column as VBoxContainer).add_theme_constant_override(&"separation", 2 if on else 8)
		(_ui.profile_rows as VBoxContainer).add_theme_constant_override(&"separation", 1 if on else 4)
		for key: String in ["discord_on", "discord_off"]:
			(_ui[key] as Button).custom_minimum_size.x = TouchUi.DEFAULT_TOUCH_MIN_HEIGHT if on else 0.0
	for key: String in ["discord_on", "discord_off", "discord_link"]:
		if _ui.has(key):
			(_ui[key] as TouchHitButton).touch_hit_enabled = on
	if _ui.has("today_button"):
		(_ui.today_button as TouchHitButton).touch_hit_enabled = on
		(_ui.drl_table as DrlTable).back.touch_hit_enabled = on
	for btn: TouchHitButton in _ui.get("rotate_buttons", []):
		btn.touch_hit_enabled = on
		var step: int = -1 if btn.name == "RotateLeft" else 1
		btn.position = Vector2((8.0 if on else 6.0) if step < 0 else WardrobeStage.SIZE.x - (8.0 if on else 6.0) - TURN.x,
				WardrobeStage.SIZE.y - (10.0 if on else 6.0) - TURN.y)
	for btn: TouchHitButton in _ui.get("mode_buttons", []):
		btn.touch_hit_enabled = on


func _input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	var tab := GameMenu.tab_key(event, get_viewport())
	if tab >= 0:
		get_viewport().set_input_as_handled()
		if tab != _tabs.current_tab:
			_on_tab_changed(tab)
	elif event.is_action_pressed(&"toggle_bag") or event.is_action_pressed(&"pause"):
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
	(_ui.stage as WardrobeStage).reset()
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
	_tabs.set_tab_icon(Page.WARDROBE, NEW_DOT if has_new() else null)


## A red dot on another tab of the bar, as on the menu's own (GameMenu.set_tab_dot).
func set_tab_dot(tab: int, on: bool) -> void:
	_tabs.set_tab_icon(tab, NEW_DOT if on else null)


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
	_tabs.set_tab_icon(Page.WARDROBE, NEW_DOT if has_new() else null)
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
	_show_table(false)
	(_ui.wear_page as Control).visible = which == Page.WARDROBE
	_select_tab(which)
	if which == Page.WARDROBE:
		show_category(category)


## The ĐRL table in place of the card page's content (Thẻ SV only).
func _show_table(on: bool) -> void:
	(_ui.card_page as Control).visible = page == Page.CARD and not on
	(_ui.drl_table as Control).visible = page == Page.CARD and on


## The first two tabs are this screen's pages; another one is the shell's to open (this one stays picked until then).
func _on_tab_changed(tab: int) -> void:
	if tab <= Page.WARDROBE:
		show_page(tab as Page)
		return
	_select_tab(page)
	tab_requested.emit(tab)


func _select_tab(tab: int) -> void:
	_tabs.set_block_signals(true)
	_tabs.current_tab = tab
	_tabs.set_block_signals(false)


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
	if page == Page.WARDROBE and _worn(kind) == id:
		_celebrate(category)


## What a category wears now (the student card for an empty card, AUTO for the title).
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
	return (_ui.stage as WardrobeStage).facing()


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
		var current := i == clampi(badge, 1, 5) - 1
		(slot.get_parent() as PanelContainer).add_theme_stylebox_override(&"panel",
				_box(PANEL if current else Color.TRANSPARENT, INK if current else Color.TRANSPARENT, 1, 1))
	(_ui.drl_total as Label).text = str(drl)
	var next := int(_drl.get("next_year_at", DrlRules.next_year_at(drl)))
	(_ui.next_year as Label).text = "" if next < 0 else NEXT_YEAR_FORMAT % [next - drl,
			GRADUATED if next >= DrlRules.GRADUATION else YEAR_FORMAT % (next / DrlRules.PER_YEAR + 1)]
	(_ui.year_bar as UiProgressBar).percent = roundi(100.0 * (drl % DrlRules.PER_YEAR) / DrlRules.PER_YEAR) if next >= 0 else 100
	var next_step := MILESTONES.next_after(drl)
	for i in MILESTONES.milestones.size() - 1:
		var step := MILESTONES.milestones[i + 1]
		var row := _ui.road[i] as Dictionary
		var done := drl >= step.drl
		var is_next := step == next_step
		(row.state as Label).text = NEXT if is_next else ""
		(row.mark as TextureRect).texture = TICK if done else (null if is_next else LOCK)
		var colour := INK if is_next else (TEXT if done else NOTE)
		for part: StringName in [&"drl", &"label"]:
			(row[part] as Label).add_theme_color_override(&"font_color", colour)
		(row.panel as PanelContainer).add_theme_stylebox_override(&"panel", _row_box(HIGHLIGHT if is_next else Color.TRANSPARENT))
	var today := int(_drl.get("today_drl", 0))
	var cap := int(_drl.get("today_cap", DrlRules.DAY_TARGET))
	(_ui.today as Label).text = TODAY_FORMAT % [today, cap]
	(_ui.today_bar as UiProgressBar).percent = roundi(100.0 * today / maxf(cap, 1))
	var stamps := int(_drl.get("card_stamps", 0))
	for i in DrlRules.CHECKINS_PER_CARD:
		var mark := _ui.stamps[i] as TextureRect
		mark.texture = TICK if i < stamps else null
		(mark.get_parent() as PanelContainer).add_theme_stylebox_override(&"panel",
				_box(PROGRESS if i < stamps else PANEL, INK if i < stamps else SOFT, 1))
	(_ui.stamp_count as Label).text = STAMPS_FORMAT % [stamps, DrlRules.CHECKINS_PER_CARD, DrlRules.POINTS[DrlRules.CHECKIN_CARD]]
	(_ui.drl_table as DrlTable).show_state(_drl)


func _refresh_wear() -> void:
	var badge := int(_drl.get("badge", 1))
	var title_text := _title_text if not _title_text.is_empty() else (worn_name(&"title") if look.title != TitleRules.AUTO else "")
	(_ui.stage as WardrobeStage).show_look(look, _name, badge, title_text)
	for i in CATEGORIES.size():
		var kind: StringName = CATEGORIES[i][0]
		var tab := _ui.categories[i] as Dictionary
		var worn_entry := _entry(kind, _worn(kind))
		var empty := worn_entry.is_empty() or (OPTIONAL.has(kind) and _worn(kind).is_empty())
		var icon := tab.icon as TextureRect
		icon.texture = CATEGORIES[i][2] if empty or worn_entry.get("icon") == null else worn_entry.icon
		icon.modulate = EMPTY_TINT if empty else Color.WHITE
		var swatch := tab.swatch as ColorRect
		var colour: Color = worn_entry.get("swatch", Color.TRANSPARENT) if not empty else Color.TRANSPARENT
		swatch.visible = colour.a > 0.0 and worn_entry.get("icon") == null
		swatch.color = colour
		icon.visible = not swatch.visible
		var button := tab.button as Button
		button.tooltip_text = "%s: %s" % [CATEGORIES[i][1], worn_name(kind)]
		button.set_pressed_no_signal(i == category)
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
		cell.tooltip_text = str(entry.name) if bool(entry.owned) else "%s · %s" % [entry.name, entry.hint]
		var is_worn: bool = entry.id == worn
		var fill := SUB if bool(entry.owned) else LOCKED
		var edge := INK if is_worn else (SOFT if bool(entry.owned) else LOCKED_LINE)
		for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
			var face := PANEL if state == &"hover" and bool(entry.owned) else fill
			cell.add_theme_stylebox_override(state, _box(face, HIGHLIGHT if state == &"focus" else edge, 2 if is_worn or state == &"focus" else 1))
		var icon := _texture(entry.icon, CELL - Vector2(2, 2))
		icon.position = Vector2(1, 1)
		icon.size = CELL - Vector2(2, 2)
		if not bool(entry.owned):
			icon.modulate = Color(0.45, 0.45, 0.47)
		cell.add_child(icon)
		if entry.icon == null:
			var swatch: Color = entry.get("swatch", Color.TRANSPARENT)
			if swatch.a > 0.0:
				var rect := ColorRect.new()
				rect.color = swatch
				rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
				rect.position = Vector2(10, 10)
				rect.size = CELL - Vector2(20, 20)
				cell.add_child(rect)
				var frame := Panel.new()
				frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
				frame.add_theme_stylebox_override(&"panel", _box(Color.TRANSPARENT, INK, 1))
				frame.position = rect.position - Vector2.ONE
				frame.size = rect.size + Vector2(2, 2)
				cell.add_child(frame)
			else:
				var label := _label(str(entry.name), 9, INK if bool(entry.owned) else LOCKED_EDGE)
				label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				cell.add_child(label)
		if bool(entry.limited):
			var tag := _label(LIMITED, 9, PANEL, true)
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag.add_theme_stylebox_override(&"normal", _box(KEY, Color.TRANSPARENT, 0))
			cell.add_child(tag)
			var ribbon := tag.get_combined_minimum_size().y
			tag.position = Vector2(1, CELL.y - 1 - ribbon)
			tag.size = Vector2(CELL.x - 2, ribbon)
		if is_worn:
			cell.add_child(_corner(TICK, Vector2(CELL.x - 10, 3)))
		if bool(entry.new):
			cell.add_child(_corner(NEW_DOT, Vector2(3, 3)))
		if not bool(entry.owned):
			cell.add_child(_corner(LOCK, Vector2(CELL.x - 10, 3)))
		cell.pressed.connect(press.bind(entry.id))
		cell.focus_entered.connect(func() -> void:
			_selected = entry.id
			_show_detail(kind))
		cell.mouse_entered.connect(func() -> void:
			_selected = entry.id
			_show_detail(kind))
		grid.add_child(cell)
	_show_detail(kind)


func _show_detail(kind: StringName) -> void:
	var entry := _entry(kind, _selected)
	if entry.is_empty():
		entry = _entry(kind, _worn(kind))
	var box := _ui.detail as Dictionary
	var icon := box.icon as TextureRect
	if entry.is_empty():
		icon.texture = CATEGORIES[category][2]
		icon.modulate = EMPTY_TINT
		(box.swatch as ColorRect).visible = false
		(box.name as Label).text = EMPTY
		(box.source as Label).visible = false
		(box.line as Label).text = NOTHING_LINE
		(box.button as Button).visible = false
		(box.worn as Control).visible = false
		return
	(box.source as Label).visible = true
	icon.texture = entry.get("icon")
	icon.modulate = Color.WHITE if bool(entry.get("owned", true)) else Color(0.45, 0.45, 0.47)
	var swatch := box.swatch as ColorRect
	var colour: Color = entry.get("swatch", Color.TRANSPARENT)
	swatch.visible = icon.texture == null and colour.a > 0.0
	swatch.color = colour
	(box.name as Label).text = str(entry.get("name", EMPTY))
	var item: ItemDefinition = entry.get("item")
	var source := box.source as Label
	if not bool(entry.get("owned", true)):
		source.text = LOCKED_FORMAT % str(entry.get("hint", ""))
	else:
		source.text = item.received_at if item != null and not item.received_at.is_empty() else BASIC
	(box.line as Label).text = item.description if item != null else BASIC_LINE % CATEGORIES[category][1].to_lower()
	var month := SeasonRules.return_month(EVENTS.with_item(item.item_id)) if item != null else 0
	if month > 0:
		(box.line as Label).text += RETURNS_FORMAT % month
	var button := box.button as Button
	var worn: bool = entry.id == _worn(kind)
	var fixed := worn and not OPTIONAL.has(kind)
	(box.worn as Control).visible = fixed
	# An item not owned has nothing to press: its source says how to unlock it.
	button.visible = not fixed and bool(entry.owned)
	button.text = TAKE_OFF if worn else WEAR
	for connection in button.pressed.get_connections():
		button.pressed.disconnect(connection.callable)
	button.pressed.connect(press.bind(entry.id))


## The stage as the campus doll (false, with the turn buttons) or the minigame athlete (true).
func _set_sport(on: bool) -> void:
	var stage := _ui.stage as WardrobeStage
	stage.set_sport(on)
	for button_name: String in ["RotateLeft", "RotateRight"]:
		var button := stage.find_child(button_name, false, false) as Control
		if button != null:
			button.visible = not on


func _rotate(step: int) -> void:
	(_ui.stage as WardrobeStage).turn(step)


## The doll celebrates what was just worn, and the category's tab pops.
func _celebrate(index: int) -> void:
	(_ui.stage as WardrobeStage).celebrate()
	var tab: Dictionary = _ui.categories[index]
	var icon := tab.icon as TextureRect
	if not icon.is_inside_tree():
		return
	# Bounce the contents, leaving the touch target and the container layout alone.
	var pop := icon.create_tween()
	var move := func(lift: float) -> void:
		icon.position.y = TAB_ICON.position.y - roundf(lift)
		(tab.swatch as ColorRect).position.y = icon.position.y + 5
	pop.tween_method(move, 0.0, 2.0, 0.08)
	pop.tween_method(move, 2.0, 0.0, 0.12)


# --- building ----------------------------------------------------------------------------------------------------

func _build() -> void:
	for child in _body.get_children():
		child.queue_free()
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 4)
	_body.add_child(margin)
	_ui.card_page = _build_card_page()
	_ui.wear_page = _build_wear_page()
	margin.add_child(_ui.card_page)
	var table := DrlTable.new()
	table.name = "DrlTable"
	table.back_pressed.connect(_show_table.bind(false))
	_ui.drl_table = table
	margin.add_child(table)
	margin.add_child(_ui.wear_page)


func _build_card_page() -> Control:
	var page_box := HBoxContainer.new()
	page_box.name = "CardPage"
	page_box.add_theme_constant_override(&"separation", 16)
	var left := VBoxContainer.new()
	left.add_theme_constant_override(&"separation", 8)
	_ui.profile_column = left
	page_box.add_child(left)
	var card := CARD_SCENE.instantiate() as StudentCard
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(card)
	_ui.card = card
	left.add_child(_build_profile())
	var right := VBoxContainer.new()
	right.add_theme_constant_override(&"separation", 4)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_box.add_child(right)
	var total_line := HBoxContainer.new()
	total_line.add_theme_constant_override(&"separation", 4)
	right.add_child(total_line)
	_ui.drl_total = _label("0", 20, INK, true)
	_ui.drl_total.name = "DrlTotal"
	total_line.add_child(_ui.drl_total)
	var unit := _label("điểm rèn luyện (ĐRL)", 10, INK)
	unit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	total_line.add_child(unit)
	_ui.next_year = _label("", 10, NOTE)
	total_line.add_child(_ui.next_year)
	_ui.year_bar = _bar(8)
	right.add_child(_ui.year_bar)
	right.add_child(_build_today())
	var road_title := HBoxContainer.new()
	right.add_child(road_title)
	var road_name := _label(ROAD_TITLE, 10, INK, true)
	road_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	road_title.add_child(road_name)
	var road_note := _label(ROAD_NOTE, 10, NOTE, true)
	road_note.name = "RoadNote"
	road_title.add_child(road_note)
	var road := VBoxContainer.new()
	road.name = "Road"
	road.size_flags_vertical = Control.SIZE_EXPAND_FILL
	road.add_theme_constant_override(&"separation", 0)
	right.add_child(road)
	_ui.road = []
	for i in MILESTONES.milestones.size() - 1:
		road.add_child(_build_milestone(MILESTONES.milestones[i + 1]))
	return page_box


## Hồ sơ: the year, the title (Đổi opens the wardrobe on it) and the badges of the years.
func _build_profile() -> Control:
	var profile := PanelContainer.new()
	profile.name = "Profile"
	profile.theme_type_variation = &"UiCard"
	profile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rows := VBoxContainer.new()
	rows.alignment = BoxContainer.ALIGNMENT_CENTER
	rows.add_theme_constant_override(&"separation", 4)
	profile.add_child(rows)
	_ui.profile_rows = rows
	# The year leads the box on a highlight band: its badge at twice its size, then "Năm N" (owner, 2026-12-08).
	var band := PanelContainer.new()
	band.name = "YearBand"
	band.add_theme_stylebox_override(&"panel", _box(HIGHLIGHT, INK, 1, 4))
	rows.add_child(band)
	var year_line := HBoxContainer.new()
	year_line.add_theme_constant_override(&"separation", 6)
	band.add_child(year_line)
	_ui.badge = _texture(null, BADGE_SLOT)
	year_line.add_child(_ui.badge)
	_ui.year = _label("", 13, INK, true)
	_ui.year.name = "Year"
	_ui.year.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	year_line.add_child(_ui.year)
	year_line.add_child(_label("Năm học", 9, INK))
	var title_line := _profile_row(rows, "Danh hiệu")
	_ui.title = _label("", 10, INK, true)
	_ui.title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ui.title.clip_text = true
	title_line.add_child(_ui.title)
	var change := TouchHitButton.new()
	change.name = "ChangeTitle"
	change.text = "Đổi"
	change.tooltip_text = "Chọn danh hiệu trong Tủ đồ"
	change.theme_type_variation = &"UiSmall"
	change.custom_minimum_size.x = ACTION_WIDTH
	change.touch_hit_enabled = _touch_enabled
	change.pressed.connect(func() -> void:
		category = _category_index(&"title")
		show_page(Page.WARDROBE))
	_ui.change_title = change
	title_line.add_child(change)
	# The five years as a track: the ones reached show their badge, the current one in an ink frame, the rest a lock.
	var badge_line := _profile_row(rows, "Huy hiệu")
	_ui.badges = []
	for i in 5:
		var frame := PanelContainer.new()
		frame.name = "Year%d" % (i + 1)
		var slot := _texture(null, BADGE_SLOT)
		frame.add_child(slot)
		_ui.badges.append(slot)
		badge_line.add_child(frame)
	# The linked Discord account and whether friends see it (PD-105); DiscordWiring fills it, hidden until then.
	# Linked: the mark and @name over "Bạn bè thấy", with the Bật/Tắt pair of Cài đặt. Not linked: Liên kết.
	var discord_line := _profile_row(rows, "Discord")
	discord_line.name = "DiscordLine"
	discord_line.hide()
	_ui.discord_line = discord_line
	var mark := _texture(DISCORD_MARK, Vector2(16, 16))
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ui.discord_mark = mark
	discord_line.add_child(mark)
	var text := VBoxContainer.new()
	text.add_theme_constant_override(&"separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	discord_line.add_child(text)
	_ui.discord = _label("", 10, INK, true)
	_ui.discord.name = "DiscordText"
	_ui.discord.clip_text = true
	text.add_child(_ui.discord)
	_ui.discord_note = _label(DiscordLinkState.FRIENDS_SEE, 9, NOTE)
	_ui.discord_note.name = "DiscordNote"
	text.add_child(_ui.discord_note)
	var pair := HBoxContainer.new()
	pair.name = "DiscordVisibility"
	pair.add_theme_constant_override(&"separation", 4)
	pair.custom_minimum_size.x = ACTION_WIDTH
	pair.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ui.discord_pair = pair
	discord_line.add_child(pair)
	var group := ButtonGroup.new()
	for on: bool in [true, false]:
		var toggle := TouchHitButton.new()
		toggle.name = "DiscordOn" if on else "DiscordOff"
		toggle.text = DiscordLinkState.ON if on else DiscordLinkState.OFF
		toggle.toggle_mode = true
		toggle.button_group = group
		toggle.theme_type_variation = &"OnlineToggle"
		toggle.tooltip_text = "Bạn bè thấy tên Discord của bạn trên thẻ khi bấm vào nhân vật" if on \
				else "Không ai trong game thấy tên Discord của bạn"
		toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		toggle.touch_hit_enabled = _touch_enabled
		toggle.pressed.connect(func() -> void:
			if bool(_discord_view.get("visible", false)) != on:
				discord_visibility_pressed.emit())
		pair.add_child(toggle)
		_ui["discord_on" if on else "discord_off"] = toggle
	var link := TouchHitButton.new()
	link.name = "DiscordLink"
	link.text = DiscordLinkState.LINK
	link.tooltip_text = "Mở Cài đặt › Liên kết"
	link.theme_type_variation = &"UiSmall"
	link.custom_minimum_size.x = ACTION_WIDTH
	link.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	link.touch_hit_enabled = _touch_enabled
	link.pressed.connect(func() -> void:
		tab_requested.emit(int(GameMenu.Tab.SETTINGS))
		discord_settings_requested.emit())
	_ui.discord_link = link
	discord_line.add_child(link)
	return profile


## Thẻ SV's Discord row: DiscordLinkState.profile_view() {shown, linked, username, visible, enabled}.
func show_discord(view: Dictionary) -> void:
	_discord_view = view
	if not _ui.has("discord_line"):
		return
	var linked := bool(view.get("linked", false))
	(_ui.discord_line as Control).visible = bool(view.get("shown", false))
	(_ui.discord_mark as Control).visible = linked
	(_ui.discord as Label).text = ("@" + str(view.get("username", ""))) if linked else DiscordLinkState.NOT_LINKED
	(_ui.discord_note as Control).visible = linked
	(_ui.discord_pair as Control).visible = linked
	(_ui.discord_link as Control).visible = not linked
	var visible_now := bool(view.get("visible", false))
	for on: bool in [true, false]:
		var toggle := _ui["discord_on" if on else "discord_off"] as Button
		toggle.set_pressed_no_signal(visible_now == on)
		toggle.disabled = not bool(view.get("enabled", false))


func _profile_row(rows: Container, caption: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 4)
	rows.add_child(line)
	var label := _label(caption, 10, NOTE)
	label.custom_minimum_size.x = LABEL_COLUMN
	line.add_child(label)
	return line


## Hôm nay: the day's ĐRL against the goal, then the stamps of the check-in card. Pressing it shows how to get ĐRL.
func _build_today() -> Control:
	var today := PanelContainer.new()
	today.name = "Today"
	today.theme_type_variation = &"UiCard"
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 3)
	today.add_child(rows)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 6)
	rows.add_child(head)
	head.add_child(_label("Hôm nay", 10, INK, true))
	var title := _label(TABLE_HINT, 9, NOTE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_ui.today = _label("", 10, INK, true)
	head.add_child(_ui.today)
	_ui.today_bar = _bar(6)
	rows.add_child(_ui.today_bar)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 2)
	rows.add_child(line)
	line.add_child(_label("Điểm danh ", 9, NOTE))
	_ui.stamps = []
	for i in DrlRules.CHECKINS_PER_CARD:
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(17, 13)
		cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(cell)
		var mark := _texture(null, Vector2(7, 7))
		_ui.stamps.append(mark)
		cell.add_child(mark)
	_ui.stamp_count = _label("", 9, NOTE)
	_ui.stamp_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ui.stamp_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(_ui.stamp_count)
	# The whole card is the button, over its content: it takes no room and is easy to hit on a phone.
	var open_table := TouchHitButton.new()
	open_table.name = "TodayButton"
	open_table.flat = true
	open_table.tooltip_text = DrlTable.TITLE
	open_table.touch_hit_enabled = _touch_enabled
	for state: StringName in [&"hover", &"pressed", &"focus"]:
		var ring := _box(Color.TRANSPARENT, INK, 1)
		ring.set_expand_margin_all(4)
		open_table.add_theme_stylebox_override(state, ring)
	open_table.pressed.connect(_show_table.bind(true))
	_ui.today_button = open_table
	today.add_child(open_table)
	return today


## One row of the road: tick or lock, the ĐRL, what it gives, and "Tiếp theo" on the next one.
func _build_milestone(step: DrlMilestone) -> Control:
	var panel := PanelContainer.new()
	panel.name = "Milestone%d" % step.drl
	panel.custom_minimum_size.y = ROAD_ROW
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	panel.add_child(row)
	var mark := _texture(null, Vector2(7, 7))
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	var drl_label := _label(str(step.drl), 10, INK, true)
	drl_label.custom_minimum_size.x = 24
	row.add_child(drl_label)
	var label := _label(step.label, 9, INK)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	row.add_child(label)
	var state := _label("", 9, INK, true)
	row.add_child(state)
	_ui.road.append({"panel": panel, "drl": drl_label, "label": label, "state": state, "mark": mark})
	return panel


func _build_wear_page() -> Control:
	var page_box := HBoxContainer.new()
	page_box.name = "WardrobePage"
	page_box.add_theme_constant_override(&"separation", 12)
	page_box.add_child(_build_stage())
	var store := VBoxContainer.new()
	store.name = "Store"
	store.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	store.add_theme_constant_override(&"separation", 4)
	page_box.add_child(store)
	var cats := GridContainer.new()
	cats.name = "Categories"
	cats.columns = TAB_COLUMNS
	cats.add_theme_constant_override(&"h_separation", 2)
	cats.add_theme_constant_override(&"v_separation", 2)
	store.add_child(cats)
	_ui.categories = []
	for i in CATEGORIES.size():
		cats.add_child(_category_tab(i))
	var info := HBoxContainer.new()
	store.add_child(info)
	_ui.count = _label("", 10, INK, true)
	_ui.count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_ui.count)
	_ui.hint = _label(WEAR_HINT + ("" if _touch_enabled else KEYS_HINT), 9, NOTE)
	_ui.hint.name = "Hint"
	info.add_child(_ui.hint)
	var scroll := ScrollContainer.new()
	scroll.name = "GridScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	store.add_child(scroll)
	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.columns = COLUMNS
	grid.add_theme_constant_override(&"h_separation", 4)
	grid.add_theme_constant_override(&"v_separation", 4)
	scroll.add_child(grid)
	_ui.grid = grid
	store.add_child(_build_detail())
	return page_box


## The stage with Đi học / Thể thao over the doll (character sync S2: the campus doll or the minigame athlete) and the
## turn buttons in its bottom corners.
func _build_stage() -> Control:
	var stage := WardrobeStage.new()
	stage.name = "Stage"
	_ui.stage = stage
	var modes := HBoxContainer.new()
	modes.name = "Modes"
	modes.add_theme_constant_override(&"separation", 0)
	stage.add_child(modes)
	var mode_group := ButtonGroup.new()
	_ui.mode_buttons = []
	for sport: bool in [false, true]:
		var mode_button := _toggle("Thể thao" if sport else "Đi học")
		mode_button.toggled.connect(func(on: bool) -> void:
			if on:
				_set_sport(sport))
		mode_button.name = "SportMode" if sport else "SchoolMode"
		mode_button.theme_type_variation = MODE_FONT
		mode_button.button_pressed = not sport
		mode_button.button_group = mode_group
		mode_button.focus_mode = Control.FOCUS_NONE
		if mode_button is TouchHitButton:
			(mode_button as TouchHitButton).touch_hit_enabled = _touch_enabled
			_ui.mode_buttons.append(mode_button)
		modes.add_child(mode_button)
	# Not in a container: it takes its own minimum size and is centred again whenever that changes (the theme's fonts
	# are known only in the tree).
	var place := func() -> void:
		modes.size = modes.get_combined_minimum_size()
		modes.position = Vector2(roundf((WardrobeStage.SIZE.x - modes.size.x) / 2.0), MODES_Y)
	modes.minimum_size_changed.connect(place)
	modes.ready.connect(place)
	_ui.rotate_buttons = []
	for step: int in [-1, 1]:
		var button := TouchHitButton.new()
		button.name = "RotateLeft" if step < 0 else "RotateRight"
		button.text = "<" if step < 0 else ">"
		button.tooltip_text = "Xoay nhân vật"
		button.size = TURN
		button.touch_hit_enabled = _touch_enabled
		button.position = Vector2((8.0 if _touch_enabled else 6.0) if step < 0 else WardrobeStage.SIZE.x - (8.0 if _touch_enabled else 6.0) - TURN.x,
				WardrobeStage.SIZE.y - (10.0 if _touch_enabled else 6.0) - TURN.y)
		button.pressed.connect(_rotate.bind(step))
		_ui.rotate_buttons.append(button)
		stage.add_child(button)
	return stage


## A category tab: what is worn in it (or the category's icon, dark, when empty) and its name.
func _category_tab(index: int) -> Button:
	var button := Button.new()
	button.name = "Category_" + String(CATEGORIES[index][0])
	button.toggle_mode = true
	button.custom_minimum_size = TAB
	button.add_theme_stylebox_override(&"normal", _box(PANEL, SOFT, 1))
	button.add_theme_stylebox_override(&"hover", _box(SUB, SOFT, 1))
	for state: StringName in [&"pressed", &"hover_pressed"]:
		button.add_theme_stylebox_override(state, _box(HIGHLIGHT, INK, 1))
	button.add_theme_stylebox_override(&"focus", _box(Color.TRANSPARENT, INK, 1))
	var icon := _texture(null, TAB_ICON.size)
	icon.position = TAB_ICON.position
	icon.size = TAB_ICON.size
	button.add_child(icon)
	var swatch := ColorRect.new()
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	swatch.position = TAB_ICON.position + Vector2(5, 5)
	swatch.size = TAB_ICON.size - Vector2(10, 10)
	button.add_child(swatch)
	var label := _label(CATEGORIES[index][1], 9, INK)
	label.position = Vector2(TAB_ICON.end.x + 1, 0)
	label.size = Vector2(TAB.x - label.position.x - 1, TAB.y)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	button.add_child(label)
	button.pressed.connect(show_category.bind(index))
	_ui.categories.append({"button": button, "icon": icon, "swatch": swatch})
	return button


## The chosen item: its icon at ×2, name, where it comes from, its fun line, and Mặc / Cởi or "Đang mặc".
func _build_detail() -> Control:
	var detail := PanelContainer.new()
	detail.name = "Detail"
	detail.add_theme_stylebox_override(&"panel", _box(PANEL, SOFT, 1, 3))
	var detail_row := HBoxContainer.new()
	detail_row.add_theme_constant_override(&"separation", 6)
	detail.add_child(detail_row)
	var plate := Panel.new()
	plate.custom_minimum_size = Vector2(50, 50)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override(&"panel", _box(SUB, SOFT, 1))
	detail_row.add_child(plate)
	var big := _texture(null, Vector2(48, 48))
	big.position = Vector2(1, 1)
	big.size = Vector2(48, 48)
	plate.add_child(big)
	var big_swatch := ColorRect.new()
	big_swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big_swatch.position = Vector2(10, 10)
	big_swatch.size = Vector2(30, 30)
	plate.add_child(big_swatch)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override(&"separation", 1)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_row.add_child(texts)
	var name_line := HBoxContainer.new()
	name_line.add_theme_constant_override(&"separation", 6)
	texts.add_child(name_line)
	var item_name := _label("", 12, INK, true)
	name_line.add_child(item_name)
	var source := _label("", 9, TEXT)
	source.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	source.add_theme_stylebox_override(&"normal", _box(PANEL, SOFT, 1, 2))
	name_line.add_child(source)
	var fun_line := _label("", 9, TEXT)
	fun_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fun_line.max_lines_visible = 2
	fun_line.custom_minimum_size.x = 180
	texts.add_child(fun_line)
	var actions := VBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	detail_row.add_child(actions)
	var wear := Button.new()
	wear.name = "Wear"
	wear.text = WEAR
	wear.custom_minimum_size = Vector2(52, 44 if _touch_enabled else 24)
	wear.add_theme_font_override(&"font", BOLD)
	wear.add_theme_color_override(&"font_color", INK)
	wear.add_theme_color_override(&"font_hover_color", INK)
	wear.add_theme_stylebox_override(&"normal", _box(HIGHLIGHT, INK, 1))
	wear.add_theme_stylebox_override(&"hover", _box(HIGHLIGHT.lightened(0.15), INK, 1))
	wear.add_theme_stylebox_override(&"pressed", _box(HIGHLIGHT.darkened(0.1), INK, 1))
	wear.add_theme_stylebox_override(&"focus", _box(Color.TRANSPARENT, INK, 2))
	actions.add_child(wear)
	var worn_chip := PanelContainer.new()
	worn_chip.name = "WornChip"
	worn_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	worn_chip.add_theme_stylebox_override(&"panel", _box(PANEL, DONE, 1, 3))
	actions.add_child(worn_chip)
	var chip_row := HBoxContainer.new()
	chip_row.add_theme_constant_override(&"separation", 3)
	worn_chip.add_child(chip_row)
	chip_row.add_child(_label(WORN_CHIP, 9, INK, true))
	var chip_tick := _texture(TICK, Vector2(7, 7))
	chip_tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip_row.add_child(chip_tick)
	_ui.detail = {"icon": big, "swatch": big_swatch, "name": item_name, "source": source, "line": fun_line,
			"button": wear, "worn": worn_chip}
	return detail


func _toggle(text: String) -> Button:
	var button := TouchHitButton.new()
	button.text = text
	button.toggle_mode = true
	for state: StringName in [&"normal", &"focus"]:
		button.add_theme_stylebox_override(state, _box(PANEL, WOOD, 1, 2))
	button.add_theme_stylebox_override(&"hover", _box(SUB, WOOD, 1, 2))
	for state: StringName in [&"pressed", &"hover_pressed"]:
		button.add_theme_stylebox_override(state, _box(HIGHLIGHT, WOOD, 1, 2))
	return button


## 9 px, the smallest text, is the theme's UiSmall, 10 px its default. The headline sizes of these pages (12, 13, 20 px)
## have no variation in the type scale, so they stay overrides.
func _label(text: String, font_size: int, colour: Color, bold: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	match font_size:
		9:
			label.theme_type_variation = &"UiSmall"
		10:
			pass
		_:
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


func _bar(height: int) -> UiProgressBar:
	var bar := UiProgressBar.new()
	bar.custom_minimum_size.y = height
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar


## The fill of a road row.
func _row_box(fill: Color) -> StyleBoxFlat:
	var box := _box(fill, Color.TRANSPARENT, 0)
	box.content_margin_left = 6
	box.content_margin_right = 6
	return box


func _box(fill: Color, edge: Color, width: int, padding: int = 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_content_margin_all(padding + width)
	return box
