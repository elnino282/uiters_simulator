class_name MenuScreensTest
extends SceneTreeTest
## Base of the suites of the versus menu screens (basketball, head football): opens a screen of `dir`, clicks it, and
## checks its layout and copy.

const SCREEN := Rect2(0, 0, 640, 360)
const SAFE := Rect2(8, 8, 624, 344)
const BOLD := [&"OnlineTitle", &"OnlineOnDark"]

## The folder of the suite's screens; set it first in run_tests().
var dir: String = ""


## `figma` false: a screen with no Figma frame yet (it says so in its metadata).
func _open(scene: String, figma: bool = true) -> Control:
	var screen := (load(dir + scene + ".tscn") as PackedScene).instantiate() as Control
	root.add_child(screen)
	await ticks(2)
	check_eq(screen.size, SCREEN.size, "%s fills the 640x360 screen" % screen.name)
	var meta := str(screen.get_meta(&"figma", ""))
	check(meta.begins_with("x5P1rmDvcDGn8Jp3A7Yxiz ") if figma else meta.begins_with("No frame yet"), "%s names its Figma node" % screen.name)
	return screen


func _close(screen: Control) -> void:
	screen.queue_free()
	await ticks(1)


func _focused() -> Control:
	return root.gui_get_focus_owner()


## A real left click in the middle of `control`.
func _click(control: Control) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = control.get_global_rect().get_center()
		root.push_input(click, true)
		await ticks(1)


func _fits(control: Control) -> bool:
	var font := control.get_theme_font(&"font")
	var size := control.get_theme_font_size(&"font_size")
	var room := control.size.x - control.get_theme_stylebox(&"normal").get_minimum_size().x
	return font.get_string_size(control.get("text"), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= room + 0.5


## Copy, inside the screen (panels in the safe margin, on whole pixels) and fitting text of a screen.
func _check_screen(screen: Control, copy: Dictionary, label: String) -> void:
	for path: String in copy:
		check_eq(screen.get_node(path).get("text"), copy[path], "%s copy: %s" % [label, path])
	for node in screen.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		var rect := control.get_global_rect()
		check(SCREEN.encloses(rect), "%s: %s stays inside the screen (%s)" % [label, screen.get_path_to(node), rect])
		if control is PanelContainer:
			check(SAFE.encloses(rect) and rect.position == rect.position.round() and rect.size == rect.size.round(),
					"%s: %s stays in the safe margin on whole pixels (%s)" % [label, screen.get_path_to(node), rect])
		if not (control is Label or control is Button) or str(control.get("text")).is_empty():
			continue
		if control is Label and (control as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
			var around := (control.get_parent() as Control).get_global_rect()
			check(around.grow(0.5).encloses(rect), "%s wrapped text stays in its panel: %s" % [label, node.name])
		elif control is Label and (control as Label).clip_text:
			check(text_width(control.get("text"), control.theme_type_variation in BOLD) <= control.size.x + 0.5,
					"%s text is not clipped: %s '%s'" % [label, node.name, control.get("text")])
		else:
			check(_fits(control), "%s text fits: %s '%s'" % [label, node.name, control.get("text")])
