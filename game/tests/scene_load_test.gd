extends SceneTreeTest
## godot --headless --path game --script res://tests/scene_load_test.gd
## Every .tscn under res://scenes loads and instantiates; the main scene keeps the inherited paths
## that gameplay additions depend on (PD-017); project settings the gameplay layer relies on exist.

const ROOT := "res://scenes"


func run_tests() -> void:
	var paths := PackedStringArray()
	_collect(ROOT, paths)
	check(paths.size() >= 40, "Found the project's scenes (%d)" % paths.size())
	for path in paths:
		var packed := load(path) as PackedScene
		check(packed != null, "Loads: " + path)
		if packed == null:
			continue
		var node := packed.instantiate()
		check(node != null, "Instantiates: " + path)
		if node != null:
			node.free()
	var main := (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	for node_path in ["World", "World/Player", "HUD", "SpawnPoint", "Camera2D"]:
		check(main.get_node_or_null(node_path) != null, "Main keeps inherited node " + node_path)
	main.free()
	check(InputMap.has_action(&"interact"), "InputMap has the interact action")
	check_eq(ProjectSettings.get_setting("layer_names/2d_physics/layer_3", ""), "interaction", "Physics layer 3 is named interaction")


func _collect(dir_path: String, out: PackedStringArray) -> void:
	for file in DirAccess.get_files_at(dir_path):
		if file.ends_with(".tscn"):
			out.append(dir_path.path_join(file))
	for sub in DirAccess.get_directories_at(dir_path):
		_collect(dir_path.path_join(sub), out)
