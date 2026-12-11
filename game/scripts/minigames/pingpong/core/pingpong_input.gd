class_name PingpongInput
extends RefCounted
## What a seat sends each tick (PD-104): where its paddle is, in its own frame, on a 1 mm grid, as one whole number.
## Bits 0-11: x + 2048 mm (to the seat's right); bits 12-23: depth from the net in mm; bit 24: FRESH, the pointer
## came down or came back this tick, so the jump from where the paddle was is not a swing. A player and the computer
## send the same numbers, and so would a seat across the network.

const X_OFFSET := 2048
const MASK := 0xFFF
const FRESH := 1 << 24
const MM := 0.001


static func pack(x: float, depth: float, fresh: bool = false) -> int:
	var xi := clampi(roundi(x / MM) + X_OFFSET, 0, MASK)
	var zi := clampi(roundi(depth / MM), 0, MASK)
	return xi | (zi << 12) | (FRESH if fresh else 0)


static func x_of(input: int) -> float:
	return ((input & MASK) - X_OFFSET) * MM


static func depth_of(input: int) -> float:
	return ((input >> 12) & MASK) * MM


static func is_fresh(input: int) -> bool:
	return input & FRESH != 0
