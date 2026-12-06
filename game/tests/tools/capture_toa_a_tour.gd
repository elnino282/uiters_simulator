extends SceneTree
## The Tòa A walk of the owner's videos, frame by frame on the real level scene (needs a real renderer, not
## --headless):
##   godot --path game --script res://tests/tools/capture_toa_a_tour.gd -- --out <absolute dir> [--floor 2]
## Writes one 640x360 frame (zoom 1) per moment of the videos, named after the still it compares with
## (floor 1: game/references/uit_toa_a_video_v01/, floor 2: game/references/uit_toa_a_f2_video_v01/), with the player
## standing there and the camera held inside the floor as in play (docs/CAMPUS_REFERENCE.md, Tòa A floor 1 and 2).

const SCENES := {1: "res://scenes/levels/toa_a/toa_a_f1.tscn", 2: "res://scenes/levels/toa_a/toa_a_f2.tscn"}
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
## Floor 2 (PD-093): still -> where the player stands, in the order of the video.
const STOPS_F2 := {
	"v8_t0000s": Vector2(240, 300),
	"v8_t0001s": Vector2(120, 640),
	"v8_t0002s": Vector2(560, 540),
	"v8_t0004s": Vector2(600, 320),
	"v8_t0010s": Vector2(420, 590),
	"v8_t0016s": Vector2(792, 590),
	"v8_t0021s": Vector2(1060, 560),
	"v8_t0029s": Vector2(1376, 530),
	"v8_t0037s": Vector2(1220, 560),
	"v8_t0042s": Vector2(1520, 560),
	"v8_t0053s": Vector2(1520, 300),
	"v8_t0068s": Vector2(1320, 120),
	"v8_t0079s": Vector2(920, 140),
	"v8_t0091s": Vector2(480, 120),
	"v8_t0096s": Vector2(96, 200),
	"v8_t0105s": Vector2(56, 400),
	"v8_t0112s": Vector2(280, 260),
	"v8_t0122s": Vector2(400, 420),
}


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var k := args.find("--out")
	var out_dir := args[k + 1] if k >= 0 and k + 1 < args.size() else ProjectSettings.globalize_path("res://../audit/toa_a_tour")
	var f := args.find("--floor")
	var floor_no := int(args[f + 1]) if f >= 0 and f + 1 < args.size() else 1
	var stops: Dictionary = STOPS_F2 if floor_no == 2 else STOPS
	DirAccess.make_dir_recursive_absolute(out_dir)
	var level := (load(SCENES[floor_no]) as PackedScene).instantiate() as Node2D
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
	print("%d frames in %s" % [stops.size(), out_dir])
	quit(0)
