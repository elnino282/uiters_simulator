class_name PoolShot
extends RefCounted
## One stroke of the cue as whole numbers (PD-102), so that the player's machine, the computer player and the
## server (PD-103) mean exactly the same shot: the direction, the power and where the tip meets the cue ball.

## Steps of a full turn: 1/10000 of a degree.
const TURN := 3600000
const POWER_MAX := 1000
## The tip's offset from the centre is spin_x, spin_y out of this, inside a circle.
const SPIN_MAX := 100

## Direction of travel, in 1/TURN of a turn from +x towards +y (down the screen).
var angle: int = 0
## 0…POWER_MAX.
var power: int = 500
## Tip to the shooter's right (+) or left (−) of centre: side spin.
var spin_x: int = 0
## Tip above (+, follow) or below (−, draw) centre.
var spin_y: int = 0


static func make(direction: Vector2, strength: float, spin: Vector2 = Vector2.ZERO) -> PoolShot:
	var shot := PoolShot.new()
	shot.angle = posmod(roundi(direction.angle() / TAU * TURN), TURN)
	shot.power = clampi(roundi(strength * POWER_MAX), 0, POWER_MAX)
	shot.set_spin(spin)
	return shot


static func from_numbers(angle_steps: int, strength: int, side: int, top: int) -> PoolShot:
	var shot := PoolShot.new()
	shot.angle = posmod(angle_steps, TURN)
	shot.power = clampi(strength, 0, POWER_MAX)
	shot.set_spin(Vector2(side, top) / float(SPIN_MAX))
	return shot


## `spin` is the tip's offset in a unit circle (x to the right, y up); kept inside it.
func set_spin(spin: Vector2) -> void:
	spin = spin.limit_length(1.0)
	spin_x = clampi(roundi(spin.x * SPIN_MAX), -SPIN_MAX, SPIN_MAX)
	spin_y = clampi(roundi(spin.y * SPIN_MAX), -SPIN_MAX, SPIN_MAX)
	# Rounding can leave the corner of the square just outside the circle.
	while spin_x * spin_x + spin_y * spin_y > SPIN_MAX * SPIN_MAX:
		spin_x -= signi(spin_x)
		spin_y -= signi(spin_y)


func direction() -> Vector2:
	return Vector2.from_angle(angle * TAU / TURN)


func strength() -> float:
	return power / float(POWER_MAX)


func spin() -> Vector2:
	return Vector2(spin_x, spin_y) / float(SPIN_MAX)


func copy() -> PoolShot:
	return PoolShot.from_numbers(angle, power, spin_x, spin_y)
