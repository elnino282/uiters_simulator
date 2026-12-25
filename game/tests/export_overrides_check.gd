extends SceneTree
## Checks that an export keeps every property a scene sets and every value of the data resources (res://data). Godot
## 4.7.2's export drops a packed array whose @export default is an array literal (`PackedStringArray = []`): the
## football and badminton result tables (PR #108), the lecturer's lines and the dialogue replies were lost that way,
## which no test inside the editor can see. Two runs, the second on each exported pack (tools/run_godot_suites.py):
##   godot --headless --path game --script res://tests/export_overrides_check.gd -- --dump <file.json>
##   godot --headless --path game --export-pack "Web Hosted" <web.pck>
##   godot --headless --main-pack <web.pck> --script <abs path to this file> -- --compare <file.json>
## With `--later <pack> <res path>` after it, the compare adds a pack the game fetches later (PD-121), as WebPack does; the
## file at <res path> must come from that pack alone.
## The dump lists, for every scene the export ships, the value each stored property has on the instanced scene, and for
## every data resource the value of each stored property (its sub-resources too); the compare loads the same files from
## the pack and reports each property that is missing or reads differently. It ends with one summary line
## (EXPORT_OVERRIDES: ...) and exits 1 on any difference. Self-contained: tests/ is not in the pack.

## Folders every preset leaves out (export_presets.cfg exclude_filter; tests/test_export_presets.py) and the import cache.
const DATA_DIR := "res://data"
const SKIP_DIRS: PackedStringArray = ["res://.godot", "res://tests", "res://scenes/tests", "res://addons",
		"res://data/campus_3d"]
## Scenes every preset leaves out: inputs of the campus builders.
const SKIP_FILES: PackedStringArray = ["res://scenes/campus/Campus2DPrototype.tscn",
		"res://scenes/campus/GatePixelArtDemo.tscn"]
## Scenes the client presets leave out (export_presets.cfg exclude_filter, SEC-M5): only the server's pack, whose main
## scene is the first of them, has them.
const SERVER_ONLY: PackedStringArray = ["res://scenes/net/server_main.tscn"]
## Differences the export makes that do not change the game ("scene|node path|property" -> why). Anything else fails.
const ACCEPTED := {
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
		var later := args.find("--later")
		if later >= 0 and (later + 2 >= args.size() or ResourceLoader.exists(args[later + 2])
				or not ProjectSettings.load_resource_pack(args[later + 1], false)):
			push_error("the later pack is missing, or the main pack has its files too")
			quit(1)
			return
		_compare(args[at + 1])
		return
	push_error("usage: -- --dump <file.json> | -- --compare <file.json>")
	quit(2)


func _dump(out_path: String) -> void:
	var scenes := {}
	var count := 0
	for path in _paths("res://", "tscn"):
		var properties := _properties(path)
		scenes[path] = properties
		count += properties.size()
	for path in _paths(DATA_DIR, "tres"):
		var properties := _resource_properties(path)
		scenes[path] = properties
		count += properties.size()
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	if file == null:
		push_error("cannot write %s" % out_path)
		quit(2)
		return
	file.store_string(JSON.stringify(scenes, "", true))
	file.close()
	print("EXPORT_OVERRIDES dump: %d files, %d properties" % [scenes.size(), count])
	quit(0)


func _compare(in_path: String) -> void:
	var text := FileAccess.get_file_as_string(in_path)
	var expected: Variant = JSON.parse_string(text)
	if not expected is Dictionary or (expected as Dictionary).is_empty():
		push_error("nothing to compare in %s" % in_path)
		quit(2)
		return
	var differences := 0
	var server := ResourceLoader.exists(SERVER_ONLY[0])
	var bank_path := "res://data/minigames/classroom/"
	for bank_file in ["practice/practice.json", "demo_lesson.json", "questions/net.json", "questions/science.json"]:
		# The server needs the practice bank too: the admin page refuses a question that is in it (PD-125).
		var expected_here: bool = server or bank_file.begins_with("practice/")
		if FileAccess.file_exists(bank_path + bank_file) != expected_here:
			print("Wrong classroom bank contents: ", bank_file)
			differences += 1
	var checked := 0
	for path: String in expected:
		var wanted: Dictionary = expected[path]
		if path.get_extension() == "tres":
			var found_values := _resource_properties(path)
			for key: String in wanted:
				checked += 1
				var found_value: String = found_values.get(key, "<nothing>")
				if found_value != wanted[key]:
					differences += 1
					print("CHANGED  %s  %s: %s -> %s" % [path, key, wanted[key], found_value])
			continue
		if path in SERVER_ONLY and not ResourceLoader.exists(path) \
				and str(ProjectSettings.get_setting("application/run/main_scene")) != SERVER_ONLY[0]:
			print("SKIPPED  %s  (server only, not in a client pack)" % path)
			continue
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
	print("EXPORT_OVERRIDES: %d files, %d properties, %d differences" % [(expected as Dictionary).size(), checked,
			differences])
	quit(1 if differences > 0 else 0)


## Every file with `extension` under `dir`, outside SKIP_DIRS, SKIP_FILES and the folders Godot ignores (`.gdignore`,
## such as the Android build template).
func _paths(dir: String, extension: String) -> PackedStringArray:
	var found := PackedStringArray()
	if FileAccess.file_exists(dir.path_join(".gdignore")):
		return found
	for skip in SKIP_DIRS:
		if dir.trim_suffix("/") == skip:
			return found
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == extension and dir.path_join(file) not in SKIP_FILES:
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		found.append_array(_paths(dir.path_join(sub), extension))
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


## "property" (or "property/0/property" inside arrays and sub-resources) -> a comparable text, for every stored value of
## the resource file `path`.
func _resource_properties(path: String) -> Dictionary:
	var result := {}
	var resource := load(path) as Resource
	if resource == null:
		result["<resource>"] = "not loaded"
	else:
		_add_resource(result, "", resource)
	return result


func _add_resource(result: Dictionary, prefix: String, resource: Resource) -> void:
	for property in resource.get_property_list():
		if int(property.usage) & PROPERTY_USAGE_STORAGE and not str(property.name).begins_with("resource_"):
			_add_value(result, prefix + str(property.name), resource.get(property.name))


func _add_value(result: Dictionary, key: String, value: Variant) -> void:
	if value is Resource and not value is Script \
			and ((value as Resource).resource_path.is_empty() or "::" in (value as Resource).resource_path):
		_add_resource(result, key + "/", value)
	elif value is Array:
		result[key] = "%d entries" % (value as Array).size()
		for index in (value as Array).size():
			_add_value(result, "%s/%d" % [key, index], value[index])
	else:
		result[key] = _text(value)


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
