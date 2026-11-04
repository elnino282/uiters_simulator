extends SceneTree
## Builds the generated parts of GatePixelArtDemo.tscn (Phase 03). Hand-made parts (GateAArtSet children,
## Player, camera) are kept. Deterministic: re-running with unchanged inputs writes identical bytes.
##   godot --headless --path game --script res://scripts/campus/gate_demo_cli.gd            (build / update)
##   godot --headless --path game --script res://scripts/campus/gate_demo_cli.gd -- --check (fail if stale)
## The previous scene file is copied to .tmp/campus_backups/<time>/ first.


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var config := load(GateDemoBuilder.CONFIG_PATH) as CampusConversionConfig
	var result := CampusLayoutImporter.load_dir(config.data_dir)
	if not result.ok:
		for e in result.errors:
			push_error(e)
		quit(1)
		return
	var scene := (load(GateDemoBuilder.SCENE_PATH) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN) as Node2D
	var builder := GateDemoBuilder.new(result, config)
	var before := GateDemoBuilder.snapshot(scene)
	var report := builder.build(scene)
	if not (report.errors as PackedStringArray).is_empty():
		for e in report.errors:
			push_error(e)
		scene.free()
		quit(1)
		return
	if GateDemoBuilder.snapshot(scene) == before:
		print("GatePixelArtDemo: no changes; scene file left untouched.")
		scene.free()
		quit(0)
		return
	if "--check" in OS.get_cmdline_user_args():
		push_error("GatePixelArtDemo is stale: run res://scripts/campus/gate_demo_cli.gd")
		scene.free()
		quit(1)
		return
	var backup := CampusReimport.backup_scene(GateDemoBuilder.SCENE_PATH)
	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err == OK:
		err = ResourceSaver.save(packed, GateDemoBuilder.SCENE_PATH)
	print("GatePixelArtDemo: saved %s (backup %s)" % [error_string(err), backup])
	print("Phase 02 records in area: %d %s" % [report.phase02_records, report.phase02_summary])
	print("Ground cells: %d; fence rows: %s; missing fence segments: %d; lamps: %s" % [report.ground_cells, report.fence_rows, report.missing_fence_segments, report.lamps])
	print("Opening: %s; art set offset from data: %s; manual adjustments copied: %s" % [report.opening, report.art_set_offset_from_data, report.get("manual_adjustments_copied", [])])
	scene.free()
	quit(0 if err == OK else 1)
