class_name CourtFrame
extends RefCounted
## Between the match's court (x along it, y across, z height; rims above (±hoop_x, 0)) and the frame BallSim works in
## (the rim above its origin, x across, y from the hoop towards the middle of the court). `side` is +1 for the hoop
## at +hoop_x and -1 for the other. Both maps are exact turns, so a ball keeps its path when the frame changes.


static func to_local(world: Vector3, side: int, hoop_x: float) -> Vector3:
	return Vector3(side * world.y, hoop_x - side * world.x, world.z)


static func to_world(local: Vector3, side: int, hoop_x: float) -> Vector3:
	return Vector3(side * (hoop_x - local.y), side * local.x, local.z)


static func velocity_to_local(world: Vector3, side: int) -> Vector3:
	return Vector3(side * world.y, -side * world.x, world.z)


static func velocity_to_world(local: Vector3, side: int) -> Vector3:
	return Vector3(-side * local.y, side * local.x, local.z)


## The point on the court under the rim of `side`.
static func hoop(side: int, hoop_x: float) -> Vector2:
	return Vector2(side * hoop_x, 0.0)
