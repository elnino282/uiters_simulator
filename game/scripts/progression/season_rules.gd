class_name SeasonRules
extends RefCounted
## Which seasonal event runs (G12e, PD-077). Static and pure; days are Vietnam days (DailyRules.day_of).


## The Vietnam day number of "YYYY-MM-DD" (-1 if it does not parse).
static func day_number(date: String) -> int:
	var parts := date.split("-")
	if parts.size() != 3 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return -1
	var unix := Time.get_unix_time_from_datetime_dict({"year": int(parts[0]), "month": int(parts[1]), "day": int(parts[2]),
			"hour": 0, "minute": 0, "second": 0})
	# Midnight of that date read as UTC is 7 hours after midnight in Vietnam: the same Vietnam day.
	return DailyRules.day_of(int(unix))


## "2026-12-31" as "31/12" ("" if it does not parse).
static func short_date(date: String) -> String:
	var parts := date.split("-")
	return "%d/%d" % [int(parts[2]), int(parts[1])] if day_number(date) >= 0 else ""


## Whether `event` runs at Unix time `now` (a yearly one: in its first year or a later one).
static func runs(event: SeasonalEvent, now: int) -> bool:
	if event == null:
		return false
	var day := DailyRules.day_of(now)
	if not event.yearly:
		return day >= day_number(event.first_day) and day <= day_number(event.last_day)
	var year := int(Time.get_datetime_dict_from_unix_time(now + DailyRules.TIME_ZONE).year)
	# The run that started last year too: an event may go past New Year.
	for later: int in [year - 1 - _year(event.first_day), year - _year(event.first_day)]:
		if later >= 0 and day >= day_number(_later(event.first_day, later)) and day <= day_number(_later(event.last_day, later)):
			return true
	return false


## The month a yearly event comes back in (1 to 12); 0 for one that does not.
static func return_month(event: SeasonalEvent) -> int:
	return int(event.first_day.get_slice("-", 1)) if event != null and event.yearly else 0


static func _year(date: String) -> int:
	return int(date.get_slice("-", 0))


## `date` ("YYYY-MM-DD") `years` later.
static func _later(date: String, years: int) -> String:
	return "%04d%s" % [_year(date) + years, date.substr(4)]


## The event running at `now`, or `forced` (an event ID, dev builds) whatever the date; null for none.
static func active(list: SeasonalEventList, now: int, forced: StringName = &"") -> SeasonalEvent:
	if list == null:
		return null
	if not forced.is_empty():
		return list.find(forced)
	for event in list.events:
		if runs(event, now):
			return event
	return null


## The ĐRL multiplier of `game` under `event` (1.0 without one).
static func multiplier(event: SeasonalEvent, game: String) -> float:
	return event.drl_multiplier if event != null and event.multiplier_games.has(game) else 1.0
