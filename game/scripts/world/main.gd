extends Node2D
## Placeholder arena only. Replace with a verified UIT campus blockout on Day 3.

const WORLD_BOUNDS: Rect2 = Rect2(0.0, 0.0, 1200.0, 760.0)
const OBSTACLES: Array[Rect2] = [
    Rect2(280.0, 130.0, 170.0, 120.0),
    Rect2(550.0, 280.0, 220.0, 140.0),
    Rect2(150.0, 420.0, 170.0, 110.0),
    Rect2(850.0, 110.0, 150.0, 180.0)
]

func _ready() -> void:
    for obstacle in OBSTACLES:
        var wall := StaticBody2D.new()
        wall.collision_layer = 2
        wall.collision_mask = 0
        wall.position = obstacle.position + obstacle.size / 2.0
        var collision := CollisionShape2D.new()
        var shape := RectangleShape2D.new()
        shape.size = obstacle.size
        collision.shape = shape
        wall.add_child(collision)
        add_child(wall)

func _draw() -> void:
    draw_rect(WORLD_BOUNDS, Color("799f62"), true)
    # Roads and paths are reference-free and purely illustrative.
    draw_rect(Rect2(0.0, 330.0, 1200.0, 70.0), Color("c7b995"), true)
    draw_rect(Rect2(475.0, 0.0, 80.0, 760.0), Color("c7b995"), true)
    for obstacle in OBSTACLES:
        draw_rect(obstacle, Color("637c99"), true)
        draw_rect(obstacle, Color("34495e"), false, 3.0)
    draw_rect(WORLD_BOUNDS, Color("354a30"), false, 6.0)
