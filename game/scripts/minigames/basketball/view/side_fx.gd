class_name SideFx
extends Node2D
## One-shot effects of the side-view versus match (G8R, art v02), drawn over the court and the hoops: the score burst
## under the rim after a basket and the dust at the feet when an athlete lands or dashes. Each plays its frames once
## (VersusFeel sets how long a frame stays) and is gone. The screen advances them once per view tick, so a hitstop
## freezes them too.

## Effect id → [the court set's entry, the VersusFeel property with its ticks per frame, the anchor key].
const KINDS := {
	&"burst": ["fx_score_burst", &"burst_frame_ticks", "centre"],
	&"dust": ["fx_dust", &"dust_frame_ticks", "anchor"],
}

var art: VersusArt
var feel: VersusFeel
## Live effects: [kind, screen point, age in view ticks, mirrored].
var _live: Array[Array] = []


func setup(versus_art: VersusArt, versus_feel: VersusFeel) -> void:
	art = versus_art
	feel = versus_feel


## Starts effect `kind` (&"burst", &"dust") with its anchor at screen point `at`.
func spawn(kind: StringName, at: Vector2, mirrored: bool = false) -> void:
	_live.append([kind, at.round(), 0, mirrored])
	queue_redraw()


func live_count(kind: StringName = &"") -> int:
	return _live.filter(func(effect: Array) -> bool: return kind.is_empty() or effect[0] == kind).size()


## One view tick: every effect ages and the finished ones go.
func advance() -> void:
	for effect in _live:
		effect[2] += 1
	_live = _live.filter(func(effect: Array) -> bool: return _frame_of(effect) < _frames(effect[0]))
	queue_redraw()


func _frames(kind: StringName) -> int:
	return int(art.part(KINDS[kind][0]).get("frames", 1))


func _frame_of(effect: Array) -> int:
	return int(effect[2]) / maxi(int(feel.get(KINDS[effect[0]][1])), 1)


func _draw() -> void:
	if art == null:
		return
	for effect in _live:
		var id: String = KINDS[effect[0]][0]
		var sheet := art.part_texture(id)
		if sheet == null:
			continue
		var region := art.part_region(id, _frame_of(effect))
		var anchor := VersusArt.vector(art.part(id).get(KINDS[effect[0]][2], [0, 0]))
		draw_set_transform(effect[1], 0.0, Vector2(-1.0 if effect[3] else 1.0, 1.0))
		draw_texture_rect_region(sheet, Rect2(-anchor.floor(), region.size), region)
	draw_set_transform(Vector2.ZERO)
