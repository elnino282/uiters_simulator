extends SceneTree
## Builds CampusGroundV02.tscn, the ground v02 polygon overlay (PD-031).
##   godot --headless --path game --script res://scripts/campus/campus_ground_v02_cli.gd            (build / update)
##   godot --headless --path game --script res://scripts/campus/campus_ground_v02_cli.gd -- --check (fail if stale)
## Inputs: data/campus_3d (Phase 01 export), gate_demo_conversion.tres, data/campus/ground_v02_surfaces.json and the
## uit_*_v02 textures. Unchanged inputs leave the file untouched.


func _initialize() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var config := load(GateDemoBuilder.CONFIG_PATH) as CampusConversionConfig
	var result := CampusLayoutImporter.load_dir(config.data_dir)
	var builder := CampusGroundV02Builder.new(result, config)
	var scene: Node2D = builder.build() if result.ok else null
	var errors := result.errors + builder.errors
	if not errors.is_empty():
		for e in errors:
			push_error(e)
		if scene != null:
			scene.free()
		quit(1)
		return
	var path := CampusGroundV02Builder.SCENE_PATH
	var fresh := CampusGroundV02Builder.snapshot(scene)
	var count := 0
	for layer in scene.get_children():
		count += layer.get_child_count()
	print("CampusGroundV02: %d polygons in %d layers" % [count, scene.get_child_count()])
	for line in builder.skipped:
		print("CampusGroundV02: skipped %s" % line)
	if ResourceLoader.exists(path):
		var saved := (load(path) as PackedScene).instantiate()
		var same := CampusGroundV02Builder.snapshot(saved) == fresh
		saved.free()
		if same:
			print("CampusGroundV02: no changes; scene file left untouched.")
			scene.free()
			quit(0)
			return
	if "--check" in OS.get_cmdline_user_args():
		push_error("CampusGroundV02 is stale: run res://scripts/campus/campus_ground_v02_cli.gd")
		scene.free()
		quit(1)
		return
	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err == OK:
		err = ResourceSaver.save(packed, path)
	print("CampusGroundV02: saved %s" % error_string(err))
	scene.free()
	quit(0 if err == OK else 1)
