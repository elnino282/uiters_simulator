class_name AnalyticsStore
extends RefCounted
## The SQL of the admin page's numbers (PD-128), read through AccountStore.read on the server's one connection: a second
## one would keep a player's score from being saved while it reads. Each function is one query over the Vietnam days `first`
## to `last` and answers its rows, or null when the database could not; ServerAnalytics runs one of them in a frame.
## docs/ANALYTICS.md defines every number. Counts only: no name, no account, no room code.

const RETENTION_DAYS := 30
const MONTH := 30
const ALIVE := "google_sub NOT LIKE '" + AccountStore.DELETED + "%'"
const BORN := "(CAST(strftime('%s', created_at) AS INTEGER) + 25200) / 86400"
const PLAYED := "(created_at + 25200) / 86400"
const ENDED := "(ended_at + 25200) / 86400"
## Two people or more: a match may begin with one, the others played by the computer, and then nobody met anybody.
const TOGETHER := "(SELECT COUNT(*) FROM match_players t WHERE t.match_id = m.id) > 1"
## The upper ends of the playtime groups, in minutes.
const PLAYTIME := [5, 15, 30, 60, 180, 600]

var accounts: AccountStore


func _init(store: AccountStore) -> void:
	accounts = store


# --- growth ---

## [{day, active, visits, minutes}] of the days with anyone online.
func days(first: int, last: int) -> Variant:
	return accounts.read("""SELECT day, COUNT(*) AS active, SUM(visits) AS visits, SUM(minutes) AS minutes FROM player_days
			WHERE day BETWEEN ? AND ? GROUP BY day ORDER BY day""", [first, last])


## [{day, count}] of the accounts created, and with day null how many there are in all.
func born(first: int, last: int) -> Variant:
	return accounts.read("""SELECT %s AS day, COUNT(*) AS count FROM players WHERE %s GROUP BY day
			HAVING day BETWEEN ? AND ? UNION ALL SELECT NULL, COUNT(*) FROM players WHERE %s""" % [BORN, ALIVE, ALIVE], [first, last])


## [{day, gap, count}]: on `day`, `count` people were online whose next day online came `gap` days later (MONTH for none
## or later). within() makes the rolling 7 and 30 days of it, without counting everybody again for each day.
func gaps(first: int, last: int) -> Variant:
	return accounts.read("""SELECT day, gap, COUNT(*) AS count FROM (SELECT day,
			min(COALESCE(LEAD(day) OVER (PARTITION BY player_id ORDER BY day) - day, %d), %d) AS gap FROM player_days
			WHERE day BETWEEN ? AND ?) GROUP BY day, gap""" % [MONTH, MONTH], [first - MONTH + 1, last])


## Of the rows of gaps(): for each day `first` to `last` how many different people were online on it or in the
## `window` - 1 days before. A person online on day d counts for d … d + window - 1, or until they are online again.
static func within(rows: Array, first: int, last: int, window: int) -> Array[int]:
	var change := {}
	for row: Dictionary in rows:
		var day := int(row.day)
		var until := day + mini(int(row.gap), window)
		change[day] = int(change.get(day, 0)) + int(row.count)
		change[until] = int(change.get(until, 0)) - int(row.count)
	var out: Array[int] = []
	var people := 0
	for day in range(first - MONTH + 1, last + 1):
		people += int(change.get(day, 0))
		if day >= first:
			out.append(people)
	return out


## [{days, people}]: how many people were online on how many of the days.
func days_each(first: int, last: int) -> Variant:
	return accounts.read("""SELECT days, COUNT(*) AS people FROM (SELECT COUNT(*) AS days FROM player_days
			WHERE day BETWEEN ? AND ? GROUP BY player_id) GROUP BY days ORDER BY days""", [first, last])


## [{upto, people}]: how long people were online in all, by PLAYTIME (0: longer than the last one); only those whose time
## was recorded.
func playtime(first: int, last: int) -> Variant:
	var cases := ""
	for minutes: int in PLAYTIME:
		cases += " WHEN minutes < %d THEN %d" % [minutes, minutes]
	return accounts.read("""SELECT CASE%s ELSE 0 END AS upto, COUNT(*) AS people FROM (SELECT SUM(minutes) AS minutes
			FROM player_days WHERE day BETWEEN ? AND ? GROUP BY player_id HAVING SUM(last_at) > 0) GROUP BY upto""" % cases, [first, last])


# --- retention ---

## [{born, after, count}]: of the accounts created on day `born`, how many were online `after` days later.
func kept(first: int, last: int) -> Variant:
	return accounts.read("""WITH born AS (SELECT id, %s AS day FROM players WHERE %s)
			SELECT b.day AS born, d.day - b.day AS after, COUNT(*) AS count FROM born b JOIN player_days d
			ON d.player_id = b.id AND d.day BETWEEN b.day AND b.day + %d
			WHERE b.day BETWEEN ? AND ? GROUP BY b.day, after""" % [BORN, ALIVE, RETENTION_DAYS], [first, last])


# --- the new players' journey ---

## One row: of the accounts created on these days, how many did each thing. `until_today`: the ones created before `today`,
## who have had a next day.
func journey(first: int, last: int, quest_id: String, today: int) -> Variant:
	return accounts.read("""WITH born AS MATERIALIZED (SELECT id, %s AS day, avatar_json != '' AS look,
				CASE WHEN json_valid(progress_json) THEN progress_json ELSE '{}' END AS progress FROM players WHERE %s),
			fresh AS MATERIALIZED (SELECT id, day, look, json_extract(progress, '$.quest_status.' || ?) AS status,
				json_extract(progress, '$.quest_step.' || ?) AS step FROM born WHERE day BETWEEN ? AND ?)
			SELECT COUNT(*) AS created, COALESCE(SUM(look), 0) AS look,
			COALESCE(SUM(COALESCE(status = 2 OR (status = 1 AND step >= 1), 0)), 0) AS step1,
			COALESCE(SUM(COALESCE(status = 2 OR (status = 1 AND step >= 2), 0)), 0) AS step2,
			COALESCE(SUM(COALESCE(status = 2 OR (status = 1 AND step >= 3), 0)), 0) AS step3,
			COALESCE(SUM(COALESCE(status = 2, 0)), 0) AS step4,
			COALESCE(SUM(EXISTS (SELECT 1 FROM scores s WHERE s.player_id = f.id)
				OR EXISTS (SELECT 1 FROM match_players m WHERE m.player_id = f.id)), 0) AS played,
			COALESCE(SUM(EXISTS (SELECT 1 FROM friendships r WHERE r.user_a = f.id AND r.status = 1)
				OR EXISTS (SELECT 1 FROM friendships r WHERE r.user_b = f.id AND r.status = 1)), 0) AS friend,
			COALESCE(SUM(day < ?), 0) AS until_today,
			COALESCE(SUM(day < ? AND EXISTS (SELECT 1 FROM player_days d WHERE d.player_id = f.id AND d.day > f.day)), 0) AS back
			FROM fresh f""" % [BORN, ALIVE], [quest_id, quest_id, first, last, today, today])


# --- games ---

## [{game, day, count}] of the saved rounds.
func rounds(first: int, last: int) -> Variant:
	return accounts.read("SELECT game, %s AS day, COUNT(*) AS count FROM scores WHERE created_at >= ? AND created_at < ? GROUP BY game, day" % PLAYED,
			_between(first, last))


## [{game, people}] of the saved rounds.
func round_people(first: int, last: int) -> Variant:
	return accounts.read("SELECT game, COUNT(DISTINCT player_id) AS people FROM scores WHERE created_at >= ? AND created_at < ? GROUP BY game",
			_between(first, last))


## [{game, day, count, quit: how many of them somebody left before the end}] of the online matches.
func matches(first: int, last: int) -> Variant:
	return accounts.read("""SELECT game, %s AS day, COUNT(*) AS count, SUM(EXISTS (SELECT 1 FROM match_players p
			WHERE p.match_id = m.id AND p.left != 0)) AS quit FROM matches m WHERE ended_at >= ? AND ended_at < ? AND %s GROUP BY game, day""" % [ENDED, TOGETHER],
			_between(first, last))


func match_people(first: int, last: int) -> Variant:
	return accounts.read("""SELECT m.game AS game, COUNT(DISTINCT p.player_id) AS people FROM matches m JOIN match_players p ON p.match_id = m.id
			WHERE m.ended_at >= ? AND m.ended_at < ? AND %s GROUP BY m.game""" % TOGETHER, _between(first, last))


## [{variant, count, people, score, accuracy, won}] of one game's rounds: by song, level or subject.
func variants(game: String, first: int, last: int) -> Variant:
	return accounts.read("""SELECT song_id AS variant, COUNT(*) AS count, COUNT(DISTINCT player_id) AS people, AVG(score) AS score,
			AVG(accuracy) AS accuracy, SUM(CASE WHEN json_valid(detail_json) THEN COALESCE(json_extract(detail_json, '$.won'), 0) ELSE 0 END = 1) AS won
			FROM scores WHERE game = ? AND created_at >= ? AND created_at < ? GROUP BY song_id ORDER BY count DESC LIMIT 40""",
			[game] + _between(first, last))


## [{day, people}] who played `game` on each day, and with day null in all, `again` of them on two days or more.
func players_of(game: String, first: int, last: int) -> Variant:
	var span := _between(first, last)
	return accounts.read("""WITH played AS MATERIALIZED (SELECT DISTINCT player_id, %s AS day FROM scores WHERE game = ? AND created_at >= ? AND created_at < ?
			UNION SELECT p.player_id, %s FROM matches m JOIN match_players p ON p.match_id = m.id WHERE m.game = ? AND m.ended_at >= ? AND m.ended_at < ? AND %s)
			SELECT day, COUNT(*) AS people, 0 AS again FROM played GROUP BY day
			UNION ALL SELECT NULL, COUNT(*), COALESCE(SUM(days > 1), 0) FROM (SELECT COUNT(*) AS days FROM played GROUP BY player_id)""" % [PLAYED, ENDED, TOGETHER],
			[game] + span + [game] + span)


# --- people together ---

## One row: the people online on the days `first` to `last`, those of them with a friend, and those who played an online match.
func together(first: int, last: int) -> Variant:
	return accounts.read("""WITH active AS MATERIALIZED (SELECT DISTINCT player_id FROM player_days WHERE day BETWEEN ? AND ?),
			friendly AS MATERIALIZED (SELECT user_a AS id FROM friendships WHERE status = 1 UNION SELECT user_b FROM friendships WHERE status = 1),
			matched AS MATERIALIZED (SELECT DISTINCT p.player_id AS id FROM matches m JOIN match_players p ON p.match_id = m.id
				WHERE m.ended_at >= ? AND m.ended_at < ? AND %s)
			SELECT COUNT(*) AS active, COALESCE(SUM(player_id IN (SELECT id FROM friendly)), 0) AS with_friend,
			COALESCE(SUM(player_id IN (SELECT id FROM matched)), 0) AS online_players FROM active""" % TOGETHER, [first, last] + _between(first, last))


## One row: the online matches, those with two friends in them, and the reports and blocks made.
func between_people(first: int, last: int) -> Variant:
	var span := _between(first, last)
	return accounts.read("""SELECT (SELECT COUNT(*) FROM matches m WHERE ended_at >= ? AND ended_at < ? AND %s) AS matches,
			(SELECT COUNT(DISTINCT m.id) FROM friendships f CROSS JOIN match_players p ON p.player_id = f.user_a
				CROSS JOIN match_players q ON q.match_id = p.match_id AND q.player_id = f.user_b
				CROSS JOIN matches m ON m.id = p.match_id WHERE f.status = 1 AND m.ended_at >= ? AND m.ended_at < ?) AS friend_matches,
			(SELECT COUNT(*) FROM reports WHERE created_at >= ? AND created_at < ?) AS reports,
			(SELECT COUNT(*) FROM blocks WHERE created_at >= ? AND created_at < ?) AS blocks""" % TOGETHER, span + span + span + span)


## [{day, count}] of the friendships asked for on these days and accepted since.
func friends(first: int, last: int) -> Variant:
	return accounts.read("SELECT %s AS day, COUNT(*) AS count FROM friendships WHERE status = 1 AND created_at >= ? AND created_at < ? GROUP BY day" % PLAYED,
			_between(first, last))


## [{source, count, people}] of the ĐRL earned (DrlRules).
func earned(first: int, last: int) -> Variant:
	return accounts.read("""SELECT source, COUNT(*) AS count, COUNT(DISTINCT player_id) AS people FROM drl_events
			WHERE day BETWEEN ? AND ? GROUP BY source ORDER BY people DESC, source""", [first, last])


static func _between(first: int, last: int) -> Array:
	return [DailyRules.day_start(first), DailyRules.day_start(last + 1)]
