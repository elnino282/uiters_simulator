extends Control
## Preview-only glue for scenes/tests/ui_gallery.tscn. The samples live in the scenes under
## scenes/tests/gallery/, which reveal themselves; focus can only be taken at runtime.

const PAGE_SIZE := Vector2i(1920, 1080)

## The preview scenes on this page. Each lists its own `samples`.
@export var previews: Array[Control] = []
@export var focused_sample: Button


func _ready() -> void:
	get_window().content_scale_size = PAGE_SIZE
	focused_sample.grab_focus()
