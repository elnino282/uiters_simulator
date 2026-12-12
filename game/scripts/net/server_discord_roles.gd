class_name ServerDiscordRoles
extends RefCounted
## Huy hiệu Discord (PD-107) on the server: keeps each opted-in player's Discord role connection in step with the game.
## The only writer of `discord_role_sync`. A player's refresh token is sealed by DiscordTokenVault before it is stored
## and opened only for a push; the access token it buys lives for that push alone. A sweep every SWEEP_SECONDS reads a
## few players not looked at for DiscordRules.ROLE_PUSH_GAP and pushes the ones whose values changed
## (DiscordRules.role_push_due), at most MAX_RUNNING at once. Turning it off (or unlinking, or deleting the account)
## removes the row first, then clears the values on Discord and revokes the grant; a push that was running when that
## happened revokes the token Discord rotated to instead of storing it. Logs carry no token, key or Discord ID.

const SWEEP_SECONDS := 60.0
## Players read per sweep, and pushes running at once.
const SWEEP_LIMIT := 20
const MAX_RUNNING := 2

var accounts: AccountStore
var oauth: DiscordOAuth
var vault: DiscordTokenVault
## Unix seconds; tests replace it.
var clock: Callable = func() -> float: return Time.get_unix_time_from_system()
var log_line: Callable = func(line: String) -> void: print(line)
## Called with an account whose sync Discord ended on its own (the grant was revoked), so its owner hears of it.
var turned_off: Callable = func(_account: int) -> void: pass

var _running: Dictionary[int, bool] = {}
var _last_sweep := 0.0


func _init(store: AccountStore, discord_oauth: DiscordOAuth, token_vault: DiscordTokenVault) -> void:
	accounts = store
	oauth = discord_oauth
	vault = token_vault


func enabled() -> bool:
	return oauth != null and vault != null


func is_on(account: int) -> bool:
	return account != 0 and accounts.is_open() and not accounts.discord_roles_of(account).is_empty()


## What the player's roles can require now.
func values_of(account: int) -> Dictionary:
	var row := accounts.player(account)
	return DiscordRules.role_values(int(row.get("drl_total", 0)), accounts.best_rating(account), int(row.get("created_at", 0)))


## The callback brought a grant with role_connections.write: store it and push at once. False when the row could not
## be written (the link is gone); the grant is then revoked.
func enable(account: int, refresh_token: String) -> bool:
	if not enabled() or not accounts.discord_roles_enable(account, vault.seal(refresh_token), vault.key_id, int(clock.call())):
		if oauth != null:
			oauth.revoke_refresh(refresh_token)
		return false
	_log("enabled")
	push(account)
	return true


## Turns the sync off: the row goes now; Discord's values are cleared and the grant revoked after.
func disable(account: int) -> void:
	var row := accounts.discord_roles_of(account) if account != 0 and accounts.is_open() else {}
	if row.is_empty():
		return
	accounts.discord_roles_clear(account)
	_log("disabled")
	var token := _open(row)
	if token.is_empty() or oauth == null:
		return
	var answer: Dictionary = await oauth.push_roles(token, "", {})
	oauth.revoke_refresh(str(answer.get("refresh_token", token)))


## Pushes the player's values now (unless a push for it is running).
func push(account: int) -> void:
	if _running.has(account) or _running.size() >= MAX_RUNNING or not enabled():
		return
	var row := accounts.discord_roles_of(account)
	if row.is_empty():
		return
	var token := _open(row)
	if token.is_empty():
		# Sealed under another key or damaged: nothing can be done with it.
		accounts.discord_roles_clear(account)
		_log("unreadable")
		turned_off.call(account)
		return
	_running[account] = true
	var values := values_of(account)
	var answer: Dictionary = await oauth.push_roles(token, str(accounts.player(account).get("name", "")), values)
	_running.erase(account)
	var refusal := int(answer.get("refusal", DiscordRules.Refusal.DISCORD_ERROR)) as DiscordRules.Refusal
	if refusal == DiscordRules.Refusal.GRANT_REVOKED:
		accounts.discord_roles_clear(account)
		_log("revoked")
		turned_off.call(account)
		return
	var rotated := str(answer.get("refresh_token", ""))
	if not rotated.is_empty() and not accounts.discord_roles_set_token(account, vault.seal(rotated)):
		# Turned off while Discord answered: the new token must not outlive the row.
		oauth.revoke_refresh(rotated)
		return
	var ok := refusal == DiscordRules.Refusal.NONE
	accounts.discord_roles_pushed(account, JSON.stringify(values), int(clock.call()), ok)
	_log("pushed" if ok else DiscordRules.Refusal.keys()[refusal])


## Called every frame by ServerDiscord: now and then, pushes the players whose values changed.
func tick() -> void:
	var now: float = clock.call()
	# A clock set back (an NTP step) starts the wait over instead of stopping the sweeps.
	if not enabled() or (now >= _last_sweep and now - _last_sweep < SWEEP_SECONDS) or not accounts.is_open():
		return
	_last_sweep = now
	for account: int in accounts.discord_roles_due(int(now) - DiscordRules.ROLE_PUSH_GAP, SWEEP_LIMIT):
		if _running.size() >= MAX_RUNNING:
			return
		var row := accounts.discord_roles_of(account)
		var last: Variant = JSON.parse_string(str(row.get("last_values_json", ""))) if not str(row.get("last_values_json", "")).is_empty() else {}
		if DiscordRules.role_push_due(last if last is Dictionary else {}, values_of(account), int(row.get("last_push_at", 0)), int(now)):
			push(account)
		else:
			# Nothing to send yet: look again after the next gap, not at every sweep.
			accounts.discord_roles_checked(account, int(now))


func _open(row: Dictionary) -> String:
	if vault == null or str(row.get("key_id", "")) != vault.key_id:
		return ""
	return vault.open(str(row.get("refresh_sealed", "")))


func _log(result: String) -> void:
	log_line.call(JSON.stringify({"discord_roles": result}))
