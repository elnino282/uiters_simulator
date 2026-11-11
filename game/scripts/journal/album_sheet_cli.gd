extends SceneTree
## Builds the album picture sheet (PD-035) from the in-game render of existing, approved art: for each shot it
## renders main.tscn at 1:1 with the HUD, the player and the NPCs hidden and crops a 160x96 cell around a world point.
## The building art is split into Y-sorted strips, so no single atlas region shows a landmark; this sheet is the
## atlas the album AtlasTextures cut from. Needs a renderer (not --headless):
##   godot --path game --script res://scripts/journal/album_sheet_cli.gd
## Output: res://assets/ui/album/album_places_v01.png (manifest docs/art/manifests/ui_album_places_v01.json).

const OUT := "res://assets/ui/album/album_places_v01.png"
const CELL := Vector2i(160, 96)
## Album slot order (CHAPTER_1 §4) and the world point each cell is centred on. Slots without a shot stay empty.
const SHOTS: Array[Dictionary] = [
	{"slot": 0, "location": &"loc_toa_e_door", "center": Vector2(-60, -1226)},
	{"slot": 1, "location": &"loc_gate_a_arrival", "center": Vector2(136, -40)},
	{"slot": 2, "location": &"loc_toa_b_door", "center": Vector2(-840, -1490)},
	{"slot": 3, "location": &"loc_toa_c_door", "center": Vector2(-200, -1948)},
	{"slot": 4, "location": &"loc_nha_an_door", "center": Vector2(-1199, -2243)},
	{"slot": 5, "location": &"loc_cafe_voi", "center": Vector2(-482, -2318)},
]
const SLOTS := 6


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var view := SubViewport.new()
	view.disable_3d = true
	view.size = Vector2i(640, 360)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	view.snap_2d_transforms_to_pixel = true
	root.add_child(view)
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	view.add_child(main)
	await process_frame
	(main.get_node("HUD") as CanvasLayer).hide()
	# Pictures of places, not people: the NPCs stand where the shots are taken.
	(main.get_node("World/NPCs") as CanvasItem).hide()
	var player := main.get_node("World/Player") as Node2D
	var camera := main.get_node("Camera2D") as Camera2D
	var sheet := Image.create_empty(CELL.x * SLOTS, CELL.y, false, Image.FORMAT_RGBA8)
	for shot in SHOTS:
		var center: Vector2 = shot["center"]
		# Park the player out of frame; the camera follows the player, so move both to the shot centre.
		player.global_position = center + Vector2(0, 400)
		player.visible = false
		camera.set(&"target", null)
		camera.global_position = center
		camera.zoom = Vector2.ONE
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		var frame := view.get_texture().get_image()
		var origin := Vector2i(320, 180) - CELL / 2
		sheet.blit_rect(frame, Rect2i(origin, CELL), Vector2i(int(shot["slot"]) * CELL.x, 0))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var error := sheet.save_png(ProjectSettings.globalize_path(OUT))
	print("album sheet: %s (%s)" % [OUT, error_string(error)])
	view.queue_free()
	await process_frame
	quit(0 if error == OK else 1)
