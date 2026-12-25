class_name NetConfig
extends RefCounted
## Where the game server is (PD-047). The address comes from configuration, never from code: first the command line
## (`godot --path game -- --server ws://host:port`), then the page URL of a Web build (`?server=wss://…`), then the
## project setting below. The "Web Hosted" export (setting SAME_ORIGIN) ignores `?server=`: it always uses its own page's
## server. The server reads its port the same way (`-- --port 9080`).
## Accounts (G3): the server reads `--db <path>` (SQLite file), `--google-client-id <id>` (else the project setting
## below) and `--dev-login`, which lets players log in with a bare name and is ignored in a release build.
## Discord linking (PD-105): `--http-port <n>` opens the HTTP callback port (0 or absent: closed); the Discord app comes
## from the environment, never from the command line, where `ps` would show the secret: DISCORD_LINK_ENABLED ("1"
## turns it on), DISCORD_CLIENT_ID, DISCORD_CLIENT_SECRET, DISCORD_REDIRECT_URI, and for Huy hiệu Discord (PD-107)
## DISCORD_TOKEN_KEY (32 random bytes, base64: without it linking works and the badges stay off).
## The server's own posts (PD-116): DISCORD_FEED_WEBHOOK_URL (weekly leaderboard) and DISCORD_MOD_WEBHOOK_URL (notice
## of new reports), each optional.
## The admin page (PD-125): `--admin-port <n>` opens its HTTP port when the environment has ADMIN_GOOGLE_CLIENT_ID (its
## own OAuth client) and ADMIN_ORIGIN (the page's address); ADMIN_GOOGLE_SUB_HASHES lists who may log in.

const SETTING := "uiters/network/server_url"
const DEFAULT_URL := "ws://127.0.0.1:9080"
const DEFAULT_PORT := 9080
## The configured address that means "the server behind the page that loaded this Web build" (the "Web Hosted"
## export, feature `hosted`). `deploy/Caddyfile` proxies SAME_ORIGIN_PATH to the server.
const SAME_ORIGIN := "same-origin"
const SAME_ORIGIN_PATH := "/ws"
## The public server's second address (PD-126, deploy/play/): `fast_url` leads to the server `fast_url_of`, and to no
## other, so a local or staging build never leaves its own server.
const FAST_SETTING := "uiters/network/fast_url"
const FAST_OF_SETTING := "uiters/network/fast_url_of"
## True once the server's own address answered before the second one in this run of the game (BootSplash): from some
## networks the second one is the longer way, and NetClient then leaves it out.
static var own_address_first: bool = false
## The OAuth client ID (Web) that Google ID tokens must be issued for. Public, not a secret.
const CLIENT_ID_SETTING := "uiters/auth/google_client_id"
## The OAuth client that debug builds use instead (origins: localhost only), so the release client allows only the
## public site.
const CLIENT_ID_DEV_SETTING := "uiters/auth/google_client_id_dev"
## The permanent invite to the UITERS Community Discord server. Public.
const DISCORD_INVITE_SETTING := "uiters/community/discord_invite_url"
const DISCORD_ENV := ["DISCORD_LINK_ENABLED", "DISCORD_CLIENT_ID", "DISCORD_CLIENT_SECRET", "DISCORD_REDIRECT_URI",
		"DISCORD_TOKEN_KEY", "DISCORD_FEED_WEBHOOK_URL", "DISCORD_MOD_WEBHOOK_URL"]

const ADMIN_ENV := ["ADMIN_GOOGLE_CLIENT_ID", "ADMIN_ORIGIN", "ADMIN_GOOGLE_SUB_HASHES"]


## The server URL for this run.
static func server_url() -> String:
	var query := ""
	var protocol := ""
	var host := ""
	if OS.has_feature("web"):
		var value: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('server') || ''", true)
		query = str(value) if value != null else ""
		protocol = str(JavaScriptBridge.eval("window.location.protocol", true))
		host = str(JavaScriptBridge.eval("window.location.host", true))
	return resolve_same_origin(pick_url(OS.get_cmdline_user_args(), query, setting_url()), protocol, host)


## The second address of the server `url` ("" when it has none).
static func fast_url(url: String) -> String:
	var fast := str(ProjectSettings.get_setting(FAST_SETTING, ""))
	return fast if not url.is_empty() and url == str(ProjectSettings.get_setting(FAST_OF_SETTING, "")) else ""


## The project setting with its feature-tag override (`.hosted` in the "Web Hosted" export); get_setting() alone
## ignores overrides.
static func setting_url() -> String:
	if not ProjectSettings.has_setting(SETTING):
		return DEFAULT_URL
	return str(ProjectSettings.get_setting_with_override(SETTING))


## `url` itself, or for SAME_ORIGIN the page's own host: `wss://host/ws` on an https page, else `ws://host/ws`.
## Without a page host (not a Web build) SAME_ORIGIN falls back to DEFAULT_URL.
static func resolve_same_origin(url: String, protocol: String, host: String) -> String:
	if url != SAME_ORIGIN:
		return url
	if host.strip_edges().is_empty():
		return DEFAULT_URL
	return ("wss://" if protocol == "https:" else "ws://") + host.strip_edges() + SAME_ORIGIN_PATH


## The listening port for this run of the server.
static func server_port() -> int:
	return pick_port(OS.get_cmdline_user_args())


## The first non-empty of: `--server <url>` / `--server=<url>` in `args`, the page query, the project setting. The page
## query is ignored when the setting is SAME_ORIGIN (the "Web Hosted" export).
static func pick_url(args: PackedStringArray, query: String, setting: String) -> String:
	var from_args := _arg(args, "--server")
	if not from_args.is_empty():
		return from_args
	if setting != SAME_ORIGIN and not query.strip_edges().is_empty():
		return query.strip_edges()
	return setting


## The SQLite file of the accounts: `--db <path>`, else AccountStore.DEFAULT_PATH.
static func db_path(args: PackedStringArray) -> String:
	var value := _arg(args, "--db")
	return value if not value.is_empty() else AccountStore.DEFAULT_PATH


## `--google-client-id <id>`, else the project setting: the dev client's in a debug build when it is set.
static func google_client_id(args: PackedStringArray, is_release: bool = OS.has_feature("template_release")) -> String:
	var value := _arg(args, "--google-client-id")
	if not value.is_empty():
		return value
	var dev := str(ProjectSettings.get_setting(CLIENT_ID_DEV_SETTING, ""))
	return dev if not is_release and not dev.is_empty() else str(ProjectSettings.get_setting(CLIENT_ID_SETTING, ""))


## `--dev-login` on the command line, never in a release export.
static func dev_login(args: PackedStringArray, is_release: bool = OS.has_feature("template_release")) -> bool:
	return args.has("--dev-login") and not is_release


## `--dev-mssv=<8 digits>`: the student number dev logins get (G12c); never in a release export.
static func dev_mssv(args: PackedStringArray, is_release: bool = OS.has_feature("template_release")) -> String:
	return "" if is_release else LoginRules.mssv_from_email(_arg(args, "--dev-mssv") + "@")


## `--event-now=<id>`: run that seasonal event whatever the date (G12e); never in a release export.
static func event_now(args: PackedStringArray, is_release: bool = OS.has_feature("template_release")) -> StringName:
	return &"" if is_release else StringName(_arg(args, "--event-now"))


## `--class-demo`: every lesson of the classroom asks the demo set (data/minigames/classroom/demo_lesson.json).
static func class_demo(args: PackedStringArray) -> bool:
	return args.has("--class-demo")


## `--http-port <n>`: the port of HttpCallbackServer, 0 (closed) when absent or outside 1…65535.
static func http_port(args: PackedStringArray) -> int:
	return _port(args, "--http-port")


## `--admin-port <n>`: the port of the admin page's API, 0 (closed) when absent.
static func admin_port(args: PackedStringArray) -> int:
	return _port(args, "--admin-port")


static func _port(args: PackedStringArray, name: String) -> int:
	var value := _arg(args, name)
	return int(value) if value.is_valid_int() and int(value) >= 1 and int(value) <= 65535 else 0


## The Discord app from the environment.
static func discord_env() -> Dictionary:
	var out := {}
	for key: String in DISCORD_ENV:
		out[key] = OS.get_environment(key)
	return out


## Checks the Discord configuration (`env` as discord_env() returns it): {enabled, reason, client_id, client_secret,
## redirect_uri, token_key} (ServerDiscord checks token_key). `reason` says why linking is off and never contains a value. A plain-http redirect is accepted only
## for localhost in a debug build.
static func discord_config(env: Dictionary, is_release: bool = OS.has_feature("template_release")) -> Dictionary:
	var out := {"enabled": false, "reason": "", "client_id": str(env.get("DISCORD_CLIENT_ID", "")).strip_edges(),
			"client_secret": str(env.get("DISCORD_CLIENT_SECRET", "")).strip_edges(),
			"redirect_uri": str(env.get("DISCORD_REDIRECT_URI", "")).strip_edges(),
			"token_key": str(env.get("DISCORD_TOKEN_KEY", "")).strip_edges()}
	var redirect := str(out.redirect_uri)
	var local := redirect.begins_with("http://localhost:") or redirect.begins_with("http://127.0.0.1:")
	if str(env.get("DISCORD_LINK_ENABLED", "")).strip_edges() != "1":
		out.reason = "DISCORD_LINK_ENABLED is not 1"
	elif not DiscordRules.is_user_id(str(out.client_id)):
		out.reason = "DISCORD_CLIENT_ID is missing or not a number"
	elif str(out.client_secret).is_empty():
		out.reason = "DISCORD_CLIENT_SECRET is missing"
	elif not (redirect.begins_with("https://") or (local and not is_release)) or redirect.contains("?") or redirect.contains("#"):
		out.reason = "DISCORD_REDIRECT_URI must be an https URL without a query (http://localhost only in debug builds)"
	else:
		out.enabled = true
	return out


static func admin_env() -> Dictionary:
	var out := {}
	for key: String in ADMIN_ENV:
		out[key] = OS.get_environment(key)
	return out


## Checks the admin page's configuration (`env` as admin_env() returns it): {enabled, reason, dev, client_id, origin,
## hashes}. `reason` says why the page is off and never contains a value. An empty list of hashes keeps it on: everyone is
## refused and told their own hash. `--admin-dev` (never in a release export) logs in without Google; its port then
## listens on this machine only.
static func admin_config(env: Dictionary, args: PackedStringArray = PackedStringArray(),
		is_release: bool = OS.has_feature("template_release")) -> Dictionary:
	var out := {"enabled": false, "reason": "", "dev": args.has("--admin-dev") and not is_release,
			"client_id": str(env.get("ADMIN_GOOGLE_CLIENT_ID", "")).strip_edges(),
			"origin": str(env.get("ADMIN_ORIGIN", "")).strip_edges(), "hashes": PackedStringArray()}
	for entry in str(env.get("ADMIN_GOOGLE_SUB_HASHES", "")).to_lower().split(","):
		if entry.strip_edges().length() == 64 and entry.strip_edges().is_valid_hex_number():
			out.hashes.append(entry.strip_edges())
	if out.dev and str(out.origin).is_empty():
		out.origin = "http://localhost:8060"
	var origin := str(out.origin)
	var local := origin.begins_with("http://localhost:") or origin.begins_with("http://127.0.0.1:")
	if str(out.client_id).is_empty() and not out.dev:
		out.reason = "ADMIN_GOOGLE_CLIENT_ID is missing"
	elif not (origin.begins_with("https://") or (local and not is_release)) or origin.count("/") != 2:
		out.reason = "ADMIN_ORIGIN must be https://<host> without a path (http://localhost only in debug builds)"
	else:
		out.enabled = true
	return out


## The webhooks of the server's own posts (`env` as discord_env() returns it): {feed_url, mod_url}, each "" when the
## value is missing or is not a Discord webhook URL.
static func discord_feed_config(env: Dictionary) -> Dictionary:
	var out := {}
	for pair: Array in [["feed_url", "DISCORD_FEED_WEBHOOK_URL"], ["mod_url", "DISCORD_MOD_WEBHOOK_URL"]]:
		var url := str(env.get(pair[1], "")).strip_edges()
		out[pair[0]] = url if DiscordFeedRules.is_webhook_url(url) else ""
	return out


## The invite link of the community server ("" if none).
static func discord_invite_url() -> String:
	return str(ProjectSettings.get_setting(DISCORD_INVITE_SETTING, ""))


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
