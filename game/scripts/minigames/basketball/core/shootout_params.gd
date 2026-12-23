class_name ShootoutParams
extends Resource
## Tuning of Ném bóng (G6, PD-045), read-only at runtime: data/minigames/basketball/shootout.tres. Court units in a
## 3D frame: x across the court, y along it (towards the shooter, away from the hoop), z height. The rim's centre sits
## above the court origin (0, 0). The view is a first-person camera behind the ball (ShotCamera).

@export_group("Ball and gravity")
@export var gravity: float = 640.0
## Sideways push on a flying ball, along x (0: still air; only a windy Cú ném hôm nay has any, DailyShot).
@export var wind: float = 0.0
@export var ball_radius: float = 6.0
## Height of the ball in the player's hands at release.
@export var release_z: float = 26.0
@export_range(0.0, 1.0) var floor_restitution: float = 0.5
## A flight longer than this counts as a miss.
@export var max_flight_seconds: float = 4.0

@export_group("Hoop")
@export var rim_z: float = 60.0
@export var rim_radius: float = 15.0
@export_range(0.0, 1.0) var rim_restitution: float = 0.45
## Gentle inward funnel when a falling ball grazes the inner edge of the rim (0 keeps raw bounce, e.g. versus).
@export_range(0.0, 1.0) var rim_funnel_strength: float = 0.0
## The backboard: a plane at y = board_y (behind the rim), board_half_width to each side, from board_z_min to board_z_max.
@export var board_y: float = -16.0
@export var board_half_width: float = 40.0
@export var board_z_min: float = 52.0
@export var board_z_max: float = 100.0
@export_range(0.0, 1.0) var board_restitution: float = 0.55
## Share of bounce velocity blended toward the rim when a shot strikes the backboard target square (0 keeps raw bounce).
@export_range(0.0, 1.0) var board_bank_assist: float = 0.0
## The target square on the backboard, drawn and assisted alike: its half width, and its height above the rim (from, to).
@export var bank_half_width: float = 12.0
@export var bank_height := Vector2(4.0, 22.0)
## The ball meets the whole backboard, edges and back included (off: only its front face, by the ball's centre, as the
## versus match was tuned with).
@export var board_solid: bool = false
## Share of the sideways speed the net takes from a ball that scores, so it drops out of the net's bottom (0: none).
@export_range(0.0, 1.0) var net_drag: float = 0.0
## The moving hoop of an Arcade round, one stage each: (round clock it starts at, how far it slides to each side,
## seconds there and back). Empty: the hoop stands still. A stage should last whole periods, so the next one starts
## from the middle. See hoop_x().
@export var hoop_stages: PackedVector3Array = PackedVector3Array()

@export_group("Aim")
## Screen pixels of swipe (towards the hoop) for full power.
@export var max_drag: float = 120.0
## Below this power a release is not a shot.
@export var min_power: float = 0.08
## Landing distance (at rim height) at 0 % and 100 % power.
@export var min_range: float = 60.0
@export var max_range: float = 300.0
## How high above the higher of release and rim the shot peaks.
@export var arc_height: float = 50.0
## How much a swipe's angle off the hoop (on screen) turns the throw on the court.
@export_range(0.0, 2.0) var swipe_side_gain: float = 0.6
## Smooth aim-assist radius (court units around rim centre) and max pull strength (0 disables aim assist).
@export var aim_assist_radius: float = 0.0
@export_range(0.0, 1.0) var aim_assist_strength: float = 0.0
## A swipe within this many degrees of the hoop (on screen) throws straight at it; past it the angle counts from the
## edge of this band, so the aim never jumps (0 turns it off, as in the versus match).
@export_range(0.0, 30.0) var straight_snap_degrees: float = 0.0
## On release a held, steady swipe counts as it was this long before the finger lifted, so the jitter of lifting a
## finger does not move the shot; a swipe that travelled more than release_still_pixels in that time is a flick and
## counts as released (0 seconds turns it off).
@export_range(0.0, 0.25) var release_smooth_seconds: float = 0.0
@export var release_still_pixels: float = 12.0
## Half-width of the sweet-spot band shown on the power ring (share of 0..1 power).
@export_range(0.01, 0.25) var sweet_spot_tolerance: float = 0.08
## Share of the flight (to the rim's height) the aim dots show: part of it in Arcade, all of it in Luyện tập.
@export_range(0.0, 1.0) var preview_fraction: float = 0.25
@export_range(0.0, 1.0) var practice_preview_fraction: float = 1.0
## The guide (the landing ring where the throw meets the rim's height, and the green, ✓ and bell of a throw that goes in)
## shows while aiming in Luyện tập, and in Arcade for this many warm-up throws of each round.
@export var warmup_marker_shots: int = 3

@export_group("Grades")
## A clean make (no rim, no backboard) through this share of the rim's radius around its centre is Hoàn hảo.
@export_range(0.0, 1.0) var perfect_ratio: float = 0.35
## Extra points of a clean make (Bóng sạch) and of a Hoàn hảo, on top of 2 or 3 and the streak bonus.
@export var swish_bonus: int = 1
@export var perfect_bonus: int = 2
## Extra points of a make thrown at the moving hoop.
@export var moving_bonus: int = 0

@export_group("Round")
@export var duration: float = 60.0
## Pause between a resolved shot and the next ball.
@export var next_ball_delay: float = 0.35
## Shots from this distance or farther score 3.
@export var three_point_radius: float = 172.0
## Shooting spots, in order (left three, left two, top three, right two, right three) on an arc in front of the
## hoop, so the first-person camera never turns far from the building behind it; in Arcade the next one after every
## shot.
@export var spots: PackedVector2Array = PackedVector2Array([Vector2(-100, 143), Vector2(-50, 150), Vector2(0, 180),
		Vector2(50, 150), Vector2(100, 143)])
## What the result calls each spot, in the order of `spots`.
@export var spot_names: PackedStringArray = PackedStringArray()

@export_group("Court")
## Lines drawn on the court (court units; the rim's centre is above the origin, y grows towards the shooter).
@export var baseline_y: float = -40.0
@export var key_half_width: float = 63.0
## The key's length from the baseline, and the free-throw circle's and the restricted arc's radii.
@export var key_length: float = 149.0
@export var free_throw_radius: float = 46.0
@export var restricted_radius: float = 32.0
## The hoop's white lattice stand behind the backboard, and its frame base on the ground.
@export var stand_y: float = -30.0
@export var stand_half_width: float = 7.0
@export var base_half_width: float = 22.0
@export var base_depth: float = 30.0
## The ground line of the drawn backdrop (the kerb in front of the hedge).
@export var backdrop_y: float = -200.0
## The concrete walk between the baseline and the kerb: slab size between the joints (court units).
@export var slab_width: float = 60.0
@export var slab_depth: float = 40.0

@export_group("Camera")
## A first-person camera behind the ball (ShotCamera): pixels of focal length, the horizon's screen row, how far
## behind the ball and how high it sits. It always looks straight up the court (it never turns), so everything
## parallel to the building stays level and the flat backdrop matches the perspective.
@export var focal: float = 300.0
@export var horizon_y: float = 120.0
@export var camera_back: float = 70.0
@export var camera_z: float = 66.0
## Points closer than this to the camera are not drawn.
@export var near: float = 8.0
## Seconds the camera glides to the next spot.
@export var camera_move_seconds: float = 0.3


## How far the hoop has slid to the side at `clock` (seconds on the round clock). Plain arithmetic, no sine: the browser
## and the server must get the same number (ShootoutRules.replay).
func hoop_x(clock: float) -> float:
	var reach := 0.0
	for index in range(hoop_stages.size() - 1, -1, -1):
		var stage := hoop_stages[index]
		if clock < stage.x:
			continue
		var turns := (clock - stage.x) / stage.z
		reach = lerpf(hoop_stages[index - 1].y if index > 0 else 0.0, stage.y, minf(turns, 1.0))
		var part := turns - floorf(turns)
		return reach * (16.0 * part * (0.5 - part) if part < 0.5 else -16.0 * (part - 0.5) * (1.0 - part))
	return reach


## The stage of hoop_stages running at `clock`, from 1; 0 while the hoop stands still.
func hoop_stage(clock: float) -> int:
	var stage := 0
	while stage < hoop_stages.size() and clock >= hoop_stages[stage].x:
		stage += 1
	return stage


func spot_point(index: int) -> Vector3:
	var spot := spots[posmod(index, spots.size())]
	return Vector3(spot.x, spot.y, release_z)


func spot_name(index: int) -> String:
	return spot_names[posmod(index, spot_names.size())] if not spot_names.is_empty() else ""


func is_three(index: int) -> bool:
	return spots[posmod(index, spots.size())].length() >= three_point_radius
