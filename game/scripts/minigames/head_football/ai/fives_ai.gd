class_name FivesAI
extends RefCounted
## Targets are computed in the team's attacking frame.
const R = FivesRules


static func keeper_target(side: int, ball: Vector2) -> Vector2:
	var local := R.oriented(ball, side)
	var depth := clampf(32.0 - local.x * 0.16, 12.0, 26.0)
	var offset := clampf((local.y - R.MID.y) * 0.68, -R.MOUTH + 7, R.MOUTH - 7)
	return R.oriented(Vector2(depth, R.MID.y + offset), side)
