class_name ContrastSupport
extends RefCounted
## Text contrast of a screen (UI_STYLE §2): every visible label against the flat box it is drawn on.

## WCAG 2 AA for normal text.
const MIN_RATIO := 4.5
const PAPER := Color("eee5cf")


## Checks every visible label under `page`, except those under a node of `skip` (pictures with their own colours).
static func check_text(test: SceneTreeTest, page: Node, what: String, skip: Array = []) -> void:
	for node in page.find_children("*", "Label", true, false):
		var label := node as Label
		if label.text.is_empty() or not label.is_visible_in_tree() or skip.any(func(s: Node) -> bool: return s.is_ancestor_of(label)):
			continue
		var found := ratio(label.get_theme_color(&"font_color"), background(label))
		test.check(found >= MIN_RATIO, "%s: '%s' reads well (%.2f:1)" % [what, label.text, found])


static func ratio(a: Color, b: Color) -> float:
	var light := maxf(_luminance(a), _luminance(b))
	var dark := minf(_luminance(a), _luminance(b))
	return (light + 0.05) / (dark + 0.05)


## The colour behind `control`: the nearest filled box of itself or its ancestors; paper for a textured panel or none.
static func background(control: Control) -> Color:
	var node: Node = control
	while node is Control:
		var box: StyleBox = null
		if node is Label:
			box = (node as Label).get_theme_stylebox(&"normal")
		elif node is PanelContainer or node is Panel:
			box = (node as Control).get_theme_stylebox(&"panel")
		elif node is Button:
			box = (node as Button).get_theme_stylebox(&"pressed" if (node as Button).button_pressed else &"normal")
		if box is StyleBoxTexture:
			return PAPER
		if box is StyleBoxFlat and (box as StyleBoxFlat).draw_center and (box as StyleBoxFlat).bg_color.a > 0.0:
			return (box as StyleBoxFlat).bg_color
		node = node.get_parent()
	return PAPER


static func _luminance(colour: Color) -> float:
	var linear := colour.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b
