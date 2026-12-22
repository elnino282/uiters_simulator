class_name DailyShot
extends RefCounted
## Cú ném hôm nay (PX-37): one set of SHOTS throws a day, the same for everyone from the day's number alone, with one
## twist. Unlimited tries, the best one counts; nothing goes to the server, and there is no streak of days. Pure data:
## the set is a ShootoutParams with its own spots (and wind), which ShootoutRules plays as `daily`.

const SHOTS := 10
## The twists follow one another day by day.
enum Twist { WIND_LEFT, FAR, WIND_RIGHT, SIDES }
const NAMES: Dictionary[Twist, String] = {
	Twist.WIND_LEFT: "Gió nhẹ sang trái", Twist.FAR: "Toàn ném xa",
	Twist.WIND_RIGHT: "Gió nhẹ sang phải", Twist.SIDES: "Hai bên cánh",
}
## Sideways push of the wind days (court units per second squared): a straight throw lands about a rim's radius off.
const WIND := 30.0
## Where a day's spots lie: x from 0 (either side) and y, in whole court units, least and most.
const NEAR_X := Vector2i(0, 90)
const NEAR_Y := Vector2i(144, 172)
const FAR_X := Vector2i(0, 70)
const FAR_Y := Vector2i(176, 190)
const SIDES_X := Vector2i(70, 100)
const SIDES_Y := Vector2i(140, 156)
const SHARE_FORMAT := "UITERS SIMULATOR %s · Cú ném hôm nay %d/%d\n%s"


static func twist_of(day: int) -> Twist:
	return posmod(day, NAMES.size()) as Twist


static func twist_name(day: int) -> String:
	return NAMES[twist_of(day)]


## The set of day `day` (DailyRules.day_of): `base` with the day's spots and wind.
static func params_for(base: ShootoutParams, day: int) -> ShootoutParams:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("daily_shot %d" % day)
	var twist := twist_of(day)
	var x_range := NEAR_X
	var y_range := NEAR_Y
	if twist == Twist.FAR:
		x_range = FAR_X
		y_range = FAR_Y
	elif twist == Twist.SIDES:
		x_range = SIDES_X
		y_range = SIDES_Y
	var side := 1 if rng.randi_range(0, 1) == 1 else -1
	var spots := PackedVector2Array()
	for index in SHOTS:
		spots.append(Vector2(side * rng.randi_range(x_range.x, x_range.y), rng.randi_range(y_range.x, y_range.y)))
		# Side to side on a Hai bên cánh day, else as it falls.
		side = -side if twist == Twist.SIDES or rng.randi_range(0, 1) == 1 else side
	var params := base.duplicate() as ShootoutParams
	params.spots = spots
	params.spot_names = PackedStringArray()
	params.wind = -WIND if twist == Twist.WIND_LEFT else (WIND if twist == Twist.WIND_RIGHT else 0.0)
	return params


## "22/12" of day `day` (Vietnam time).
static func date_text(day: int) -> String:
	var date := Time.get_date_dict_from_unix_time(day * DailyRules.DAY)
	return "%d/%d" % [int(date.day), int(date.month)]


static func makes_of(shots: Array[bool]) -> int:
	return shots.count(true)


## The text a player passes on: the date, the count, a mark per throw and the game's `page` when there is one.
static func share_text(day: int, shots: Array[bool], page: String) -> String:
	var marks := ""
	for made in shots:
		marks += "🏀" if made else "⬜"
	var text := SHARE_FORMAT % [date_text(day), makes_of(shots), shots.size(), marks]
	return text if page.is_empty() else text + "\n" + page
