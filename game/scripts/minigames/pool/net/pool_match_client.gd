class_name PoolMatchClient
extends RefCounted
## The pool match as one player's machine sees it (PD-103). Filled in with the online match.

var game: PoolMatch
var my_seat: int = 0


func advance() -> void:
	pass


func aim(_angle: int) -> void:
	pass


func place(_at: Vector2) -> void:
	pass


func shoot(_shot: PoolShot) -> void:
	pass


func is_stalled() -> bool:
	return false
