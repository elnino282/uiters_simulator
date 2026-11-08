extends SceneTreeTest
## godot --headless --path game --fixed-fps 60 --script res://tests/canopy_fade_test.gd
## CanopyFade (PD-027) on its own: a body on the player layer entering the area fades the roof to faded_alpha, leaving
## brings it back to 1; with two bodies the roof comes back only when both have left; bodies on other layers are ignored.

const FADE_TICKS := 30          # 0.5 s at 60 fps, well past the 0.2 s tween

var fade: CanopyFade
var roof: Sprite2D


func run_tests() -> void:
	var world := Node2D.new()
	root.add_child(world)
	fade = CanopyFade.new()
	roof = Sprite2D.new()
	fade.add_child(roof)
	fade.roof = roof
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(100, 100)
	shape.shape = rect
	fade.add_child(shape)
	world.add_child(fade)
	var events := record(fade.faded_changed)
	var a := _body(world, Vector2(500, 0), 1)
	var b := _body(world, Vector2(500, 0), 1)
	var other := _body(world, Vector2(500, 0), 2)
	await ticks(3)
	check_eq(fade.collision_layer, 0, "The fade area is not itself on a physics layer")
	check_eq(fade.collision_mask, CanopyFade.PLAYER_LAYER, "The fade area watches the player layer only")
	check(is_equal_approx(roof.modulate.a, 1.0), "The roof starts opaque")

	other.position = Vector2.ZERO
	await ticks(FADE_TICKS)
	check(is_equal_approx(roof.modulate.a, 1.0), "A body on another layer does not fade the roof")

	a.position = Vector2.ZERO
	await ticks(FADE_TICKS)
	check(fade.is_faded(), "The player under the roof fades it")
	check(is_equal_approx(roof.modulate.a, fade.faded_alpha), "The roof alpha reaches faded_alpha (%s)" % roof.modulate.a)

	b.position = Vector2.ZERO
	await ticks(3)
	a.position = Vector2(500, 0)
	await ticks(FADE_TICKS)
	check(is_equal_approx(roof.modulate.a, fade.faded_alpha), "The roof stays faded while one body is still under it")

	b.position = Vector2(500, 0)
	await ticks(FADE_TICKS)
	check(not fade.is_faded(), "Leaving the area clears the fade")
	check(is_equal_approx(roof.modulate.a, 1.0), "The roof is opaque again (%s)" % roof.modulate.a)
	check_eq(events, [[true], [false]], "faded_changed fires once on entering and once on leaving")
	world.queue_free()
	await ticks(1)


func _body(parent: Node, at: Vector2, layer: int) -> CharacterBody2D:
	var body := CharacterBody2D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(8, 8)
	shape.shape = rect
	body.add_child(shape)
	body.position = at
	parent.add_child(body)
	return body
