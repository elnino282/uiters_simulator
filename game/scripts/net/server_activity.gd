class_name ServerActivity
extends RefCounted
## Which Vietnam days each account was online, how long and in how many visits (PD-128): the numbers behind active
## players, playtime and retention on the admin page. One row for an account and a day in `player_days` (AccountStore),
## deleted with the account and after KEEP_DAYS. A visit is one stay: a connection that comes back within GAP_SECONDS
## goes on with it, so a reloaded page or a lost network is not a second visit. A stay across midnight counts for both
## days, its visit for the first one. Only whole minutes are kept: with seconds it would be easy to tell which anonymous
## visits of ServerMeasure belong to which account. On a quiet day it is still possible: never put the two together.
## Nothing is written for each event: what is open is added up every FLUSH_SECONDS in one transaction, so a crash loses at
## most that much. A write the database refuses is kept for the next time. Privacy.html says what is kept: change both
## together.

## 90 days on the page, the 90 before them to compare with, and 29 more for the first day's month.
const KEEP_DAYS := 210
const GAP_SECONDS := 30 * 60
const FLUSH_SECONDS := 300
## A connection that comes back this soon after it ended was most likely lost, not closed (ConnectionWiring tries for
## about two minutes).
const BACK_SECONDS := 150
## One account is told of at most once in this time: one bad network is not many people losing the connection.
const TOLD_SECONDS := 600

var accounts: AccountStore
## Unix seconds (tests replace it).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Called when an account whose connection ended less than BACK_SECONDS ago is online again. A login on a second
## device, which ends the first connection, cannot be told from that.
var came_back: Callable = func() -> void: pass
## peer → {account, at: Unix seconds up to which its time is counted}.
var _open: Dictionary[int, Dictionary] = {}
## Account → when it was last online, for GAP_SECONDS.
var _last: Dictionary[int, int] = {}
## Accounts whose connection just ended without a logout → when.
var _dropped: Dictionary[int, int] = {}
## Account → when came_back was called for it.
var _told: Dictionary[int, int] = {}
## (account, day) → {visits, seconds, last_at, saved: its row is there already} not written yet. What is left of a minute
## stays here until the day is over.
var _waiting: Dictionary[Vector2i, Dictionary] = {}
var _next_flush := 0


func _init(store: AccountStore) -> void:
	accounts = store


## `peer_id` logged in as `account`.
func opened(peer_id: int, account: int) -> void:
	if account == 0:
		return
	closed(peer_id)
	var now := int(clock.call())
	var last: int = _last[account] if _last.has(account) else accounts.last_online(account, DailyRules.day_of(now - GAP_SECONDS))
	if _dropped.has(account) and now - _dropped[account] < BACK_SECONDS and not _told.has(account):
		_told[account] = now
		came_back.call()
	_dropped.erase(account)
	_open[peer_id] = {"account": account, "at": now}
	_last[account] = now
	_add(account, DailyRules.day_of(now), 0 if now - last < GAP_SECONDS else 1, 0, now)


## The connection of `peer_id` is over; `left`: the player logged out or closed it.
func closed(peer_id: int, left: bool = false) -> void:
	if not _open.has(peer_id):
		return
	_count(peer_id, int(clock.call()))
	var account := int(_open[peer_id].account)
	_open.erase(peer_id)
	if not left:
		_dropped[account] = int(clock.call())


## The account of `peer_id` is being deleted: nothing about it is written any more.
func forget(peer_id: int) -> void:
	if not _open.has(peer_id):
		return
	var account := int(_open[peer_id].account)
	_open.erase(peer_id)
	_last.erase(account)
	_dropped.erase(account)
	_told.erase(account)
	for key: Vector2i in _waiting.keys():
		if key.x == account:
			_waiting.erase(key)


## On `physics_frame`.
func tick() -> void:
	var now := int(clock.call())
	if now >= _next_flush:
		_next_flush = now + FLUSH_SECONDS
		flush()


## Writes what was added up. False when the database refused; it is tried again.
func flush() -> bool:
	var now := int(clock.call())
	for peer_id: int in _open:
		_count(peer_id, now)
	for account: int in _last.keys():
		if now - _last[account] >= GAP_SECONDS:
			_last.erase(account)
	for account: int in _dropped.keys():
		if now - _dropped[account] >= BACK_SECONDS:
			_dropped.erase(account)
	for account: int in _told.keys():
		if now - _told[account] >= TOLD_SECONDS:
			_told.erase(account)
	return _write(DailyRules.day_of(now))


## The server stops: every stay ends now.
func close_all() -> void:
	for peer_id: int in _open.keys():
		closed(peer_id)
	flush()


## Writes the whole minutes; of the days before `today` also what is left, rounded, since no more comes.
func _write(today: int) -> bool:
	var rows: Array = []
	for key: Vector2i in _waiting:
		var row := _waiting[key]
		var minutes: int = roundi(row.seconds / 60.0) if key.y < today else row.seconds / 60
		if row.visits > 0 or minutes > 0 or not row.saved:
			rows.append({"player_id": key.x, "day": key.y, "visits": row.visits, "minutes": minutes, "last_at": row.last_at / 60 * 60})
	if not rows.is_empty() and (not accounts.is_open() or not accounts.add_player_days(rows)):
		push_warning("ServerActivity: %d day(s) of players not written, kept for the next time" % rows.size())
		return false
	for key: Vector2i in _waiting.keys():
		if key.y < today:
			_waiting.erase(key)
		else:
			_waiting[key].merge({"visits": 0, "seconds": _waiting[key].seconds % 60, "saved": true}, true)
	return true


## Adds the time of an open stay up to `now`, to each day it touches.
func _count(peer_id: int, now: int) -> void:
	var stay := _open[peer_id]
	var account := int(stay.account)
	var from := int(stay.at)
	while from < now:
		var day := DailyRules.day_of(from)
		var until := mini(DailyRules.day_start(day + 1), now)
		_add(account, day, 0, until - from, until)
		from = until
	stay.at = maxi(now, int(stay.at))
	_last[account] = now


func _add(account: int, day: int, visits: int, seconds: int, at: int) -> void:
	var row: Dictionary = _waiting.get_or_add(Vector2i(account, day), {"visits": 0, "seconds": 0, "last_at": 0, "saved": false})
	row.visits += visits
	row.seconds += seconds
	row.last_at = maxi(row.last_at, at)
