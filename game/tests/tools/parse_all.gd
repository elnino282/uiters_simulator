extends SceneTree
## Compiles every script of the project outside addons/, so that a broken one that no suite and no scene loads (a capture
## tool, a support file) fails too: the import lets it pass, and Godot exits 0 after it.
##   godot --headless --path game --script res://tests/tools/parse_all.gd
## Prints "PARSE_ALL: N scripts, M broken" and exits non-zero when one is broken or none was found.

var _count: int = 0
var _broken: PackedStringArray = []


func _initialize() -> void:
	_walk("res://")
	for path in _broken:
		printerr("BROKEN: ", path)
	print("PARSE_ALL: %d scripts, %d broken" % [_count, _broken.size()])
	quit(0 if _count > 0 and _broken.is_empty() else 1)


func _walk(folder: String) -> void:
	if FileAccess.file_exists(folder.path_join(".gdignore")):
		return
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() == "gd":
			_count += 1
			var script := load(folder.path_join(file)) as GDScript
			# An @abstract script cannot be instantiated either, but it compiles.
			if script == null or not (script.can_instantiate() or script.is_abstract()):
				_broken.append(folder.path_join(file))
	for child in DirAccess.get_directories_at(folder):
		if not child.begins_with(".") and folder.path_join(child) != "res://addons":
			_walk(folder.path_join(child))
