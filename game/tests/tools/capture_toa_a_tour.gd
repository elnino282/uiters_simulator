extends SceneTree
## The Tòa A floor 1 walk of the owner's videos, frame by frame on the real level scene (needs a real renderer, not
## --headless):
##   godot --path game --script res://tests/tools/capture_toa_a_tour.gd -- --out <absolute dir>
## Writes one 640x360 frame (zoom 1) per moment of the videos, named after the still it compares with
## (game/references/uit_toa_a_video_v01/), with the player standing there and the camera held inside the floor as in
## play (docs/CAMPUS_REFERENCE.md, Tòa A floor 1).

const SCENE_PATH := "res://scenes/levels/toa_a/toa_a_f1.tscn"
const FRAME := Vector2i(640, 360)
const DRAWN := Rect2(0, 0, 1600, 704)
## still -> where the player stands.
const STOPS := {
	"v1_t0008s": Vector2(800, 640),
	"v1_t0011s": Vector2(800, 560),
	"v1_t0017s": Vector2(1180, 620),
	"v1_t0028s": Vector2(1376, 520),
	"v1_t0030s": Vector2(1440, 620),
	"v1_t0040s": Vector2(1528, 420),
	"v1_t0063s": Vector2(1528, 140),
	"v1_t0070s": Vector2(1420, 110),
	"v1_t0083s": Vector2(560, 110),
	"v1_t0090s": Vector2(880, 500),
	"v1_t0093s": Vector2(200, 110),
	"v1_t0104s": Vector2(64, 240),
	"v1_t0112s": Vector2(140, 500),
	"photo_3": Vector2(250, 580),
	"photo_4": Vector2(384, 520),
	"v2_t0010s": Vector2(480, 620),
	"v2_t0021s": Vector2(664, 520),
	"v2_t0024s": Vector2(600, 300),
}


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var k := args.find("--out")
	var out_dir := args[k + 1] if k >= 0 and k + 1 < args.size() else ProjectSettings.globalize_path("res://../audit/toa_a_tour")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var level := (load(SCENE_PATH) as PackedScene).instantiate() as Node2D
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.size = FRAME
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.snap_2d_transforms_to_pixel = true
	root.add_child(vp)
	vp.add_child(level)
	var cam := Camera2D.new()
	vp.add_child(cam)
	for i in 3:
		await process_frame
	cam.make_current()
	var player := level.get_node("World/Player") as Node2D
	var half := Vector2(FRAME) / 2.0
	for still in STOPS:
		var at: Vector2 = STOPS[still]
		player.global_position = at
		cam.global_position = (at + Vector2(0, -24)).clamp(DRAWN.position + half, DRAWN.end - half).round()
		for i in 20:
			await physics_frame
		for i in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := out_dir.path_join("%s.png" % still)
		var err := vp.get_texture().get_image().save_png(path)
		if err != OK:
			push_error("%s: %s" % [path, error_string(err)])
	print("%d frames in %s" % [STOPS.size(), out_dir])
	quit(0)
