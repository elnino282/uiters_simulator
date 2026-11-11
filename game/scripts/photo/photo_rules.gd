class_name PhotoRules
extends RefCounted
## Pure photo rules (PD-035). The viewfinder stays centred on the player (owner, 2026-11-11: no aiming), so a shot
## is valid when the player stands within the nearest landmark's photo_radius of its photo_subject.

enum Verdict { OK, TOO_FAR, NOTHING }

## A landmark farther than this many radii is not worth a "come closer" hint.
const HINT_RADII := 3.0


## The nearest photographable landmark to `player`, as {"index": int, "verdict": Verdict}. `subjects` are the
## landmarks' subject points in world space and `radii` their photo radii, index for index. With no landmark
## near enough the index is -1 and the verdict NOTHING.
static func evaluate(player: Vector2, subjects: PackedVector2Array, radii: PackedFloat32Array) -> Dictionary:
	var best := -1
	var best_distance := INF
	for i in subjects.size():
		if radii[i] <= 0.0:
			continue
		var distance := player.distance_to(subjects[i])
		if distance < best_distance:
			best = i
			best_distance = distance
	if best == -1 or best_distance > radii[best] * HINT_RADII:
		return {"index": -1, "verdict": Verdict.NOTHING}
	return {"index": best, "verdict": Verdict.OK if best_distance <= radii[best] else Verdict.TOO_FAR}
