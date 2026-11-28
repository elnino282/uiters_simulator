class_name DrlRules
extends RefCounted
## The rules of điểm rèn luyện (G12a, PD-075; PROGRESSION.md §2.1, §2.2): how many points each source gives, the day
## caps, the bonus for playing with a friend and the school year a total stands for. Static and pure: ServerDrl
## applies them, the client only shows the results. Days are Vietnam days (DailyRules.day_of); weeks start on Monday
## (ServerScores.week_start). The numbers are provisional until the playtest.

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
const CHECKIN_WEEK := "checkin_week"
const RETURN := "return"

## Base points per source.
const POINTS: Dictionary[String, int] = {
	QUEST: 30, EXPLORE: 3, SECRET: 10, MINIGAME: 2, DAILY: 5, DAILY_ALL: 5, CLASS: 5, CHAMPION: 10, CHECKIN: 3,
	CHECKIN_WEEK: 15, RETURN: 5,
}
## A minigame round that sets a personal best or wins a match gives this much more.
const MINIGAME_BONUS := 1
## A classroom lesson in the top 3 gives this much more.
const CLASS_TOP_BONUS := 3
const CLASS_TOP := 3
## Day caps: ĐRL from minigames, and lessons that count.
const MINIGAME_DAY_CAP := 20
const CLASS_PER_DAY := 2
## The day's target shown to the player ("32 / 60 ĐRL").
const DAY_TARGET := 60
## Playing with a friend: +20%, rounded up.
const FRIEND_BONUS := 0.2
## Check-ins in a week (Monday to Sunday) for the week's bonus.
const CHECKINS_PER_WEEK := 5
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


## What a lesson gives: its rank among the whole class (NPCs included, 1 is first).
static func class_points(rank: int, with_friend: bool) -> int:
	return boosted(POINTS[CLASS] + (CLASS_TOP_BONUS if rank >= 1 and rank <= CLASS_TOP else 0), with_friend)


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
