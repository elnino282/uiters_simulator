@tool
extends Node2D
## Draws the Phase 01 top-down render (campus_topdown.png) behind the generated layout.
## The node's transform is written by the re-import tool from the documented image→world mapping
## (CampusCoordinateConverter.image_transform), never aligned by eye.
## The image lives under res://references/ (.gdignore: not imported, not exported), so it is loaded
## from disk at run time in the editor or a desktop run and is simply absent in Web exports.
## Display only: no collision, no influence on gameplay. The texture is never saved into the scene.

@export_file("*.png") var image_path: String = "res://references/campus_3d/campus_topdown.png":
	set(value):
		image_path = value
		_load_texture()
@export var overlay_visible: bool = true:
	set(value):
		overlay_visible = value
		visible = value
@export_range(0.0, 1.0, 0.01) var opacity: float = 0.6:
	set(value):
		opacity = clampf(value, 0.0, 1.0)
		modulate.a = opacity

var _texture: Texture2D
var load_error: String = ""


func _ready() -> void:
	visible = overlay_visible
	modulate.a = opacity
	_load_texture()


func _load_texture() -> void:
	_texture = null
	load_error = ""
	var path := ProjectSettings.globalize_path(image_path)
	if not FileAccess.file_exists(path):
		load_error = "Reference image not found: %s (expected in editor/desktop runs only)" % image_path
		queue_redraw()
		return
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		load_error = "Cannot decode %s" % image_path
	else:
		_texture = ImageTexture.create_from_image(image)
	queue_redraw()


func has_texture() -> bool:
	return _texture != null


func texture_size() -> Vector2i:
	return _texture.get_size() if _texture else Vector2i.ZERO


func _draw() -> void:
	# Drawn in image pixel space; the node transform maps pixels to Godot 2D.
	if _texture != null:
		draw_texture(_texture, Vector2.ZERO)
