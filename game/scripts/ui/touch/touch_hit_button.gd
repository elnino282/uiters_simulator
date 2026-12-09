class_name TouchHitButton
extends Button
## Compact-visual button whose real touch hit-test expands to >= 44x44 UI units when `touch_hit_enabled` is true
## (matching InteractionPrompt's _has_point pattern) while preserving compact desktop/pixel sizing cleanly.

@export var touch_min_hit: Vector2 = Vector2(44.0, 44.0)
var touch_hit_enabled: bool = false


func _has_point(point: Vector2) -> bool:
	return touch_hit_rect().has_point(point)


## Local hit-test rect relative to this control's origin.
func touch_hit_rect() -> Rect2:
	if not touch_hit_enabled:
		return Rect2(Vector2.ZERO, size)
	var expanded := Vector2(maxf(size.x, touch_min_hit.x), maxf(size.y, touch_min_hit.y))
	return Rect2((size - expanded) * 0.5, expanded)


## Global hit-test rect in canvas coordinates for input tests and layout checks.
func global_touch_hit_rect() -> Rect2:
	var local := touch_hit_rect()
	return Rect2(global_position + local.position, local.size)
