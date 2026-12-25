extends RefCounted
## What has to hold in the accounts database after any minigame, however it ended. For every suite that plays with a
## real server:
##   const Database := preload("res://tests/support/minigame_database.gd")
##   check_eq(Database.problems(server.accounts), PackedStringArray(), "The database is consistent")
## It does not fit a database whose scores an admin wiped (AccountStore.wipe_scores): the history of matches stays then.
## minigame_outcomes_test breaks each rule once and sees it reported.

## A rated match moves both players by the same number of points, each rounded on its own.
const ELO_ROUNDING := 1


## One line for each thing that is wrong; empty when all is well.
static func problems(store: AccountStore) -> PackedStringArray:
	var out := PackedStringArray()
	for row: Dictionary in store._select("PRAGMA integrity_check"):
		if str(row.integrity_check) != "ok":
			out.append("integrity_check: %s" % row.integrity_check)
	# Foreign keys are not enforced while the game writes, so a row without its player or match would stay unnoticed.
	for row: Dictionary in store._select("PRAGMA foreign_key_check"):
		out.append("orphan in %s: no such %s" % [row.table, row.parent])
	_each(store, out, "match %s of %s has %s players in %s seats", """SELECT m.id, m.game, COUNT(p.player_id) AS n, COUNT(DISTINCT p.seat) AS seats
			FROM matches m LEFT JOIN match_players p ON p.match_id = m.id GROUP BY m.id
			HAVING n != seats OR n > 2 OR n < CASE WHEN m.game = '%s' AND m.rated = 0 THEN 1 ELSE 2 END""" % EloRules.GAME_ID)
	_each(store, out, "match %s: seat %s left and won", """SELECT m.id, p.seat FROM matches m JOIN match_players p ON p.match_id = m.id
			WHERE p.left = 1 AND p.team = m.winner""")
	_each(store, out, "match %s is unrated but moved the rating of player %s", """SELECT m.id, p.player_id FROM matches m
			JOIN match_players p ON p.match_id = m.id WHERE m.rated = 0 AND p.rating_before != p.rating_after""")
	_each(store, out, "match %s made %s rating points", """SELECT m.id, SUM(p.rating_after - p.rating_before) AS made FROM matches m
			JOIN match_players p ON p.match_id = m.id WHERE m.rated = 1 GROUP BY m.id HAVING ABS(made) > %d""" % ELO_ROUNDING)
	_each(store, out, "player %s: the %s rating is %s, the last rated match says %s", """SELECT r.player_id, r.game, r.rating,
			(SELECT p.rating_after FROM match_players p JOIN matches m ON m.id = p.match_id
				WHERE p.player_id = r.player_id AND m.game = r.game AND m.rated = 1 ORDER BY m.id DESC LIMIT 1) AS last
			FROM ratings r WHERE last IS NULL OR last != r.rating""")
	_each(store, out, "player %s: %s won and %s lost in the %s ratings, the matches say otherwise", """SELECT r.player_id, r.wins, r.losses, r.game
			FROM ratings r JOIN match_players p ON p.player_id = r.player_id JOIN matches m ON m.id = p.match_id AND m.game = r.game AND m.rated = 1
			GROUP BY r.player_id, r.game
			HAVING r.wins != SUM(p.team = m.winner AND p.left = 0) OR r.losses != SUM(m.winner != -1 AND NOT (p.team = m.winner AND p.left = 0))""")
	_each(store, out, "player %s: %s ĐRL in all, the ledger adds up to %s", """SELECT * FROM (SELECT p.id, p.drl_total,
			(SELECT COALESCE(SUM(e.amount), 0) FROM drl_events e WHERE e.player_id = p.id) AS ledger FROM players p) WHERE drl_total != ledger""")
	_each(store, out, "player %s has %s minigame ĐRL on day %s", """SELECT player_id, SUM(amount) AS n, day FROM drl_events WHERE source = '%s'
			GROUP BY player_id, day HAVING n > %d""" % [DrlRules.MINIGAME, DrlRules.MINIGAME_DAY_CAP])
	for kind: Array in [["round:", "scores r ON r.id"], ["lesson:", "scores r ON r.id"], ["match:", "match_players r ON r.match_id"]]:
		_each(store, out, "player %s was paid for %s, which it did not play", """SELECT e.player_id, e.ref FROM drl_events e
				LEFT JOIN %s = CAST(SUBSTR(e.ref, %d) AS INTEGER) AND r.player_id = e.player_id
				WHERE e.ref LIKE '%s%%' AND r.player_id IS NULL""" % [kind[1], str(kind[0]).length() + 1, kind[0]])
	for table: String in ["scores", "ratings", "drl_events", "sessions"]:
		_each(store, out, "deleted player %s still has rows in " + table, """SELECT DISTINCT t.player_id FROM %s t JOIN players p ON p.id = t.player_id
				WHERE p.google_sub LIKE '%s%%'""" % [table, AccountStore.DELETED])
	return out


static func _each(store: AccountStore, out: PackedStringArray, line: String, sql: String) -> void:
	for row: Dictionary in store._select(sql):
		out.append(line % row.values())
