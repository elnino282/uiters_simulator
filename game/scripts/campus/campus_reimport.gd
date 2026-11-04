class_name CampusReimport
extends RefCounted
## Shared steps for the campus re-import commands (EditorScripts and headless CLI):
## load config → parse + validate data → build converter → plan/apply → backup + report.

const SCENE_PATH := "res://scenes/campus/Campus2DPrototype.tscn"
const CONFIG_PATH := "res://data/campus_3d/campus_conversion.tres"
## Outside res:// so reports and backups never enter the Godot project or Web export (.tmp is git-ignored).
const REPORT_PATH := "res://../.tmp/campus_reimport_report.md"
const BACKUP_DIR := "res://../.tmp/campus_backups"


class Inputs:
	extends RefCounted
	var config: CampusConversionConfig
	var result: CampusLayoutImporter.Result
	var converter: CampusCoordinateConverter
	var errors: PackedStringArray = []


static func load_inputs(config_path: String = CONFIG_PATH) -> Inputs:
	var inputs := Inputs.new()
	inputs.config = load(config_path) as CampusConversionConfig
	if inputs.config == null:
		inputs.errors.append("Cannot load conversion config %s" % config_path)
		return inputs
	inputs.result = CampusLayoutImporter.load_dir(inputs.config.data_dir)
	inputs.errors.append_array(inputs.result.errors)
	if not inputs.result.metadata.is_empty():
		inputs.converter = CampusCoordinateConverter.from_metadata(inputs.result.metadata, inputs.config)
		inputs.errors.append_array(inputs.converter.errors)
	return inputs


static func global_path(path: String) -> String:
	return ProjectSettings.globalize_path(path).simplify_path()


## Copies the scene file to .tmp/campus_backups/<timestamp>/ before it is changed.
static func backup_scene(scene_path: String = SCENE_PATH) -> String:
	var src := global_path(scene_path)
	if not FileAccess.file_exists(src):
		return ""
	var stamp := Time.get_datetime_string_from_system(true).replace(":", "-")
	var dir := global_path(BACKUP_DIR).path_join(stamp)
	DirAccess.make_dir_recursive_absolute(dir)
	var dst := dir.path_join(scene_path.get_file())
	var err := DirAccess.copy_absolute(src, dst)
	return dst if err == OK else ""


static func write_report(text: String) -> String:
	var path := global_path(REPORT_PATH)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(text)
	return path


static func full_report(inputs: Inputs, p: Dictionary, header: String, extra: PackedStringArray = []) -> String:
	var text := CampusSceneBuilder.report_markdown(p, header)
	text += "\nConverter: %s\n\n" % (inputs.converter.describe() if inputs.converter else "n/a")
	for line in extra:
		text += "%s\n" % line
	text += "\n" + inputs.result.report_text()
	return text
