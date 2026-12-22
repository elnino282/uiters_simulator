class_name WebPack
extends HTTPRequest
## A part of the Web game that its page does not wait for (PD-121): "Web Hosted" leaves some files out, deploy/build.sh
## exports them as `index.<version>.<name>.pck` beside the page's own pack, and this node downloads that file while the
## player is already in and adds it to the game. A failed download is tried again a few times; without it the game plays on.

## The pack's files can be loaded now.
signal added

const ATTEMPTS := 4
## Seconds before the second attempt; doubled for each one after.
const RETRY_SECONDS := 5.0

## Tests shorten it.
var retry_seconds: float = RETRY_SECONDS
var _url: String
var _file: String
var _attempts := 0


## `file` is where the download is kept: on the Web /tmp is the page's memory, gone with the tab.
func _init(url: String, file: String) -> void:
	_url = url
	_file = file
	# One chunk is read per frame.
	download_chunk_size = 1 << 20


func _ready() -> void:
	request_completed.connect(_on_completed)
	_ask()


func _ask() -> void:
	_attempts += 1
	if request(_url) != OK:
		_try_again()


func _on_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	# Not replacing: a file both packs have stays the page's own.
	if result == RESULT_SUCCESS and code == 200 and _keep(body) and ProjectSettings.load_resource_pack(_file, false):
		added.emit()
		queue_free()
	else:
		_try_again()


## Written here: with `download_file` a Web build ends the download without the file (Godot 4.7.2).
func _keep(body: PackedByteArray) -> bool:
	var file := FileAccess.open(_file, FileAccess.WRITE)
	return file != null and file.store_buffer(body)


func _try_again() -> void:
	if _attempts >= ATTEMPTS:
		push_warning("WebPack: %s did not arrive" % _url)
		queue_free()
		return
	get_tree().create_timer(retry_seconds * pow(2.0, _attempts - 1)).timeout.connect(_ask)


## The address of the page's pack `pack_name` ("" outside a browser).
static func url_of(pack_name: String) -> String:
	if not OS.has_feature("web"):
		return ""
	return str(JavaScriptBridge.eval("new URL(GODOT_CONFIG.executable + '.%s.pck', location.href).href" % pack_name, true))
