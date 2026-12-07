class_name Intent
extends RefCounted
## What one athlete wants this tick (G8, PD-045): a move direction and the buttons held. LocalInput, AIInput and
## (G9) NetInput all produce it, and MatchSim reads nothing else. Buttons are levels, not edges: the simulation finds
## presses and releases itself, so a lost Intent never loses a press. In the side view (G8R, PD-059) only move.x
## counts; JUMP took the bit of the old block and SUPER the bit of the old pass. G8T (PD-061): THROW is the action
## button (J: shoot, dunk in the air near the rim, steal without the ball), DOWN is S/↓ (pump fake with the ball,
## block stance without).

const THROW := 1
const STEAL := 2
const JUMP := 4
const DASH := 8
const SUPER := 16
const DOWN := 32
## The player cannot use the keys now (another window, a menu, the chat, a stalled connection): nothing was let go on
## purpose. A ball held for a shot comes down in the hands; the other bits are keys still down, which must be pressed
## again to count.
const CANCEL := 64

## Order of this Intent in its sender's stream (G9).
var seq: int = 0
## Length at most 1.
var move: Vector2 = Vector2.ZERO
var buttons: int = 0
## The simulation tick the sender was looking at (G9 lag compensation); -1 when it is the current tick.
var view_tick: int = -1


static func make(direction: Vector2, held: int = 0) -> Intent:
	var intent := Intent.new()
	intent.move = direction.limit_length(1.0)
	intent.buttons = held
	return intent


func has(button: int) -> bool:
	return buttons & button != 0


## The Intent in 24 bits: move x and y as signed bytes, then the buttons.
func encode() -> int:
	return (roundi(move.x * 127.0) & 0xFF) | ((roundi(move.y * 127.0) & 0xFF) << 8) | ((buttons & 0xFF) << 16)


static func decode(sequence: int, packed: int) -> Intent:
	var intent := Intent.new()
	intent.seq = sequence
	intent.move = Vector2(_signed(packed & 0xFF), _signed((packed >> 8) & 0xFF)) / 127.0
	intent.buttons = (packed >> 16) & 0xFF
	return intent


static func _signed(byte: int) -> float:
	return float(byte - 256 if byte > 127 else byte)
