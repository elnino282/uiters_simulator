class_name PoolWire
extends RefCounted
## What a pool client sends the server (PD-103), over NetMatch.send_input: whole numbers, SIZE to a record, at most
## MAX_RECORDS records a message. An AIM record only says where the cue points and is not numbered (a newer one
## follows). PLACE and SHOOT are commands: each has its own number, rising, and is sent again until a snapshot's
## `ack_seq` reaches it, so a lost message loses nothing and the server takes none twice. Every record names the shot
## it is for; one for another shot is stale.
##   [kind, seq, shot_no, a, b, c, d]: AIM a = angle · PLACE a, b = the cue ball's place in 1/GRID px
##   SHOOT a = angle, b = power, c = spin_x, d = spin_y (PoolShot's numbers)

enum Kind { AIM = 1, PLACE = 2, SHOOT = 3 }

const SIZE := 7
const MAX_RECORDS := 6
## The table's grid (PoolSim keeps positions on 1/256 px).
const GRID := 256


static func aim(shot_no: int, angle: int) -> PackedInt32Array:
	return PackedInt32Array([Kind.AIM, 0, shot_no, angle, 0, 0, 0])


static func place(seq: int, shot_no: int, cell: Vector2i) -> PackedInt32Array:
	return PackedInt32Array([Kind.PLACE, seq, shot_no, cell.x, cell.y, 0, 0])


static func shoot(seq: int, shot_no: int, shot: PoolShot) -> PackedInt32Array:
	return PackedInt32Array([Kind.SHOOT, seq, shot_no, shot.angle, shot.power, shot.spin_x, shot.spin_y])


## The grid cell of a point of the table, and the point of a cell.
static func cell_of(at: Vector2) -> Vector2i:
	return Vector2i(int(at.x * GRID), int(at.y * GRID))


static func point_of(cell: Vector2i) -> Vector2:
	return Vector2(cell) / float(GRID)
