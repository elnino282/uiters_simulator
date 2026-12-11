class_name PingpongViewParams
extends Resource
## How the table-tennis court is shown (PD-104): the camera behind seat 0, its sway with the ball, the pixel grid
## the court is drawn on, the paddle's lean and the colours. Metres, in the table's frame (the top is y = 0, seat 0
## plays from +z). The view only: nothing here changes a match.

@export_group("Camera")
## Where the camera stands and the point of the table it looks at.
@export var eye := Vector3(0.0, 1.05, 3.22)
@export var look_at := Vector3(0.0, 0.0, 0.86)
## Vertical field of view, degrees.
@export var fov: float = 42.0
## The camera moves sideways by this share of the ball's x, the point it looks at by `sway_look`; it follows by
## `sway_follow` of the way each frame at 60 frames a second.
@export var sway: float = 0.1
@export var sway_look: float = 0.05
@export_range(0.0, 1.0) var sway_follow: float = 0.08

@export_group("Pixels")
## The court is drawn unsmoothed on the game's 640 x 360 grid times a whole number: the scale the window shows
## the game at, at most `pixel_scale_max` (on a touch screen `pixel_scale_touch`). At 1 a 3D pixel is a pixel of
## the game and things move a game pixel at a time; above it the textures keep their big pixels and things move
## by screen pixels.
@export_range(1, 4) var pixel_scale_max: int = 3
@export_range(1, 4) var pixel_scale_touch: int = 2
## Rows of the game's grid, and the width of a prop's ink outline in pixels of it (whatever the scale).
@export var pixel_rows: float = 360.0
@export var outline_pixels: float = 1.0

@export_group("Paddle")
## Radius of the blade as drawn, and how far it leans outward at the edge of its reach (degrees).
@export var blade_radius: float = 0.085
@export var lean_degrees: float = 40.0
## A swing at `swing_full` m/s leans the paddle this far into a sideways stroke and tips it this far forward into
## a forward one (degrees).
@export var swing_lean: float = 30.0
@export var swing_tip: float = 35.0
@export var swing_full: float = 6.0
## On a touch screen the paddle is drawn this many canvas pixels above the finger.
@export var touch_lift: float = 28.0

@export_group("Ball")
## The ball is drawn this many times its size, to be seen at the far end.
@export var ball_scale: float = 1.5
## A ball faster than this (m/s) draws its last places behind it.
@export var trail_speed: float = 4.5
## Size of a spark's pixel in metres, for a soft and for a hard meeting.
@export var spark_small: float = 0.008
@export var spark_big: float = 0.02

@export_group("Sound")
## A meeting softer than `sound_silent` (m/s) makes no sound; one at `sound_full` is as loud as it gets. The
## table's counts `sound_bounce` times its strength (a bounce is slower than a stroke).
@export var sound_silent: float = 0.3
@export var sound_full: float = 8.0
@export var sound_bounce: float = 2.0

@export_group("Colours")
## Colours of upl_core_v1 (STYLE_GUIDE): the room's are those of the Tòa A floor 2 art.
@export var ink := Color("222034")
@export var wall := Color("eee5cf")
@export var column_lit := Color("eee5cf")
@export var column_shade := Color("9b9c91")
@export var skirting := Color("c49a6c")
@export var skirting_shade := Color("987051")
@export var chair := Color("0954d3")
@export var chair_lit := Color("7fa0e6")
@export var chair_shade := Color("0f2c96")
@export var table_edge := Color("3f3f55")
@export var table_leg := Color("696a6a")
@export var table_leg_lit := Color("9b9c91")
@export var net_tape := Color("eee5cf")
@export var ball_trail := Color("eee5cf")
@export var shadow := Color("222034")
@export var shadow_floor := Color("c7c7b3")
@export var paddle_mine := Color("c46c56")
@export var paddle_mine_rim := Color("914b4b")
@export var paddle_theirs := Color("0954d3")
@export var paddle_theirs_rim := Color("0f2c96")
@export var paddle_handle := Color("c49a6c")
