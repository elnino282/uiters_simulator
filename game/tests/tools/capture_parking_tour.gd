extends SceneTree
## The motorbike parking walk of the owner's video, frame by frame on the real main scene (needs a real renderer, not
## --headless):
##   godot --path game --script res://tests/tools/capture_parking_tour.gd -- --out <absolute dir>
## Writes one 640x360 frame (zoom 1) per moment of the video, named after the video still it compares with
## (game/references/uit_parking_video_v01/), with the player standing there; physics runs a few frames first so the
## roofs over the player fade as in play. The HUD is hidden. The game_* stops have no video still: they show the aisles
## of the character-scale layout (owner, 2026-12-05) that the video does not walk.

const SCENE_PATH := "res://scenes/main/main.tscn"
const FRAME := Vector2i(640, 360)
## still -> where the player stands (docs/CAMPUS_REFERENCE.md, Motorbike parking).
const STOPS := {
	"v1_t0000s": Vector2(-1237, -1818),
	"v1_t0008s": Vector2(-1440, -1795),
	"v1_t0012s": Vector2(-1512, -1790),
	"v1_t0018s": Vector2(-1640, -1782),
	"v1_t0030s": Vector2(-2000, -1740),
	"v1_t0044s": Vector2(-2120, -1680),
	"v1_t0050s": Vector2(-2150, -1590),
	"v1_t0056s": Vector2(-2150, -1500),
	"v1_t0075s": Vector2(-2082, -1390),
	"v1_t0104s": Vector2(-2145, -1130),
	"v1_t0110s": Vector2(-2140, -1000),
	"v1_t0130s": Vector2(-2135, -760),
	"v1_t0150s": Vector2(-2112, -400),
	"v1_t0156s": Vector2(-2108, -262),
	"v1_t0165s": Vector2(-2060, -30),
	"v1_t0172s": Vector2(-1969, 40),
	"v1_t0178s": Vector2(-1720, 24),
	"game_l1_aisle": Vector2(-2026, -1330),
	"game_l3_aisle": Vector2(-2045, -700),
	"game_hall_cross_aisle": Vector2(-2000, 36),
	"game_strip_verge": Vector2(-1634, 60),
	"game_strip_east": Vector2(-1010, 24),
}


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var k := args.find("--out")
	var out_dir := args[k + 1] if k >= 0 and k + 1 < args.size() else ProjectSettings.globalize_path("res://../docs/campus/audit/parking")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var campus := (load(SCENE_PATH) as PackedScene).instantiate() as Node2D
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.size = FRAME
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.snap_2d_transforms_to_pixel = true
	root.add_child(vp)
	vp.add_child(campus)
	var cam := Camera2D.new()
	vp.add_child(cam)
	for i in 3:
		await process_frame
	(campus.get_node("Camera2D") as Camera2D).enabled = false
	(campus.get_node("HUD") as CanvasLayer).visible = false
	cam.make_current()
	var player := campus.get_node("World/Player") as Node2D
	for still in STOPS:
		var at: Vector2 = STOPS[still]
		player.global_position = at
		cam.global_position = (at + Vector2(0, -24)).round()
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
