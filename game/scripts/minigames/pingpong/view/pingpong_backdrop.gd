class_name PingpongBackdrop
extends PingpongStage
## The table-tennis room with nothing playing, behind the menus and the result of the campus flow (PD-104): the 3D
## court of the match (PingpongStage) at rest, the ball over the player's end and both paddles at their ends.

const PARAMS: PingpongParams = preload("res://data/minigames/pingpong/match.tres")
const VIEW: PingpongViewParams = preload("res://data/minigames/pingpong/view.tres")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	build(PARAMS, VIEW)
	var game := PingpongMatch.new(PARAMS)
	court.set_camera(PingpongCamera.new(VIEW, Vector2(BASE)).transform())
	court.set_ball(game.sim.position)
	for seat in 2:
		court.set_paddle(seat, game.paddles[seat].position)
