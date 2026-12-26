extends SceneTreeTest
## godot --headless --path game --script res://tests/ui_theme_test.gd
## The project UI theme follows docs/art/UI_STYLE.md: pixel font import (Uiters Pixel BMFont, G2f), Vietnamese coverage, type scale,
## colors, styleboxes and four button states; the UI scenes take all styling from it and fit the layout.

const THEME_PATH := "res://assets/ui/ui_theme.tres"
const FONT_DIR := "res://assets/ui/font/"
const BM_FONTS: Array[String] = ["uiters_pixel_regular", "uiters_pixel_bold"]
const TTF_FONTS: Array[String] = ["be_vietnam_pro_medium", "be_vietnam_pro_bold"]
const DIALOGUE_DIR := "res://data/dialogue"
const UI_SCENES: Array[String] = [
	"res://scenes/ui/dialogue_box.tscn",
	"res://scenes/ui/interaction_prompt.tscn",
	"res://scenes/ui/quest_hud.tscn",
	"res://scenes/ui/title_screen.tscn",
	"res://scenes/ui/pause_menu.tscn",
	"res://scenes/ui/journal_screen.tscn",
	"res://scenes/ui/journal_slot.tscn",
	"res://scenes/ui/photo_view.tscn",
	"res://scenes/ui/bag_screen.tscn",
]
const VIETNAMESE := "ĂÂĐÊÔƠƯăâđêôơưÀÁẢÃẠẰẮẲẴẶẦẤẨẪẬÈÉẺẼẸỀẾỂỄỆÌÍỈĨỊÒÓỎÕỌỒỐỔỖỘỜỚỞỠỢÙÚỦŨỤỪỨỬỮỰỲÝỶỸỴàáảãạằắẳẵặầấẩẫậèéẻẽẹềếểễệìíỉĩịòóỏõọồốổỗộờớởỡợùúủũụừứửữựỳýỷỹỵ"
const EXTRA_CHARS := "üÜ₫…"
const PIXEL_ARROW_CHARS := "←→↑↓"
const BODY_SIZE := 10
const SUBHEADING_SIZE := 16
const TITLE_SIZE := 22
const DIALOGUE_HEIGHT := 50.0

var theme: Theme


func run_tests() -> void:
	check_eq(ProjectSettings.get_setting("gui/theme/custom", ""), THEME_PATH, "Project uses the UI theme")
	theme = load(THEME_PATH) as Theme
	check(theme != null, "UI theme loads")
	if theme == null:
		return
	_test_font_import()
	_test_font_and_scale()
	_test_panels()
	_test_buttons()
	_test_focus_rings()
	_test_tabs()
	_test_scenes_have_no_overrides()
	await _test_contrast()
	await _test_large_text()
	await _test_layout()


func _test_font_import() -> void:
	for font_name in BM_FONTS:
		var config := ConfigFile.new()
		check_eq(config.load(FONT_DIR + font_name + ".fnt.import"), OK, font_name + ": font import file loads")
		check_eq(config.get_value("remap", "importer"), "font_data_bmfont", font_name + " is imported as a BMFont")
		check_eq(config.get_value("params", "fallbacks"), [], font_name + " has no fallback font")
		check_eq(config.get_value("params", "compress"), true, font_name + " font data is stored losslessly")
		# Godot embeds the glyph page in the font data and skips importing the PNG as a texture of its own.
		var page := ConfigFile.new()
		check_eq(page.load(FONT_DIR + font_name + ".png.import"), OK, font_name + ": page import file loads")
		check_eq(page.get_value("remap", "importer"), "skip", font_name + " page is embedded in the font, not a texture")
	for font_name in TTF_FONTS:
		var config := ConfigFile.new()
		check_eq(config.load(FONT_DIR + font_name + ".ttf.import"), OK, font_name + ": TTF import file loads")
		check_eq(config.get_value("remap", "importer"), "font_data_dynamic", font_name + " is imported as a dynamic font")
		check_eq(config.get_value("params", "allow_system_fallback"), false, font_name + " disables system fallback")
		check_eq(config.get_value("params", "fallbacks"), [], font_name + " has no fallback font")
		check_eq(config.get_value("params", "compress"), true, font_name + " font data is stored losslessly")
	var body_base := (theme.default_font as FontVariation).base_font if theme.default_font is FontVariation else theme.default_font
	var button_font := theme.get_font(&"font", &"Button")
	var button_base := (button_font as FontVariation).base_font if button_font is FontVariation else button_font
	check(body_base.resource_path.ends_with("be_vietnam_pro_medium.ttf"), "Body uses Be Vietnam Pro Medium")
	check(button_base.resource_path.ends_with("be_vietnam_pro_bold.ttf"), "Buttons use Be Vietnam Pro Bold")
	# Titles moved to Be Vietnam Pro Bold for readable diacritics (owner, 2026-12-05, PD-072 amended); the logo stays pixel.
	for title_type: StringName in [&"UiTitleLabel", &"OnlineHeading", &"MinigameHudBig", &"MinigamePopupBig"]:
		var title_font := theme.get_font(&"font", title_type)
		var title_base := (title_font as FontVariation).base_font if title_font is FontVariation else title_font
		check(title_base.resource_path.ends_with("be_vietnam_pro_bold.ttf"), "%s uses Be Vietnam Pro Bold" % title_type)
	check(theme.get_font(&"font", &"OnlineLogo").resource_path.ends_with("uiters_pixel_bold.fnt"), "Logo uses Uiters Pixel v2 Bold")


func _test_font_and_scale() -> void:
	var font := theme.default_font
	var display_font := theme.get_font(&"font", &"OnlineLogo")
	var title_font := theme.get_font(&"font", &"UiTitleLabel")
	check(font != null, "Theme has a default font")
	if font == null:
		return
	for c in VIETNAMESE + EXTRA_CHARS:
		check(font.has_char(c.unicode_at(0)), "Body font has " + c)
		check(display_font.has_char(c.unicode_at(0)), "Display font has " + c)
		check(title_font.has_char(c.unicode_at(0)), "Title font has " + c)
	for c in PIXEL_ARROW_CHARS:
		check(display_font.has_char(c.unicode_at(0)), "Display font has arrow " + c)
	for file in DirAccess.get_files_at(DIALOGUE_DIR):
		var data := load(DIALOGUE_DIR.path_join(file)) as DialogueData
		for line in data.lines:
			for c in line.speaker + line.text:
				check(font.has_char(c.unicode_at(0)), "Font has '%s' from %s" % [c, file])
	check_eq(theme.default_font_size, BODY_SIZE, "Body size is 10 px logical (high-DPI in canvas_items)")
	check_eq(theme.get_font_size(&"font_size", &"OnlineSubheading"), SUBHEADING_SIZE, "Subheading size is 16 px logical")
	check_eq(theme.get_font_size(&"font_size", &"UiTitleLabel"), TITLE_SIZE, "Title size is 22 px logical")
	check_eq(theme.get_constant(&"line_spacing", &"Label"), 2, "Body line pitch is 18 px")
	check_eq(theme.get_color(&"font_color", &"Label").to_html(false), "3f3f55", "Body text color")
	check_eq(theme.get_color(&"font_color", &"UiMetaLabel").to_html(false), "674c3b", "Secondary text color")
	check_eq(theme.get_color(&"font_color", &"UiSpeakerLabel").to_html(false), "222034", "Speaker text color")
	check_eq(theme.get_color(&"font_color", &"UiInkLabel").to_html(false), "222034", "Ink text color")
	var placeholder := theme.get_color(&"font_placeholder_color", &"LineEdit")
	var ph_ratio := ContrastSupport.ratio(placeholder, ContrastSupport.PAPER)
	check(ph_ratio >= ContrastSupport.MIN_RATIO, "LineEdit placeholder contrast %.2f:1 >= %.1f:1 on paper" % [ph_ratio, ContrastSupport.MIN_RATIO])
	check_eq(theme.get_constant(&"separation", &"UiHudRows"), 2, "HUD rows keep the 18 px line pitch")
	for variation: StringName in [&"UiVStackTight", &"UiHStackTight"]:
		check_eq(theme.get_constant(&"separation", variation), 4, "Tight gap: " + variation)
	for variation: StringName in [&"UiVStackLoose", &"UiHStackLoose"]:
		check_eq(theme.get_constant(&"separation", variation), 8, "Loose gap: " + variation)
	check_eq(theme.get_constant(&"h_separation", &"UiGridTight"), 4, "Grid column gap")
	check_eq(theme.get_constant(&"v_separation", &"UiGridTight"), 4, "Grid row gap")
	# UI-03: the small step of the type scale, for any control (base Control, so a Button keeps its own look).
	check_eq(theme.get_font_size(&"font_size", &"UiSmall"), 9, "UiSmall is 9 px")
	for type in theme.get_type_list():
		if theme.has_font_size(&"font_size", type):
			check(theme.get_font_size(&"font_size", type) >= 9, "No text under 9 px: %s (PX-13)" % type)
	check(theme.get_type_variation_base(&"UiSmall") == &"Control", "UiSmall is a variation of Control")
	check_eq(theme.get_font_size(&"font_size", &"EmoteSlot"), 16, "The chat's emoji slots are 16 px")


func _test_panels() -> void:
	_check_box(theme.get_stylebox(&"panel", &"PanelContainer"), "eee5cf", "222034", 1, "Panel outer line")
	_check_box(theme.get_stylebox(&"panel", &"UiFrame"), "eee5cf", "674c3b", 3, "Panel wood frame")
	_check_box(theme.get_stylebox(&"normal", &"UiHudLabel"), "eee5cf", "674c3b", 4, "HUD panel")
	_check_box(theme.get_stylebox(&"normal", &"UiTagLabel"), "eee5cf", "222034", 1, "Paper tag")
	_check_box(theme.get_stylebox(&"normal", &"UiSpeakerLabel"), "e5ac69", "222034", 1, "Speaker tag")
	var outline := theme.get_stylebox(&"panel", &"UiOutline") as StyleBoxFlat
	check(outline != null and not outline.draw_center, "Outline draws only its border")
	# Tooltips: the paper panel with the ink line, and the text they get from the theme reads on it.
	_check_box(theme.get_stylebox(&"panel", &"TooltipPanel"), "eee5cf", "222034", 1, "Tooltip panel")
	var tip := Label.new()
	tip.theme_type_variation = &"TooltipLabel"
	root.add_child(tip)
	var tip_color := tip.get_theme_color(&"font_color")
	var paper := (theme.get_stylebox(&"panel", &"TooltipPanel") as StyleBoxFlat).bg_color
	check(_contrast(tip_color, paper) >= 4.5, "Tooltip text reads on its panel (%s, %.2f:1)" % [tip_color.to_html(false), _contrast(tip_color, paper)])
	tip.free()


func _test_buttons() -> void:
	_check_box(theme.get_stylebox(&"normal", &"Button"), "dfbf8a", "222034", 1, "Button normal")
	_check_box(theme.get_stylebox(&"hover", &"Button"), "e5ac69", "222034", 1, "Button hover")
	_check_box(theme.get_stylebox(&"pressed", &"Button"), "c49a6c", "222034", 1, "Button pressed")
	_check_box(theme.get_stylebox(&"disabled", &"Button"), "c7c7b3", "9b9c91", 1, "Button locked")
	check_eq(theme.get_color(&"font_color", &"Button").to_html(false), "3f3f55", "Button text")
	check_eq(theme.get_color(&"font_focus_color", &"Button").to_html(false), "222034", "Button focus text")
	check_eq(theme.get_color(&"font_hover_color", &"Button").to_html(false), "222034", "Button hover text")
	check_eq(theme.get_color(&"font_pressed_color", &"Button").to_html(false), "222034", "Button pressed text")
	check_eq(theme.get_color(&"font_disabled_color", &"Button").to_html(false), "696a6a", "Button locked text")
	var normal := theme.get_stylebox(&"normal", &"Button")
	var pressed := theme.get_stylebox(&"pressed", &"Button")
	check_eq(pressed.content_margin_top - normal.content_margin_top, 1.0, "Pressed label moves down 1 px")


## A11Y-01: keyboard focus is a 1 px ink ring drawn over the button's state, never empty and never the hover look, so the
## focused control stays visible and tells itself apart from the one under the mouse.
func _test_focus_rings() -> void:
	var types: Array[StringName] = [&"LineEdit"]
	for type in theme.get_type_list():
		var base := StringName(type)
		while theme.get_type_variation_base(base) != &"":
			base = theme.get_type_variation_base(base)
		if base == &"Button":
			types.append(StringName(type))
	for required: StringName in [&"Button", &"OnlineButton", &"OnlinePrimary", &"AvatarSlotButton", &"AvatarSwatch", &"EmoteSlot"]:
		check(types.has(required), "%s is a Button variant of the theme" % required)
	for type in types:
		var control: Control = LineEdit.new() if type == &"LineEdit" else Button.new()
		if type != &"LineEdit" and type != &"Button":
			control.theme_type_variation = type
		root.add_child(control)
		var focus := control.get_theme_stylebox(&"focus")
		var other := control.get_theme_stylebox(&"normal" if control is LineEdit else &"hover")
		check(focus != null and not focus is StyleBoxEmpty, "%s has a visible focus style" % type)
		check(focus != other, "%s focus differs from %s" % [type, "normal" if control is LineEdit else "hover"])
		var flat := focus as StyleBoxFlat
		check(flat != null and not flat.draw_center, "%s focus is a ring drawn over the state" % type)
		if flat != null:
			check_eq(flat.border_color.to_html(false), "222034", type + " focus ring is ink")
			for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				check_eq(flat.get_border_width(side), 1, type + " focus ring is 1 px")
		control.free()
	# Inside the button's own 1 px outline with a pixel of its state between; the colour swatch fills its inside, so its
	# ring sits just outside it instead.
	check_eq((theme.get_stylebox(&"focus", &"Button") as StyleBoxFlat).get_expand_margin(SIDE_TOP), -2.0, "The ring sits 2 px inside the edge")
	check_eq((theme.get_stylebox(&"focus", &"AvatarSwatch") as StyleBoxFlat).get_expand_margin(SIDE_TOP), 2.0, "The swatch ring sits 2 px outside it")


func _test_tabs() -> void:
	_check_tab(&"tab_selected", "eee5cf", "222034", "Selected tab")
	_check_tab(&"tab_unselected", "dfbf8a", "222034", "Unselected tab")
	_check_tab(&"tab_hovered", "e5ac69", "222034", "Hovered tab")
	_check_tab(&"tab_disabled", "c7c7b3", "9b9c91", "Locked tab")
	check_eq(theme.get_stylebox(&"tab_selected", &"TabBar").get_expand_margin(SIDE_BOTTOM), 4.0, "Selected tab covers the 4 px panel frame")
	check_eq(theme.get_color(&"font_selected_color", &"TabBar").to_html(false), "3f3f55", "Selected tab text")
	check_eq(theme.get_color(&"font_unselected_color", &"TabBar").to_html(false), "3f3f55", "Unselected tab text")
	check_eq(theme.get_color(&"font_hovered_color", &"TabBar").to_html(false), "222034", "Hovered tab text")
	check_eq(theme.get_color(&"font_disabled_color", &"TabBar").to_html(false), "696a6a", "Locked tab text")


func _test_scenes_have_no_overrides() -> void:
	for path in UI_SCENES:
		check(not FileAccess.get_file_as_string(path).contains("theme_override"), "No theme overrides in " + path)


## PX-13: in every screen of the UI and the minigames, text reads at 4.5:1 or better on the box it stands on. Light text
## without a box stands on the game's picture or a dark cover and is left out, as is the printed student card.
func _test_contrast() -> void:
	# These take their colour from the script when they have something to say (light on the ink of their box).
	var coloured_later: Array[StringName] = [&"Phase", &"Turn"]
	var low := PackedStringArray()
	var measured := 0
	for path in _scenes("res://scenes/ui") + _scenes("res://scenes/minigames"):
		var screen := (load(path) as PackedScene).instantiate()
		root.add_child(screen)
		await process_frame
		for node in screen.find_children("*", "Label", true, false):
			var label := node as Label
			var colour := label.get_theme_color(&"font_color")
			var behind := ContrastSupport.background(label)
			if label.get_parent() is StudentCard or label.name in coloured_later \
					or (behind.is_equal_approx(ContrastSupport.PAPER) and colour.get_luminance() > 0.5):
				continue
			measured += 1
			if ContrastSupport.ratio(colour, behind) < ContrastSupport.MIN_RATIO:
				low.append("%s %s: %s on %s" % [path.get_file(), screen.get_path_to(label), colour.to_html(false), behind.to_html(false)])
		screen.queue_free()
		await process_frame
	check(measured > 500, "The screens' text is measured (%d labels)" % measured)
	check(low.is_empty(), "All of it reads at 4.5:1 (%s)" % "\n".join(low))


func _scenes(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".tscn"):
			out.append(dir.path_join(file))
	for child in DirAccess.get_directories_at(dir):
		out.append_array(_scenes(dir.path_join(child)))
	return out


## Cài đặt › Cỡ chữ at Lớn (UiTextSize): 12 px, and the quest card, every line and every choice still fit.
func _test_large_text() -> void:
	UiTextSize.large = true
	var ui := Control.new()
	ui.size = Vector2(640, 360)
	root.add_child(ui)
	var hud := (load(UI_SCENES[2]) as PackedScene).instantiate() as QuestHud
	ui.add_child(hud)
	hud.fit_text()
	hud.show()
	for file in DirAccess.get_files_at("res://data/quests"):
		var quest := load("res://data/quests".path_join(file)) as QuestDefinition
		for objective in quest.objectives if quest != null else []:
			hud.text = "Sáng · Nhiệm vụ\n%s\n• %s" % [quest.title, objective.description]
			await process_frame
			check(hud.size.x == QuestHud.CARD_WIDTH_LARGE and hud.size.y <= 80.0, "The step fits the wider card: %s (%s)" % [objective.description, hud.size])
	var box := (load(UI_SCENES[0]) as PackedScene).instantiate() as DialogueBox
	ui.add_child(box)
	box.fit_text()
	check_eq((box.get_node("%Text") as Label).get_theme_font_size(&"font_size"), 12, "Lớn is 12 px")
	var runner := DialogueRunner.new(GameState.new())
	box.bind(runner)
	for file in DirAccess.get_files_at(DIALOGUE_DIR):
		var data := load(DIALOGUE_DIR.path_join(file)) as DialogueData
		for line in data.lines:
			if line.choices.is_empty():
				continue
			box._open_choices(line.choices)
			for button in box.choice_buttons():
				check(button.get_combined_minimum_size().x <= DialogueBox.CHOICE_WIDTH_LARGE, "A choice fits its row: %s" % button.text)
			box._close_choices()
	box._text.text = "Chữ dài để chia trang. ".repeat(40)
	box.show()
	box._text.max_lines_visible = DialogueBox.MAX_LINES
	await ticks(2)
	check(box.get_global_rect().position.y >= 0.0 and box.get_global_rect().end.y <= 360.0, "Three lines stay on the screen (%s)" % box.get_rect())
	ui.free()
	UiTextSize.large = false


func _test_layout() -> void:
	var ui := Control.new()
	ui.size = Vector2(640, 360)
	root.add_child(ui)
	var hud := (load(UI_SCENES[2]) as PackedScene).instantiate() as QuestHud
	ui.add_child(hud)
	hud.text = "Nhiệm vụ: Ngày đầu đến trường\n• Quay lại cổng gặp An"
	hud.show()
	var prompt := (load(UI_SCENES[1]) as PackedScene).instantiate() as InteractionPrompt
	ui.add_child(prompt)
	prompt.text = "[E] Nói chuyện với Bình"
	prompt.show()
	var box := (load(UI_SCENES[0]) as PackedScene).instantiate() as DialogueBox
	ui.add_child(box)
	box.show()
	await process_frame
	await process_frame
	check_eq(hud.get_rect(), Rect2(8, 8, 320, 50), "HUD sits at the safe margin with two lines")
	check_eq(prompt.position.x, roundf(prompt.position.x), "Prompt stays on whole pixels")
	check_eq(box.get_rect(), Rect2(8, 302, 624, DIALOGUE_HEIGHT), "Dialogue box sits at the safe margin")
	var text := box.get_node("%Text") as Label
	for file in DirAccess.get_files_at(DIALOGUE_DIR):
		var data := load(DIALOGUE_DIR.path_join(file)) as DialogueData
		for line in data.lines:
			text.text = line.text
			await process_frame
			await process_frame
			check_eq(box.size.y, DIALOGUE_HEIGHT, "Line fits the dialogue box: " + line.text)
	await _test_gate_dialogue(box)
	ui.free()


## The themed box shows the gate conversations line by line through a real DialogueRunner.
func _test_gate_dialogue(box: DialogueBox) -> void:
	box.hide()
	var state := GameState.new()
	var runner := DialogueRunner.new(state)
	box.bind(runner)
	await _play_gate_lines(box, runner, "gate_no_card", 2)
	state.has_admission_letter = false
	await _play_gate_lines(box, runner, "gate_refused", 2)


func _play_gate_lines(box: DialogueBox, runner: DialogueRunner, id: String, count: int) -> void:
	var data := load(DIALOGUE_DIR.path_join(id + ".tres")) as DialogueData
	check(runner.start(data, &"npc_gate_guard"), id + " starts")
	var shown := 0
	while runner.is_active():
		await process_frame
		await process_frame
		check(box.visible, "%s line %d shows the box" % [id, shown + 1])
		check_eq((box.get_node("%Speaker") as Label).text, "Bảo vệ", id + " shows the speaker")
		check_eq((box.get_node("%Text") as Label).text, runner.current_line().text, id + " shows the line")
		check_eq(box.get_rect(), Rect2(8, 302, 624, DIALOGUE_HEIGHT), id + " keeps the box layout")
		# A line with choices (PR 1.2) takes the first one; its reply is shown in the same themed box.
		if not runner.current_choices().is_empty():
			count += runner.current_choices()[0].reply.size()
			runner.choose(0)
		else:
			runner.advance()
		shown += 1
	check_eq(shown, count, id + " shows every line, with the reply of a choice")
	check(not box.visible and not runner.is_active(), id + " closes after %d lines" % count)


## Tabs stand on the panel's top line, so they have no bottom border of their own.
func _check_tab(style: StringName, bg: String, border: String, label: String) -> void:
	var flat := theme.get_stylebox(style, &"TabBar") as StyleBoxFlat
	check(flat != null, label + " is a StyleBoxFlat")
	if flat == null:
		return
	check_eq(flat.bg_color.to_html(false), bg, label + " background")
	check_eq(flat.border_color.to_html(false), border, label + " border")
	check_eq(flat.get_border_width(SIDE_TOP), 1, label + " top border")
	check_eq(flat.get_border_width(SIDE_BOTTOM), 0, label + " has no bottom border")
	check(not flat.anti_aliasing, label + " is not antialiased")


func _check_box(box: StyleBox, bg: String, border: String, width: int, label: String) -> void:
	var flat := box as StyleBoxFlat
	check(flat != null, label + " is a StyleBoxFlat")
	if flat == null:
		return
	check_eq(flat.bg_color.to_html(false), bg, label + " background")
	check_eq(flat.border_color.to_html(false), border, label + " border")
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		check_eq(flat.get_border_width(side), width, label + " border width")
	check(not flat.anti_aliasing, label + " is not antialiased")
	check_eq(flat.get_corner_radius(CORNER_TOP_LEFT), 0, label + " has square corners")


## WCAG contrast ratio of two opaque colours.
static func _contrast(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _luminance(c: Color) -> float:
	var lin := c.srgb_to_linear()
	return 0.2126 * lin.r + 0.7152 * lin.g + 0.0722 * lin.b
