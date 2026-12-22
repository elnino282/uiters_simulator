class_name DiscordOAuth
extends Node
## Discord's side of account linking (PD-105), on the server only: the authorization code flow with the client secret
## and S256 PKCE, scope `identify`. Builds the authorize URL, trades a code for a token, reads `/users/@me` and
## revokes the token at once: nothing of Discord's is kept but the profile. Huy hiệu Discord (PD-107) adds the scope
## `role_connections.write`: then the refresh token is handed back (ServerDiscord seals it) instead of revoked,
## `refresh_roles` trades it for a new pair and `write_roles` writes the player's role connection. Every call is
## an HTTPRequest child on its own thread with a timeout and a body limit, freed when it answers, so the game loop never waits for Discord.
## Codes, verifiers, tokens and the secret are never logged.
## Tests set `transport_override`: Callable(method: int, url: String, headers: PackedStringArray, body: String) that
## returns {result, code, body} (HTTPRequest.Result, HTTP status, text), or a Signal that later carries one.

const AUTHORIZE_URL := "https://discord.com/oauth2/authorize"
const API := "https://discord.com/api/v10"
const SCOPE := "identify"
const ROLES_SCOPE := "identify role_connections.write"
## Seconds per Discord call.
const CALL_TIMEOUT := 8.0
## Bytes a Discord answer may have.
const MAX_BODY := 65536
## A 429 that asks to wait at most this many seconds is tried once more.
const MAX_RETRY_WAIT := 2.0

var client_id: String = ""
var client_secret: String = ""
var redirect_uri: String = ""
var transport_override: Callable


## A PKCE code verifier: 32 random bytes, base64url (43 characters).
static func new_verifier() -> String:
	return base64url(Crypto.new().generate_random_bytes(32))


## The S256 challenge of `verifier` (RFC 7636 §4.2).
static func challenge(verifier: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(verifier.to_ascii_buffer())
	return base64url(ctx.finish())


static func base64url(bytes: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(bytes).replace("+", "-").replace("/", "_").trim_suffix("=").trim_suffix("=")


## The page the player approves the link on. `prompt=consent` shows which Discord account is signed in every time.
## With `roles` pass an empty `code_challenge`: Discord answers role_connections.write with invalid_scope when the
## request carries PKCE. The secret, the one-time state and the browser's cookie still protect that request.
func authorize_url(state: String, code_challenge: String, roles: bool = false) -> String:
	var fields := {"response_type": "code", "client_id": client_id, "scope": ROLES_SCOPE if roles else SCOPE,
			"redirect_uri": redirect_uri, "state": state, "prompt": "consent"}
	if not code_challenge.is_empty():
		fields["code_challenge"] = code_challenge
		fields["code_challenge_method"] = "S256"
	return AUTHORIZE_URL + "?" + _form(fields)


## Trades `code` for the player's Discord profile: {refusal: DiscordRules.Refusal, id, username, display_name}, and
## with `roles` also `refresh_token` (the grant must include role_connections.write). `verifier` is empty for a request
## made without PKCE.
func fetch_profile(code: String, verifier: String, roles: bool = false) -> Dictionary:
	var fields := {"grant_type": "authorization_code", "code": code, "redirect_uri": redirect_uri,
			"client_id": client_id, "client_secret": client_secret}
	if not verifier.is_empty():
		fields["code_verifier"] = verifier
	var token_answer := await _call(HTTPClient.METHOD_POST, API + "/oauth2/token",
			PackedStringArray(["Content-Type: application/x-www-form-urlencoded"]), _form(fields))
	var refusal := refusal_of(token_answer, true)
	if refusal != DiscordRules.Refusal.NONE:
		return {"refusal": refusal}
	var token: Variant = _json(str(token_answer.body))
	if not _has_scopes(token, ROLES_SCOPE if roles else SCOPE) \
			or (roles and not (token as Dictionary).get("refresh_token") is String):
		if token is Dictionary and (token as Dictionary).get("access_token") is String:
			_revoke(str(token.access_token), "access_token")
		return {"refusal": DiscordRules.Refusal.DISCORD_ERROR}
	var access := str(token.access_token)
	var me_answer := await _call(HTTPClient.METHOD_GET, API + "/users/@me",
			PackedStringArray(["Authorization: Bearer " + access]), "")
	refusal = refusal_of(me_answer, false)
	if not roles or refusal != DiscordRules.Refusal.NONE:
		# Revoking any token of the grant ends the whole grant, the refresh token with it.
		_revoke(access, "access_token")
	if refusal != DiscordRules.Refusal.NONE:
		return {"refusal": refusal}
	var profile := profile_of(str(me_answer.body))
	if roles:
		if profile.refusal == DiscordRules.Refusal.NONE:
			profile["refresh_token"] = str(token.refresh_token)
		else:
			_revoke(access, "access_token")
	return profile


## Trades a stored refresh token for {refusal, access_token, refresh_token}, where `refresh_token` is the one Discord
## rotated to (store it before anything else; the old one no longer works). GRANT_REVOKED only when Discord says
## `invalid_grant` (the player removed the app). `credentials_refused` is true when it refused the app itself (a 401 or
## `invalid_client`: a wrong or reset client secret), which says nothing about the player's grant.
func refresh_roles(refresh_token: String) -> Dictionary:
	var answer := await _call(HTTPClient.METHOD_POST, API + "/oauth2/token",
			PackedStringArray(["Content-Type: application/x-www-form-urlencoded"]),
			_form({"grant_type": "refresh_token", "refresh_token": refresh_token, "client_id": client_id,
					"client_secret": client_secret}))
	if int(answer.get("result", -1)) == HTTPRequest.RESULT_SUCCESS and int(answer.get("code", 0)) in [400, 401]:
		var data: Variant = _json(str(answer.get("body", "")))
		var error := str((data as Dictionary).get("error", "")) if data is Dictionary else ""
		if error == "invalid_grant":
			return {"refusal": DiscordRules.Refusal.GRANT_REVOKED}
		if int(answer.code) == 401 or error == "invalid_client":
			return {"refusal": DiscordRules.Refusal.DISCORD_ERROR, "credentials_refused": true}
	var refusal := refusal_of(answer, false)
	if refusal != DiscordRules.Refusal.NONE:
		return {"refusal": refusal}
	var token: Variant = _json(str(answer.body))
	if not _has_scopes(token, ROLES_SCOPE) or not (token as Dictionary).get("refresh_token") is String:
		return {"refusal": DiscordRules.Refusal.DISCORD_ERROR}
	return {"refusal": DiscordRules.Refusal.NONE, "access_token": str(token.access_token),
			"refresh_token": str(token.refresh_token)}


## Writes the role connection of the player `access_token` belongs to. `metadata` empty clears every value.
func write_roles(access_token: String, platform_username: String, metadata: Dictionary) -> DiscordRules.Refusal:
	var body := {"platform_name": DiscordRules.ROLE_PLATFORM, "platform_username": platform_username.left(100),
			"metadata": metadata}
	var put := await _call(HTTPClient.METHOD_PUT, API + "/users/@me/applications/%s/role-connection" % client_id,
			PackedStringArray(["Authorization: Bearer " + access_token, "Content-Type: application/json"]),
			JSON.stringify(body))
	return refusal_of(put, false)


## Ends a stored grant (Huy hiệu Discord turned off, unlink, account deletion). Nobody waits for it.
func revoke_refresh(refresh_token: String) -> void:
	_revoke(refresh_token, "refresh_token")


## A token answer that grants every scope of `scopes`.
static func _has_scopes(token: Variant, scopes: String) -> bool:
	if not token is Dictionary or not (token as Dictionary).get("access_token") is String:
		return false
	var granted := str((token as Dictionary).get("scope", "")).split(" ")
	for scope: String in scopes.split(" "):
		if not granted.has(scope):
			return false
	return true


## The profile in a `/users/@me` answer, or DISCORD_ERROR when it is not one.
static func profile_of(body: String) -> Dictionary:
	var me: Variant = _json(body)
	if not me is Dictionary:
		return {"refusal": DiscordRules.Refusal.DISCORD_ERROR}
	var id: Variant = (me as Dictionary).get("id")
	var username := DiscordRules.clean_name((me as Dictionary).get("username"))
	if not id is String or not DiscordRules.is_user_id(id) or username.is_empty():
		return {"refusal": DiscordRules.Refusal.DISCORD_ERROR}
	return {"refusal": DiscordRules.Refusal.NONE, "id": id, "username": username,
			"display_name": DiscordRules.clean_name((me as Dictionary).get("global_name"))}


## What an answer means for the player. A bad or used code at the token endpoint (400) reads as an expired link.
static func refusal_of(answer: Dictionary, token_call: bool) -> DiscordRules.Refusal:
	var result := int(answer.get("result", HTTPRequest.RESULT_CANT_CONNECT))
	var code := int(answer.get("code", 0))
	if result == HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED:
		return DiscordRules.Refusal.DISCORD_ERROR
	if result != HTTPRequest.RESULT_SUCCESS:
		return DiscordRules.Refusal.DISCORD_UNAVAILABLE
	if code == 200:
		return DiscordRules.Refusal.NONE
	if code == 429:
		return DiscordRules.Refusal.DISCORD_BUSY
	if code >= 500:
		return DiscordRules.Refusal.DISCORD_UNAVAILABLE
	if token_call and code == 400:
		return DiscordRules.Refusal.STATE_INVALID
	if code == 401:
		push_warning("DiscordOAuth: Discord refused the app's credentials (HTTP 401): check DISCORD_CLIENT_ID and DISCORD_CLIENT_SECRET")
	return DiscordRules.Refusal.DISCORD_ERROR


## Seconds a 429 answer asks to wait (its `retry_after`), or -1.
static func retry_after(answer: Dictionary) -> float:
	if int(answer.get("code", 0)) != 429:
		return -1.0
	var data: Variant = _json(str(answer.get("body", "")))
	if data is Dictionary and ((data as Dictionary).get("retry_after") is float or (data as Dictionary).get("retry_after") is int):
		return float(data.retry_after)
	return -1.0


## Ends the token's authorization on Discord's side. Nobody waits for it; a failure only leaves a token that expires.
func _revoke(token: String, hint: String) -> void:
	_call(HTTPClient.METHOD_POST, API + "/oauth2/token/revoke",
			PackedStringArray(["Content-Type: application/x-www-form-urlencoded"]),
			_form({"token": token, "token_type_hint": hint, "client_id": client_id,
					"client_secret": client_secret}))


## One call, tried a second time after a short 429.
func _call(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	var answer := await _send(method, url, headers, body)
	var wait := retry_after(answer)
	if wait >= 0.0 and wait <= MAX_RETRY_WAIT and is_inside_tree():
		await get_tree().create_timer(wait).timeout
		answer = await _send(method, url, headers, body)
	return answer


func _send(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	if transport_override.is_valid():
		var out: Variant = transport_override.call(method, url, headers, body)
		if out is Signal:
			out = await (out as Signal)
		return out as Dictionary
	var http := HTTPRequest.new()
	http.timeout = CALL_TIMEOUT
	http.use_threads = true
	http.body_size_limit = MAX_BODY
	add_child(http)
	if http.request(url, headers, method, body) != OK:
		http.queue_free()
		return {"result": HTTPRequest.RESULT_CANT_CONNECT, "code": 0, "body": ""}
	var done: Array = await http.request_completed
	http.queue_free()
	return {"result": done[0], "code": done[1], "body": (done[3] as PackedByteArray).get_string_from_utf8()}


## Discord's JSON, or null: unlike JSON.parse_string, a bad answer prints nothing.
static func _json(text: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(text) == OK else null


static func _form(fields: Dictionary) -> String:
	var parts := PackedStringArray()
	for key: String in fields:
		parts.append(key.uri_encode() + "=" + str(fields[key]).uri_encode())
	return "&".join(parts)
