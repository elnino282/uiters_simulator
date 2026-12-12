extends SceneTree
## The Tòa B floor G walk of the owner's videos, frame by frame on the real level scene (needs a real renderer, not
## --headless):
##   godot --path game --script res://tests/tools/capture_toa_b_tour.gd -- --out <absolute dir>
## Append --f1 to capture the stage-facing classroom corridor instead.
## Writes one 640x360 frame (zoom 1) per moment of the videos, named after the still it compares with
## (game/references/uit_toa_b_g_video_v01/), with the player standing there and the camera held inside the floor as
## in play (docs/CAMPUS_REFERENCE.md, Tòa B interior floors).

const SCENE := "res://scenes/levels/toa_b/toa_b_g.tscn"
const FRAME := Vector2i(640, 360)
const DRAWN := Rect2(0, 0, 1536, 480)
## still -> where the player stands (VIDEO_ROUTE of game/art_source/toa_b_interior_v01/toa_b_g.py).
const STOPS := {
	"v1_t0007s": Vector2(1208, 432),
	"v1_t0013s": Vector2(1260, 330),
	"v1_t0019s": Vector2(1150, 200),
	"v1_t0028s": Vector2(1410, 150),
	"v1_t0032s": Vector2(1208, 150),
	"v1_t0041s": Vector2(1090, 160),
	"v2_t0009s": Vector2(1040, 236),
	"v1_t0055s": Vector2(960, 170),
	"v2_t0018s": Vector2(826, 170),
	"v2_t0021s": Vector2(730, 180),
	"v2_t0028s": Vector2(496, 400),
}


const F1_STOPS := {
	"f1_t0000s": Vector2(1344, 184),
	"f1_t0019s": Vector2(1184, 168),
	"f1_t0035s": Vector2(1040, 168),
	"f1_t0050s": Vector2(808, 184),
	"f1_t0060s": Vector2(712, 152),
	"f1_t0065s": Vector2(568, 160),
	"f1_t0080s": Vector2(432, 160),
	"f1_t0093s": Vector2(328, 168),
	"f1_t0101s": Vector2(132, 184),
}


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var k := args.find("--out")
	var out_dir := args[k + 1] if k >= 0 and k + 1 < args.size() else ProjectSettings.globalize_path("res://../audit/toa_b_tour")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var f1 := args.has("--f1")
	var stops := F1_STOPS if f1 else STOPS
	var drawn := Rect2(0, 0, 1536, 368) if f1 else DRAWN
	var level := (load("res://scenes/levels/toa_b/toa_b_f1.tscn" if f1 else SCENE) as PackedScene).instantiate() as Node2D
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
	for still in stops:
		var at: Vector2 = stops[still]
		player.global_position = at
		cam.global_position = (at + Vector2(0, -24)).clamp(drawn.position + half, drawn.end - half).round()
		for i in 20:
			await physics_frame
		for i in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		var path := out_dir.path_join("%s.png" % still)
		var err := vp.get_texture().get_image().save_png(path)
		if err != OK:
			push_error("%s: %s" % [path, error_string(err)])
	print("%d frames in %s" % [stops.size(), out_dir])
	quit(0)
