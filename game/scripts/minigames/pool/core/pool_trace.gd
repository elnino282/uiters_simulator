class_name PoolTrace
extends RefCounted
## What happened in one shot, as far as the rules care (PD-102): the first ball the cue ball met, whether a ball
## reached a cushion after that, and the balls that dropped, in order. Built from PoolSim.hits tick by tick.

## The first ball the cue ball met; -1 while it has met none.
var first_hit: int = -1
## A ball touched a cushion after the cue ball met a ball.
var rail_after_hit: bool = false
## The balls that dropped, in order (the cue ball too), and the pocket of each.
var potted := PackedInt32Array()
var pockets := PackedInt32Array()


func clear() -> void:
	first_hit = -1
	rail_after_hit = false
	potted.clear()
	pockets.clear()


## Takes in the meetings of one PoolSim.step().
func absorb(hits: PackedInt32Array) -> void:
	for at in range(0, hits.size(), PoolSim.HIT_SIZE):
		match hits[at]:
			PoolSim.HIT_BALL:
				if first_hit == -1:
					if hits[at + 1] == PoolSim.CUE:
						first_hit = hits[at + 2]
					elif hits[at + 2] == PoolSim.CUE:
						first_hit = hits[at + 1]
			PoolSim.HIT_CUSHION:
				if first_hit != -1:
					rail_after_hit = true
			PoolSim.HIT_POCKET:
				potted.append(hits[at + 1])
				pockets.append(hits[at + 2])


func cue_potted() -> bool:
	return potted.has(PoolSim.CUE)


func eight_potted() -> bool:
	return potted.has(PoolSim.EIGHT)


func copy_from(source: PoolTrace) -> void:
	first_hit = source.first_hit
	rail_after_hit = source.rail_after_hit
	potted = source.potted.duplicate()
	pockets = source.pockets.duplicate()


func write(buffer: StreamPeerBuffer) -> void:
	buffer.put_8(first_hit)
	buffer.put_u8(int(rail_after_hit))
	buffer.put_u8(potted.size())
	for index in potted.size():
		buffer.put_u8(potted[index])
		buffer.put_u8(pockets[index])


func read(buffer: StreamPeerBuffer) -> void:
	clear()
	first_hit = buffer.get_8()
	rail_after_hit = buffer.get_u8() != 0
	for index in buffer.get_u8():
		potted.append(buffer.get_u8())
		pockets.append(buffer.get_u8())
