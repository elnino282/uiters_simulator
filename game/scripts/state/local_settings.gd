class_name LocalSettings
extends RefCounted
## Settings kept on this device only (PD-048: progress lives on the server; the client keeps settings). A ConfigFile at
## `path`; tests use their own path. The display name typed on the room screen (G2b), and the piano's latency offset
## from its calibration screen (G7, PD-051).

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


## A setting of the Cài đặt tab (G10): `section`/`key`, or `default` when it was never saved or the file holds another
## kind of value there (_fits).
func value(section: String, key: String, default: Variant) -> Variant:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return default
	var saved: Variant = config.get_value(section, key, default)
	return saved if _fits(saved, default) else default


func set_value(section: String, key: String, new_value: Variant) -> void:
	var config := ConfigFile.new()
	config.load(path)
	config.set_value(section, key, new_value)
	config.save(path)


## Commit a settings page edit in one write. Other pages may have changed the file since this one opened.
func set_values(section: String, values: Dictionary) -> Error:
	var config := ConfigFile.new()
	var result := config.load(path)
	if result != OK and result != ERR_FILE_NOT_FOUND:
		return result
	for key: String in values:
		config.set_value(section, key, values[key])
	return config.save(path)


## The piano's latency offset in milliseconds (0 until calibrated).
func piano_offset_ms() -> int:
	return int(value("piano", "offset_ms", 0))


func set_piano_offset_ms(value: int) -> void:
	var config := ConfigFile.new()
	config.load(path)
	config.set_value("piano", "offset_ms", value)
	config.save(path)


## Whether `saved` can stand for `default`: the same type, or both numbers (a switch is one), texts or lists.
static func _fits(saved: Variant, default: Variant) -> bool:
	if default == null or typeof(saved) == typeof(default):
		return true
	for kind: Array in [[TYPE_BOOL, TYPE_INT, TYPE_FLOAT], [TYPE_STRING, TYPE_STRING_NAME], [TYPE_ARRAY, TYPE_PACKED_STRING_ARRAY]]:
		if typeof(saved) in kind and typeof(default) in kind:
			return true
	return false
