extends SceneTreeTest
## godot --headless --path game --script res://tests/scene_load_test.gd
## Every .tscn under res://scenes loads and instantiates; the main scene keeps the inherited paths
## that gameplay additions depend on (PD-017); project settings the gameplay layer relies on exist.
## Every text and tooltip a scene sets has its glyphs in the font that draws it (a missing one is a box on Web),
## and none holds an English word a player used to see (L10N-01). No LineEdit opens Godot's English context menu (L10N-02).

const ROOT := "res://scenes"
const UI_GALLERY := "res://scenes/tests/ui_gallery.tscn"
## English words that were shown to players and now read in Vietnamese (case matters: "online" inside a Vietnamese
## sentence is a loanword the game keeps).
const ENGLISH_WORDS: Array[String] = ["PERFECT", "GOOD", "MISS", "Combo", "Smash", "Online", "Offline"]

## A script error ends a coroutine silently, so the summary alone cannot prove the section finished.
var _gallery_done: bool = false
var _english := RegEx.create_from_string("\\b(%s)\\b" % "|".join(ENGLISH_WORDS))
var _line_edits: int = 0


func run_tests() -> void:
	var paths := PackedStringArray()
	_collect(ROOT, paths)
	check(paths.size() >= 25, "Found the project's scenes (%d)" % paths.size())
	check(_english.search("Combo x0") != null and _english.search("Chuỗi x0") == null, "The English word check finds a listed word only")
	for path in paths:
		var packed := load(path) as PackedScene
		check(packed != null, "Loads: " + path)
		if packed == null:
			continue
		var node := packed.instantiate()
		check(node != null, "Instantiates: " + path)
		if node != null:
			_check_glyphs(node, path)
			if path.begins_with("res://scenes/minigames/"):
				for button: Button in node.find_children("Pause*", "Button"):
					if button.name in [&"Pause", &"PauseButton"]:
						check(button is MinigamePauseButton and button.text == "II" and button.size.x >= 44.0
								and button.size.x == button.size.y, "%s: square II pause key" % path)
			node.free()
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	for node_path in ["World", "World/Player", "HUD", "SpawnPoint", "Camera2D", "LevelFacade"]:
		check(main.get_node_or_null(node_path) != null, "The campus level keeps node " + node_path)
	for node_path in ["World/ToaADoor", "World/Spawns/toa_a_door", "World/ToaABackDoor", "World/Spawns/toa_a_back_door", "World/BasketballCourts/Court1", "World/BasketballCourts/Court2"]:
		check(main.get_node_or_null(node_path) != null, "The campus level keeps node " + node_path)
	main.free()
	var interior := (load("res://scenes/levels/toa_a/toa_a_f1.tscn") as PackedScene).instantiate()
	for node_path in ["LevelFacade", "World/Player", "World/Player/FloorCamera", "World/NPCs", "World/Piano", "Locations", "Spawns/entrance", "Spawns/back_door", "ExitDoor", "BackDoor"]:
		check(interior.get_node_or_null(node_path) != null, "The Tòa A interior has node " + node_path)
	interior.free()
	var shell := (load(TitleScreen.GAME_SCENE) as PackedScene).instantiate()
	for node_path in ["LevelHost", "Gameplay", "Net", "HUD/PauseMenu"]:
		check(shell.get_node_or_null(node_path) != null, "The shell has " + node_path)
	shell.free()
	check(_line_edits >= 6, "Found the scenes' text fields (%d)" % _line_edits)
	await _test_compose_bar()
	check(InputMap.has_action(&"interact"), "InputMap has the interact action")
	check_eq(ProjectSettings.get_setting("layer_names/2d_physics/layer_3", ""), "interaction", "Physics layer 3 is named interaction")
	await _test_ui_gallery(paths)
	check(_gallery_done, "UI gallery section ran to the end")
	check(InputMap.has_action(&"pause"), "InputMap has the pause action")


## The UI preview page shows every sample at once, with the real scenes at their in-game size.
func _test_ui_gallery(paths: PackedStringArray) -> void:
	check(paths.has(UI_GALLERY), "UI gallery is among the walked scenes")
	var gallery := (load(UI_GALLERY) as PackedScene).instantiate() as Control
	check_eq(gallery.theme.resource_path, "res://assets/ui/ui_theme.tres", "UI gallery uses the project theme")
	root.add_child(gallery)
	await process_frame
	await process_frame
	var previews: Array = gallery.get("previews")
	check_eq(previews.size(), 4, "UI gallery holds the four preview scenes (online screens since G2b)")
	for preview: Control in previews:
		var samples: Array = preview.get("samples")
		check(not samples.is_empty(), preview.name + " lists its samples")
		for sample: Control in samples:
			check(sample.is_visible_in_tree(), "UI gallery shows " + sample.name)
			check(gallery.get_global_rect().encloses(sample.get_global_rect()), sample.name + " stays on the page")
	var hud := gallery.get_node("HudPreview/QuestHud") as QuestHud
	check_eq(hud.get_rect(), Rect2(8, 8, 320, 68), "Three-line quest HUD grows by one 18 px line")
	var long_box := gallery.get_node("DialoguePreview/ScreenLong/DialogueLong") as DialogueBox
	check_eq(long_box.get_rect(), Rect2(8, 284, 624, 68), "Three-line dialogue grows upward by 18 px")
	check_eq((long_box.get_node("%Text") as Label).get_line_count(), 3, "Long sample wraps to three lines")
	for path in ["DialoguePreview/ScreenShort/DialogueShort", "DialoguePreview/ScreenMarks/DialogueMarks"]:
		check_eq((gallery.get_node(path) as Control).get_rect(), Rect2(8, 302, 624, 50), path + " keeps the box layout")
	check(not paused, "Previewing the pause menu leaves the tree running")
	check((gallery.get_node("ScreenWidgets/ButtonFocus") as Button).has_focus(), "Focus sample holds focus")
	check((gallery.get_node("ScreenWidgets/ButtonPressed") as Button).button_pressed, "Pressed sample stays down")
	check((gallery.get_node("ScreenWidgets/ButtonLocked") as Button).disabled, "Locked sample is disabled")
	check_eq((gallery.get_node("ScreenWidgets/Tabs") as TabBar).tab_count, 2, "Tab sample has two entries")
	gallery.free()
	_gallery_done = true


## Labels, buttons, rich text, line edit placeholders and tooltips. The scene is not in the tree, but a Control
## finds its theme once parented, so the fonts are the ones the game uses. Text set by scripts is not covered.
func _check_glyphs(node: Node, path: String) -> void:
	var control := node as Control
	if control != null:
		var texts: Array = [[control.tooltip_text, control.get_theme_font(&"font", &"TooltipLabel")]]
		if control is Label:
			var settings := (control as Label).label_settings
			var font := settings.font if settings != null and settings.font != null else control.get_theme_font(&"font")
			texts.append([(control as Label).text, font])
		elif control is Button:
			texts.append([(control as Button).text, control.get_theme_font(&"font")])
		elif control is RichTextLabel:
			texts.append([(control as RichTextLabel).text, control.get_theme_font(&"normal_font")])
		elif control is LineEdit:
			texts.append([(control as LineEdit).placeholder_text, control.get_theme_font(&"font")])
		for pair: Array in texts:
			var missing := _missing_glyphs(pair[1], pair[0])
			if not missing.is_empty():
				check(false, "%s: %s draws '%s' without %s" % [path, node.name, pair[0], missing])
			if _english.search(pair[0]) != null:
				check(false, "%s: %s shows English '%s'" % [path, node.name, pair[0]])
		if control is LineEdit:
			_line_edits += 1
			if (control as LineEdit).context_menu_enabled:
				check(false, "%s: %s opens the English context menu" % [path, node.name])
	for child in node.get_children():
		_check_glyphs(child, path)


## The touch compose bar builds its own field in code, out of reach of the scene walk.
func _test_compose_bar() -> void:
	var bar := TouchComposeBar.new()
	root.add_child(bar)
	await process_frame
	var fields := bar.find_children("*", "LineEdit", true, false)
	check(fields.size() == 1 and not (fields[0] as LineEdit).context_menu_enabled, "The touch compose bar's field has no context menu")
	bar.free()


func _missing_glyphs(font: Font, text: String) -> String:
	var missing := ""
	for c in text:
		if c.unicode_at(0) >= 32 and not font.has_char(c.unicode_at(0)):
			missing += c
	return missing


func _collect(dir_path: String, out: PackedStringArray) -> void:
	for file in DirAccess.get_files_at(dir_path):
		if file.ends_with(".tscn"):
			out.append(dir_path.path_join(file))
	for sub in DirAccess.get_directories_at(dir_path):
		_collect(dir_path.path_join(sub), out)
