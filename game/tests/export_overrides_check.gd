extends SceneTree
## Checks that the Web export keeps every property a scene sets. Godot 4.7.2's export dropped some PackedStringArray
## overrides from inherited scenes (the football and badminton result tables, fixed in PR #108), which no test inside
## the editor can see. Two runs, the second on the exported pack (see .github/workflows/validate.yml):
##   godot --headless --path game --script res://tests/export_overrides_check.gd -- --dump <file.json>
##   godot --headless --path game --export-pack "Web Hosted" <web.pck>
##   godot --headless --main-pack <web.pck> --script <abs path to this file> -- --compare <file.json>
## The dump lists, for every scene the export ships, the value each stored property has on the instanced scene; the
## compare instances the same scenes from the pack and reports each property that is missing or reads differently. It ends with one summary line
## (EXPORT_OVERRIDES: ...) and exits 1 on any difference. Self-contained: tests/ is not in the pack.

## Folders the "Web Hosted" preset leaves out (export_presets.cfg exclude_filter) and the import cache.
const SKIP_DIRS: PackedStringArray = ["res://.godot", "res://tests", "res://scenes/tests", "res://addons"]
## Differences the export makes that do not change the game ("scene|node path|property" -> why). Anything else fails.
const ACCEPTED := {
	"res://scenes/levels/toa_a_interior.tscn|./World/Player/Camera2D|enabled":
			"the export drops `enabled = false`; LevelHost makes the room's fixed camera current, so it is never used",
	"res://scenes/levels/toa_c_classroom.tscn|./World/Player/Camera2D|enabled":
			"the export drops `enabled = false`; LevelHost makes the room's fixed camera current, so it is never used",
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var at := args.find("--dump")
	if at >= 0 and at + 1 < args.size():
		_dump(args[at + 1])
		return
	at = args.find("--compare")
	if at >= 0 and at + 1 < args.size():
		_compare(args[at + 1])
		return
	push_error("usage: -- --dump <file.json> | -- --compare <file.json>")
	quit(2)


func _dump(out_path: String) -> void:
	var scenes := {}
	var count := 0
	for path in _scene_paths("res://"):
		var properties := _properties(path)
		scenes[path] = properties
		count += properties.size()
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	if file == null:
		push_error("cannot write %s" % out_path)
		quit(2)
		return
	file.store_string(JSON.stringify(scenes, "", true))
	file.close()
	print("EXPORT_OVERRIDES dump: %d scenes, %d properties" % [scenes.size(), count])
	quit(0)


func _compare(in_path: String) -> void:
	var text := FileAccess.get_file_as_string(in_path)
	var expected: Variant = JSON.parse_string(text)
	if not expected is Dictionary or (expected as Dictionary).is_empty():
		push_error("no scenes in %s" % in_path)
		quit(2)
		return
	var differences := 0
	var checked := 0
	for path: String in expected:
		var wanted: Dictionary = expected[path]
		var scene := load(path) as PackedScene
		if scene == null:
			differences += 1
			print("MISSING  %s  (scene not in the pack)" % path)
			continue
		var root := scene.instantiate()
		for key: String in wanted:
			checked += 1
			var parts := key.split("|", true, 1)
			var target := root.get_node_or_null(NodePath(parts[0]))
			var found := "<no node>" if target == null else _text(target.get(parts[1]))
			if found == wanted[key]:
				continue
			if ACCEPTED.has("%s|%s" % [path, key]):
				print("ACCEPTED %s  %s: %s -> %s (%s)" % [path, key, wanted[key], found, ACCEPTED["%s|%s" % [path, key]]])
				continue
			differences += 1
			print("CHANGED  %s  %s: %s -> %s" % [path, key, wanted[key], found])
		root.free()
	print("EXPORT_OVERRIDES: %d scenes, %d properties, %d differences" % [(expected as Dictionary).size(), checked,
			differences])
	quit(1 if differences > 0 else 0)


## Every .tscn under `dir`, outside SKIP_DIRS.
func _scene_paths(dir: String) -> PackedStringArray:
	var found := PackedStringArray()
	for skip in SKIP_DIRS:
		if dir.trim_suffix("/") == skip:
			return found
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == "tscn":
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		found.append_array(_scene_paths(dir.path_join(sub)))
	return found


## "node path|property" -> a comparable text of the value the instanced scene ends up with, for each property the
## scene stores. Reading the instance (not the stored state) compares what the game sees: the export may store a
## scene differently or leave out a value equal to the default, and only a value that changes is a fault.
func _properties(path: String) -> Dictionary:
	var result := {}
	var scene := load(path) as PackedScene
	if scene == null:
		result["<scene>"] = "not loaded"
		return result
	var state := scene.get_state()
	var root := scene.instantiate()
	for node in state.get_node_count():
		var node_path := state.get_node_path(node)
		var target := root.get_node_or_null(node_path)
		for i in state.get_node_property_count(node):
			var property := state.get_node_property_name(node, i)
			result["%s|%s" % [node_path, property]] = "<no node>" if target == null else _text(target.get(property))
	root.free()
	return result


## Resources by their file (or by class when they live inside the scene); everything else as Godot writes it.
static func _text(value: Variant) -> String:
	if value is Resource:
		var resource_path := (value as Resource).resource_path
		if resource_path.is_empty() or "::" in resource_path:
			return "<%s>" % (value as Resource).get_class()
		return "<%s>" % resource_path
	if value is Object:
		return "<%s>" % (value as Object).get_class()
	return var_to_str(value)
