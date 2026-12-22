class_name DrlRules
extends RefCounted
## The rules of điểm rèn luyện (G12a, PD-075; PROGRESSION.md §2.1, §2.2): how many points each source gives, the day
## caps, the check-in card, the bonus for playing with a friend and the school year a total stands for. Static and
## pure: ServerDrl applies them, the client only shows the results (DrlTable lists them). Days are Vietnam days
## (DailyRules.day_of). The numbers are provisional until the playtest.

## Sources (the `source` column of drl_events). The `ref` makes each award unique: see ServerDrl.
const QUEST := "quest"
const EXPLORE := "explore"
const SECRET := "secret"
const MINIGAME := "minigame"
const DAILY := "daily"
const DAILY_ALL := "daily_all"
const CLASS := "class"
const CHAMPION := "champion"
const CHECKIN := "checkin"
## A full check-in card. The stored ID is from when the bonus was the week's (before PX-25); rows keep it.
const CHECKIN_CARD := "checkin_week"
const RETURN := "return"

## Base points per source.
const POINTS: Dictionary[String, int] = {
	QUEST: 30, EXPLORE: 3, SECRET: 10, MINIGAME: 2, DAILY: 5, DAILY_ALL: 5, CLASS: 5, CHAMPION: 10, CHECKIN: 3,
	CHECKIN_CARD: 15, RETURN: 5,
}
## What the player reads for each source ("+3 ĐRL · điểm danh").
const NAMES: Dictionary[String, String] = {
	QUEST: "nhiệm vụ đầu tiên", EXPLORE: "nơi mới", SECRET: "bí mật UIT", MINIGAME: "minigame", DAILY: "thử thách ngày",
	DAILY_ALL: "đủ %d thử thách" % DailyRules.PER_DAY, CLASS: "lớp học", CHAMPION: "Thủ khoa tuần", CHECKIN: "điểm danh",
	CHECKIN_CARD: "đủ %d dấu" % CHECKINS_PER_CARD, RETURN: "ngày trở lại",
}
## A minigame round that sets a personal best or wins a match gives this much more.
const MINIGAME_BONUS := 1
## Day caps: ĐRL from minigames, and lessons that count.
const MINIGAME_DAY_CAP := 20
const CLASS_PER_DAY := 2
## What a lesson gives by the step its points were taken at: from the first number on, the second.
const CLASS_LADDER: Array[Vector2i] = [Vector2i(5, 3), Vector2i(10, 5), Vector2i(15, 8)]
## The day's goal shown to the player ("32 / 40 ĐRL"). Not a cap: ĐRL past it counts. Below ordinary_day_max().
const DAY_TARGET := 40
## Playing with a friend: +20%, rounded up.
const FRIEND_BONUS := 0.2
## Check-ins that fill a card (PX-25): one a day, whatever days they fall on. A full card gives its bonus and the next
## check-in starts a new one.
const CHECKINS_PER_CARD := 5
## The Monday of the week the cards replaced the weekly bonus: check-ins from then on are on the cards, so nobody lost
## the ones of that week and older weeks are not paid again.
const CARDS_SINCE := "2026-12-21"
## The days away that earn the return bonus.
const RETURN_DAYS := 3
## ĐRL per school year; graduation at four years.
const PER_YEAR := 200
const GRADUATION := 800
const MAX_YEAR := 4


## `points` with the friend bonus (+20%, rounded up) and a seasonal multiplier (rounded up).
static func boosted(points: int, with_friend: bool, multiplier: float = 1.0) -> int:
	var value := float(points) * multiplier
	if with_friend:
		value *= 1.0 + FRIEND_BONUS
	return ceili(value - 0.000001)


## What a minigame round gives before the cap.
static func minigame_points(record_or_win: bool, with_friend: bool, multiplier: float = 1.0) -> int:
	return boosted(POINTS[MINIGAME] + (MINIGAME_BONUS if record_or_win else 0), with_friend, multiplier)


static func class_points(step: int, with_friend: bool) -> int:
	var base := 0
	for rung in CLASS_LADDER:
		if step >= rung.x:
			base = rung.y
	return boosted(base, with_friend)


## The most a player alone gets on an ordinary day: the check-in, every daily challenge, the minigame cap and the best
## lessons. Without what comes once or now and then (first visits, a full card, the return, Thủ khoa).
static func ordinary_day_max() -> int:
	return POINTS[CHECKIN] + DailyRules.PER_DAY * POINTS[DAILY] + POINTS[DAILY_ALL] + MINIGAME_DAY_CAP \
			+ CLASS_PER_DAY * CLASS_LADDER.back().y


## The names of `sources` for the notice, each once: "điểm danh, đủ 5 dấu".
static func reason_text(sources: Array) -> String:
	var names := PackedStringArray()
	for source: Variant in sources:
		var name := str(NAMES.get(str(source), ""))
		if not name.is_empty() and not names.has(name):
			names.append(name)
	return ", ".join(names)


## `points` cut to what is left of the day's minigame cap after `used_today`.
static func capped_minigame(points: int, used_today: int) -> int:
	return clampi(points, 0, maxi(0, MINIGAME_DAY_CAP - used_today))


## The school year (1 to 4) for a total.
static func year_of(drl: int) -> int:
	return mini(MAX_YEAR, 1 + floori(float(maxi(drl, 0)) / PER_YEAR))


static func graduated(drl: int) -> bool:
	return drl >= GRADUATION


## The badge shown before the name: the year, or 5 once graduated.
static func badge_of(drl: int) -> int:
	return MAX_YEAR + 1 if graduated(drl) else year_of(drl)


## The total at which the next year (or graduation) starts; -1 once graduated.
static func next_year_at(drl: int) -> int:
	return -1 if graduated(drl) else year_of(drl) * PER_YEAR


## Whether a login after one on Unix time `previous` (0: none) earns the return bonus at `now`.
static func is_return(previous: int, now: int) -> bool:
	return previous > 0 and DailyRules.day_of(now) - DailyRules.day_of(previous) >= RETURN_DAYS
