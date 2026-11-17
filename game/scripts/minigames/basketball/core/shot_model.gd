class_name ShotModel
extends RefCounted
## How good a jump shot is (G8; G8T-2, PD-062): the timing meter. Pure functions over MatchParams. J held with the
## ball runs the meter; letting go inside the green window around the sweet tick is a full-quality shot. The window
## narrows with a defender close by and with the distance to the rim: far shots are harder to time.


## The green half-window (ticks) for a shooter whose nearest defender is `defender_distance` away and who stands
## `rim_distance` from the rim (along x).
static func green_window(defender_distance: float, rim_distance: float, params: MatchParams) -> float:
	var open := clampf(defender_distance / params.pressure_range, 0.0, 1.0)
	var far := clampf((rim_distance - params.easy_range) / (params.hard_range - params.easy_range), 0.0, 1.0)
	return params.green_ticks * lerpf(params.pressure_min, 1.0, open) * lerpf(1.0, params.far_green_min, far)


## 1 for a release inside the green window around the sweet tick, falling to 0 over `falloff_ticks` outside it.
static func quality(hold_ticks: int, defender_distance: float, rim_distance: float, params: MatchParams) -> float:
	var off := absf(float(hold_ticks - params.sweet_tick)) - green_window(defender_distance, rim_distance, params)
	return clampf(1.0 - off / params.falloff_ticks, 0.0, 1.0)


## How far from the rim's centre a shot of `shot_quality` from `distance` may land.
static func error_radius(shot_quality: float, distance: float, params: MatchParams) -> float:
	return lerpf(params.max_error, params.min_error, shot_quality) + maxf(distance - params.free_range, 0.0) * params.distance_error
