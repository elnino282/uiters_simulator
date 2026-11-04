extends SceneTree
## Builds the generated parts of CampusPixelArt.tscn (full campus, pixel-art style; the project's main scene).
##   godot --headless --path game --script res://scripts/campus/campus_pixel_cli.gd            (build / update)
##   godot --headless --path game --script res://scripts/campus/campus_pixel_cli.gd -- --check (fail if stale)
## Unchanged inputs leave the file untouched; otherwise the old file is copied to .tmp/campus_backups/ first.
## Run tools/art/render_building_drafts.py first when building footprints or the conversion change.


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
	var path := CampusPixelBuilder.CAMPUS_SCENE_PATH
	var scene := (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN) as Node2D
	var builder := CampusPixelBuilder.new(result, config)
	var before := GateDemoBuilder.snapshot(scene)
	var t := Time.get_ticks_msec()
	var report := builder.build(scene)
	if not (report.errors as PackedStringArray).is_empty():
		for e in report.errors:
			push_error(e)
		scene.free()
		quit(1)
		return
	print("CampusPixelArt: area %s, %d ground cells, %d Phase 02 records, %d buildings, %d trees, lamps %d, fence rows %d, missing fence segments %d (%d ms)" % [
		builder.area, report.ground_cells, report.phase02_records, (report.buildings as PackedStringArray).size(), report.trees,
		(report.lamps as PackedStringArray).size(), (report.fence_rows as Array).size(), report.missing_fence_segments, Time.get_ticks_msec() - t])
	if GateDemoBuilder.snapshot(scene) == before:
		print("CampusPixelArt: no changes; scene file left untouched.")
		scene.free()
		quit(0)
		return
	if "--check" in OS.get_cmdline_user_args():
		push_error("CampusPixelArt is stale: run res://scripts/campus/campus_pixel_cli.gd")
		scene.free()
		quit(1)
		return
	var backup := CampusReimport.backup_scene(path)
	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err == OK:
		err = ResourceSaver.save(packed, path)
	print("CampusPixelArt: saved %s (backup %s)" % [error_string(err), backup])
	scene.free()
	quit(0 if err == OK else 1)
