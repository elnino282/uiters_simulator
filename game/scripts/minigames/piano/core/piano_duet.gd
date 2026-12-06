class_name PianoDuet
extends RefCounted
## Song tấu (PD-095): two people take the phrases of one song in turn, the one who opened it (part 0) the odd phrases
## and the one who joined (part 1) the even ones. The messages between NetRoom's two ends, and whose phrase is whose.
## No state, no nodes.

## What a client asks: open a duet of a song and wait, join the one waiting in the room, leave it (waiting or
## playing), or say its play ended.
enum Ask { OPEN, JOIN, LEAVE, DONE }
## What the server tells: someone in the level waits for a partner (OFFER) or no longer does (CLOSED); this client
## waits (WAITING); the duet starts with this client playing part 0 (FIRST) or part 1 (SECOND); the partner left
## (LEFT); the ask was not possible (REFUSED).
enum Tell { OFFER, CLOSED, WAITING, FIRST, SECOND, LEFT, REFUSED }

## Beats before the song starts: both see who begins, and the last COUNT_BEATS are counted.
const LEAD_BEATS := 8
const COUNT_BEATS := 4
## How far behind the song the partner's phrases sound (milliseconds): their notes come over the network in batches.
const PARTNER_DELAY_MS := 250


## The part (0 or 1) that plays phrase `index`.
static func part_of(index: int) -> int:
	return index % 2


## A song two people can share: it has phrases for both.
static func can_share(chart: PianoChart) -> bool:
	return chart != null and chart.phrases.size() >= 2


## The song and difficulty of a board key, if two people can share it; null otherwise.
static func chart_of(song_key: String) -> PianoChart:
	var parts := song_key.split(":")
	if parts.size() != 2 or not StringName(parts[0]) in PianoChart.SONG_IDS:
		return null
	var chart := PianoChart.load_song(StringName(parts[0]))
	return chart if can_share(chart) and chart.has_difficulty(StringName(parts[1])) else null
