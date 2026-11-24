extends SceneTree
## Builds the title screen's backdrop (audit Sprint 3) from the in-game render of existing, approved art: main.tscn
## at 1:1 around gate A, with the HUD, the player and the NPCs hidden. 960x360, one and a half screens wide, so the
## title screen can pan slowly across it. Needs a renderer (not --headless):
##   godot --path game --script res://scripts/ui/title_backdrop_cli.gd
## Output: res://assets/ui/title/title_gate_a_v01.png (manifest docs/art/manifests/ui_title_gate_a_v01.json).

const OUT := "res://assets/ui/title/title_gate_a_v01.png"
const SIZE := Vector2i(960, 360)
## The world point at the centre of the picture: gate A sits in the middle band, clear of the logo and the buttons.
const CENTER := Vector2(-4, 15)


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var view := SubViewport.new()
	view.disable_3d = true
	view.size = SIZE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.snap_2d_transforms_to_pixel = true
	root.add_child(view)
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	view.add_child(main)
	await process_frame
	(main.get_node("HUD") as CanvasLayer).hide()
	(main.get_node("World/NPCs") as CanvasItem).hide()
	var player := main.get_node("World/Player") as Node2D
	var camera := main.get_node("Camera2D") as Camera2D
	# Park the player out of frame; the camera follows the player, so let it go and place it by hand.
	player.global_position = CENTER + Vector2(0, 600)
	player.visible = false
	camera.set(&"target", null)
	camera.global_position = CENTER
	camera.zoom = Vector2.ONE
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var frame := view.get_texture().get_image()
	frame.convert(Image.FORMAT_RGB8)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var error := frame.save_png(ProjectSettings.globalize_path(OUT))
	print("title backdrop: %s %dx%d (%s)" % [OUT, frame.get_width(), frame.get_height(), error_string(error)])
	view.queue_free()
	await process_frame
	quit(0 if error == OK else 1)
