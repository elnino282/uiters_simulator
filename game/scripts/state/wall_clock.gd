class_name WallClock
extends RefCounted
## The real time in Việt Nam for the HUD (G10, PD-057): display only. It never touches GameState and has nothing to
## do with quests (PD-020 stays as it is). Static; the caller passes the Unix time, so tests need no clock.

## Việt Nam is UTC+7 all year.
const OFFSET_SECONDS := 7 * 3600
const WEEKDAYS: PackedStringArray = ["CN", "T2", "T3", "T4", "T5", "T6", "T7"]
## Period name and the hour it starts at, in order through the day.
const PERIODS: Array = [["Đêm", 0], ["Sáng", 5], ["Trưa", 11], ["Chiều", 13], ["Tối", 18], ["Đêm", 22]]


## {year, month, day, weekday (0 Sunday), hour, minute} in Việt Nam at Unix time `unix`.
static func vn_now(unix: int) -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(unix + OFFSET_SECONDS)


## The period of the day at `hour` (0 to 23): Sáng, Trưa, Chiều, Tối or Đêm.
static func period_of(hour: int) -> String:
	var name := str(PERIODS[0][0])
	for period: Array in PERIODS:
		if hour >= int(period[1]):
			name = str(period[0])
	return name


## "T2 17/11 · 14:05".
static func date_line(unix: int) -> String:
	var now := vn_now(unix)
	return "%s %02d/%02d · %02d:%02d" % [WEEKDAYS[int(now.weekday)], int(now.day), int(now.month), int(now.hour), int(now.minute)]
