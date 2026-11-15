class_name LocalSettings
extends RefCounted
## Settings kept on this device only (PD-048: progress lives on the server; the client keeps settings). A ConfigFile at
## `path`; tests use their own path. For now: the display name typed on the room screen (G2b) until sign-in (G3).

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "player"

var path: String


func _init(settings_path: String = DEFAULT_PATH) -> void:
	path = settings_path


func display_name() -> String:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return ""
	return str(config.get_value(SECTION, "display_name", ""))


func set_display_name(value: String) -> void:
	var config := ConfigFile.new()
	config.load(path)
	config.set_value(SECTION, "display_name", value)
	config.save(path)
