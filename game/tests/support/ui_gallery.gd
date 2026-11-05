extends Control
## Preview-only glue for scenes/tests/ui_gallery.tscn; the sample data lives in the scene.
## The UI scenes hide themselves in _ready, and focus can only be taken at runtime.

const PAGE_SIZE := Vector2i(1280, 720)

@export var samples: Array[Control] = []
@export var focused_sample: Button


func _ready() -> void:
	get_window().content_scale_size = PAGE_SIZE
	for sample in samples:
		sample.show()
	focused_sample.grab_focus()
