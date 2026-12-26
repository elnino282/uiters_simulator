class_name MinigamePauseButton
extends Button
## The same key as the multi-touch HUD, with native Button input and a possibly larger hit area.

const FACE_SIZE := Vector2(44, 44)

var highlighted: bool = false:
	set(value):
		highlighted = value
		queue_redraw()


func _ready() -> void:
	var empty := StyleBoxEmpty.new()
	for style: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		add_theme_stylebox_override(style, empty)


func _draw() -> void:
	var bg := TouchActionButton.PRESSED if is_pressed() else TouchActionButton.FACE
	TouchActionButton.draw_face(self, Rect2(((size - FACE_SIZE) * 0.5).floor(), FACE_SIZE),
			Color("e5ac69") if highlighted else bg)
	TouchActionButton.draw_caption(self, text)
