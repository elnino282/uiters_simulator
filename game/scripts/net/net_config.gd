class_name NetConfig
extends RefCounted
## Where the game server is (PD-047). The address comes from configuration, never from code: first the command line
## (`godot --path game -- --server ws://host:port`), then the page URL of a Web build (`?server=wss://…`), then the
## project setting below. The server reads its port the same way (`-- --port 9080`).
## Accounts (G3): the server reads `--db <path>` (SQLite file), `--google-client-id <id>` (else the project setting
## below) and `--dev-login`, which lets players log in with a bare name and is ignored in a release build.

const SETTING := "uiters/network/server_url"
const DEFAULT_URL := "ws://127.0.0.1:9080"
const DEFAULT_PORT := 9080
## The OAuth client ID (Web) that Google ID tokens must be issued for. Public, not a secret.
const CLIENT_ID_SETTING := "uiters/auth/google_client_id"


## The server URL for this run.
static func server_url() -> String:
	var query := ""
	if OS.has_feature("web"):
		var value: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('server') || ''", true)
		query = str(value) if value != null else ""
	return pick_url(OS.get_cmdline_user_args(), query, str(ProjectSettings.get_setting(SETTING, DEFAULT_URL)))


## The listening port for this run of the server.
static func server_port() -> int:
	return pick_port(OS.get_cmdline_user_args())


## The first non-empty of: `--server <url>` / `--server=<url>` in `args`, the page query, the project setting.
static func pick_url(args: PackedStringArray, query: String, setting: String) -> String:
	var from_args := _arg(args, "--server")
	if not from_args.is_empty():
		return from_args
	if not query.strip_edges().is_empty():
		return query.strip_edges()
	return setting


## The SQLite file of the accounts: `--db <path>`, else AccountStore.DEFAULT_PATH.
static func db_path(args: PackedStringArray) -> String:
	var value := _arg(args, "--db")
	return value if not value.is_empty() else AccountStore.DEFAULT_PATH


## `--google-client-id <id>`, else the project setting.
static func google_client_id(args: PackedStringArray) -> String:
	var value := _arg(args, "--google-client-id")
	return value if not value.is_empty() else str(ProjectSettings.get_setting(CLIENT_ID_SETTING, ""))


## `--dev-login` on the command line, never in a release export.
static func dev_login(args: PackedStringArray, is_release: bool = OS.has_feature("template_release")) -> bool:
	return args.has("--dev-login") and not is_release


## `--port <n>` / `--port=<n>` in `args`, else DEFAULT_PORT. A value outside 1…65535 is ignored.
static func pick_port(args: PackedStringArray) -> int:
	var value := _arg(args, "--port")
	if value.is_valid_int() and int(value) >= 1 and int(value) <= 65535:
		return int(value)
	return DEFAULT_PORT


static func _arg(args: PackedStringArray, name: String) -> String:
	for i in args.size():
		if args[i] == name and i + 1 < args.size():
			return args[i + 1].strip_edges()
		if args[i].begins_with(name + "="):
			return args[i].substr(name.length() + 1).strip_edges()
	return ""
