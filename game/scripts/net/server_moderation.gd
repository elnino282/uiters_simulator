class_name ServerModeration
extends RefCounted
## Blocks and reports on the server (PD-084), kept out of NetServer. A player blocks or reports a member of its room
## (the peer it picked); a block is saved (AccountStore.blocks), removes any friendship or request between the two and
## keeps them apart: no chat either way (ServerChat), no friend request (ServerFriends), no invitation to meet
## (ServerMeets) or into a match (ServerMatches), and those waiting end at once (cut). The blocker lifts it from the Bạn bè tab. A report is saved with the latest lines of the room's
## chat for the owner, who reads them and mutes or bans with the moderation CLI; the server only reads those mutes
## and bans (ServerChat, ServerLogin). Players are told through the friends channel's events.
## OPS-02: a ban written while the player is online ends its connection at the next check (tick, every
## ModerationRules.BAN_CHECK_SECONDS), and meanwhile it invites nobody (is_banned). Reports of the same pair within
## MERGE_SECONDS make one row, and a reporter has at most MAX_OPEN_REPORTS open ones.
## SEC-M6: blocking and lifting a block count against NetServer's shared limit of database requests (may_query), and
## blocking a player blocked already only says so again: nothing is written and no list is sent.
## SEC-L7: a player may also report the private messages of a friend, or of a player it blocked, from the Bạn bè tab
## (report_whispers): the report takes the pair's latest private messages that ServerFriends keeps in memory, under the
## same rate, merging and open-report limits as a room report. Context lines keep what was said, before the word filter.

var net: NetFriends
var accounts: AccountStore
var login: ServerLogin
var chat: ServerChat
## peer → room code; peer → display name (NetServer).
var room_of: Callable
var name_of: Callable
## Called with an account whose friends list changed (ServerFriends.presence_changed's per-player push).
var list_changed: Callable = func(_account: int) -> void: pass
## Called with two peers when one blocks the other: what waits between them ends (NetServer sets it).
var cut: Callable = func(_a: int, _b: int) -> void: pass
## Called with a peer whose account is banned: NetServer tells it, ends its play and closes its connection.
var kick: Callable = func(_peer: int) -> void: pass
## The latest private messages between two accounts (ServerFriends.whispers_between; NetServer sets it).
var whispers_between: Callable = func(_a: int, _b: int) -> Array: return []
## Called with the reason of each report saved as a new row (ServerDiscordFeed.report_added; NetServer sets it).
var report_saved: Callable = func(_reason: int) -> void: pass
## Whether the peer may make one more database request now (NetServer's shared limit; NetServer sets it).
var may_query: Callable = func(_peer: int) -> bool: return true
## Unix seconds, and seconds for the rate (tests replace them).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var uptime: Callable = RemotePlayer.now
var _reports := RateLimit.new(ModerationRules.REPORT_RATE, ModerationRules.REPORT_BURST)
## account → the accounts it has a block with (either way), loaded when first needed.
var _ties: Dictionary[int, Array] = {}
## Uptime of the next ban check.
var _next_ban_check: float = 0.0


func _init(net_friends: NetFriends, store: AccountStore, server_login: ServerLogin, server_chat: ServerChat,
		peer_room: Callable, peer_name: Callable) -> void:
	net = net_friends
	accounts = store
	login = server_login
	chat = server_chat
	room_of = peer_room
	name_of = peer_name
	chat.blocked = is_blocked
	chat.muted_until = muted_until
	net.block_requested.connect(func(peer_id: int, target: int) -> void:
		if may_query.call(peer_id):
			block(peer_id, target))
	net.unblock_requested.connect(func(peer_id: int, other: int) -> void:
		if may_query.call(peer_id):
			unblock(peer_id, other))
	net.report_requested.connect(report)
	net.whisper_report_requested.connect(func(peer_id: int, account_id: int, reason: int) -> void:
		if may_query.call(peer_id):
			report_whispers(peer_id, account_id, reason))


## Whether there is a block between the players of two peers, either way.
func is_blocked(peer_a: int, peer_b: int) -> bool:
	var a := login.account_of(peer_a)
	var b := login.account_of(peer_b)
	return a != 0 and b != 0 and _ties_of(a).has(b)


## Whether there is a block between two accounts, either way.
func accounts_blocked(a: int, b: int) -> bool:
	return a != 0 and b != 0 and _ties_of(a).has(b)


## Until when the peer's account may not chat (Unix seconds; 0 for none): a chat mute, or a ban that came while it
## was online.
func muted_until(peer_id: int) -> int:
	var account := login.account_of(peer_id)
	if account == 0:
		return 0
	var row := accounts.restrictions(account)
	return maxi(int(row.get("chat_muted_until", 0)), int(row.get("banned_until", 0)))


## Whether the peer's account is banned now (a ban the CLI wrote after its login).
func is_banned(peer_id: int) -> bool:
	var account := login.account_of(peer_id)
	return account != 0 and int(accounts.restrictions(account).get("banned_until", 0)) > int(clock.call())


## Tells the peer that `account`, which it logs in with or is logged in as, is locked until `until`, and why
## (AccountLock). Only a peer that proved the account is its own is told: ServerLogin checks the login first.
func tell_ban(peer_id: int, account: int, until: int) -> void:
	net.send_event(peer_id, AccountLock.EVENT, AccountLock.to_text(until, accounts.ban_code(account, until), account,
			int(clock.call())))


## Every frame (NetServer); every BAN_CHECK_SECONDS it reads the bans of the logged-in players and kicks the banned ones,
## who then cannot log in again until the ban ends (ServerLogin).
func tick() -> void:
	var now := float(uptime.call())
	if now < _next_ban_check:
		return
	_next_ban_check = now + ModerationRules.BAN_CHECK_SECONDS
	for peer in login.logged_in_peers():
		if is_banned(peer):
			kick.call(peer)


## The peer blocks the member `target` of its room.
func block(peer_id: int, target: int) -> void:
	var me := login.account_of(peer_id)
	var other := _member_account(peer_id, target)
	if me == 0 or other == 0:
		net.send_refused(peer_id, FriendRules.Refusal.NOT_HERE)
		return
	if accounts.blocks(me, other):
		net.send_event(peer_id, "blocked", str(name_of.call(target)))  # already blocked: nothing changes
		return
	if not accounts.block(me, other, int(clock.call())):
		net.send_refused(peer_id, FriendRules.Refusal.NOT_SAVED)  # the database could not write it
		return
	_ties.erase(me)
	_ties.erase(other)
	cut.call(peer_id, target)
	net.send_event(peer_id, "blocked", str(name_of.call(target)))
	list_changed.call(me)
	list_changed.call(other)


## The peer lifts the block it put on account `other`.
func unblock(peer_id: int, other: int) -> void:
	var me := login.account_of(peer_id)
	if me == 0 or not accounts.unblock(me, other):
		return
	_ties.erase(me)
	_ties.erase(other)
	list_changed.call(me)


## The peer reports the member `target` of its room for `reason` (ModerationRules.Reason); the room's latest chat
## lines go with it. An open report of the same pair from the last MERGE_SECONDS takes the new lines instead of a new
## row (keeping its reason); a reporter with MAX_OPEN_REPORTS open reports is refused until the owner handles some.
func report(peer_id: int, target: int, reason: int) -> void:
	var me := login.account_of(peer_id)
	var other := _member_account(peer_id, target)
	if me == 0 or other == 0 or not ModerationRules.is_reason(reason):
		net.send_refused(peer_id, FriendRules.Refusal.NOT_HERE)
		return
	var code: String = room_of.call(peer_id)
	_save_report(peer_id, me, other, reason, code, chat.history(code), str(name_of.call(target)))


## The peer reports the private messages of account `other` for `reason` (SEC-L7): a friend, a player with a request
## between the two, a player the peer blocked, or one it exchanged private messages with in the last
## ModerationRules.WHISPER_KEEP_SECONDS. The report keeps their latest private messages (room WHISPER_ROOM).
func report_whispers(peer_id: int, other: int, reason: int) -> void:
	var me := login.account_of(peer_id)
	var lines: Array = whispers_between.call(me, other) if me != 0 else []
	var known := me != 0 and other != me and other > 0 and (not lines.is_empty() \
			or not accounts.friendship(me, other).is_empty() or accounts.blocks(me, other))
	var row := accounts.player(other) if known else {}
	if row.is_empty() or accounts.is_deleted(other) or not ModerationRules.is_reason(reason):
		net.send_refused(peer_id, FriendRules.Refusal.UNKNOWN_PLAYER if me != 0 else FriendRules.Refusal.NOT_LOGGED_IN)
		return
	_save_report(peer_id, me, other, reason, ModerationRules.WHISPER_ROOM, lines, str(row.get("name", "")))


## Saves a report of account `other` by `me` with `lines` of context, or joins it to an open one of the same pair from
## the last MERGE_SECONDS (keeping its reason), within the report rate and MAX_OPEN_REPORTS; tells the peer.
func _save_report(peer_id: int, me: int, other: int, reason: int, room: String, lines: Array, shown_name: String) -> void:
	if not _reports.allow(me, float(uptime.call())):
		net.send_refused(peer_id, FriendRules.Refusal.TOO_FAST)
		return
	var now := int(clock.call())
	var earlier := accounts.open_report(me, other, now - ModerationRules.MERGE_SECONDS)
	if not earlier.is_empty():
		var kept: Variant = JSON.parse_string(str(earlier.context_json))
		accounts.set_report_context(int(earlier.id), JSON.stringify(ModerationRules.merge_context(
				kept if kept is Array else [], lines)))
	elif accounts.open_report_count(me) >= ModerationRules.MAX_OPEN_REPORTS:
		net.send_refused(peer_id, FriendRules.Refusal.TOO_MANY_REPORTS)
		return
	else:
		if accounts.add_report(me, other, reason, room, JSON.stringify(lines), now) > 0:
			report_saved.call(reason)
	net.send_event(peer_id, "reported", shown_name)


## A player who left forgets nothing: blocks are saved. Only the cache of a gone account may go.
func forget(account_id: int) -> void:
	_ties.erase(account_id)


## The account of `target` if it is another logged-in member of the peer's room, else 0.
func _member_account(peer_id: int, target: int) -> int:
	var code: String = room_of.call(peer_id)
	if target == peer_id or code.is_empty() or room_of.call(target) != code:
		return 0
	return login.account_of(target)


func _ties_of(account: int) -> Array:
	if not _ties.has(account):
		_ties[account] = accounts.block_ties(account)
	return _ties[account]
