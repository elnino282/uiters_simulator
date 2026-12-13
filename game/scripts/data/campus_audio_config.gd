class_name CampusAudioConfig
extends Resource
## The campus's music, ambience and footsteps (data/audio/campus_audio.tres): the zones and the mix rules CampusAudio
## follows. Levels are decibels relative to the stream's own level; the Music and SFX sliders act on the buses after.
## Read-only at runtime.

@export var zones: Array[CampusAudioZone] = []
## The level that is the open campus: there the zone comes from the player's position, elsewhere from the level.
@export var campus_level: StringName = &"level_campus"
## The campus zone where no anchor is near (Cổng A and the courtyard).
@export var default_zone: StringName = &"courtyard"
## The player keeps an anchored zone until this far past its radius, so walking along the edge does not flicker.
@export var edge_margin: float = 24.0

@export_group("Transitions")
@export var music_dwell_seconds: float = 1.25
## Zone to zone: the music and the ambience cross-fade over this (on the next bar when both clips share a tempo).
@export var crossfade_seconds: float = 2.5
## A minigame opens: the campus music drops this much, within minigame_fade_seconds, and comes back as fast.
@export var minigame_duck_db: float = -12.0
@export var minigame_fade_seconds: float = 0.75
## A jingle or a dialogue: the music drops this much, in duck_seconds, and comes back within restore_seconds.
@export var jingle_duck_db: float = -6.0
@export var duck_seconds: float = 0.2
@export var restore_seconds: float = 1.0
## UiAudio cues that duck the music while they sound.
@export var duck_cues: Array[StringName] = [&"item", &"quest_done"]
## Someone plays the piano in a quiet_for_piano zone: the music fades out over this.
@export var piano_fade_seconds: float = 1.5

@export_group("Ambience")
## The ambience sits this far below the music.
@export var ambience_offset_db: float = -10.0

@export_group("Rest")
## After this many loops of a clip (a whole number picked between the two), the music rests: ambience only.
@export var loops_before_rest_min: int = 1
@export var loops_before_rest_max: int = 1
@export var rest_seconds_min: float = 20.0
@export var rest_seconds_max: float = 40.0
@export var rest_fade_seconds: float = 3.0

@export_group("Footsteps")
## Variants picked at random, each at a random pitch within ±footstep_pitch_jitter; empty: no footsteps.
@export var footsteps: Array[AudioStream] = []
## One step every this many pixels walked.
@export var footstep_stride: float = 40.0
@export var footstep_pitch_jitter: float = 0.04
@export var footstep_db: float = -15.0


func zone(zone_id: StringName) -> CampusAudioZone:
	for entry in zones:
		if entry.zone_id == zone_id:
			return entry
	return null


## The zone of a player in level `level_id` at `position`. On the campus: the zone of the nearest anchor within its
## radius, else the default zone; `anchor_positions` maps location IDs to where they are. The `current` zone stays
## while the player is within edge_margin past its radius. Elsewhere: the zone that holds the level, or null (silence)
## for a level no zone holds.
func zone_for(level_id: StringName, position: Vector2, anchor_positions: Dictionary,
		current: CampusAudioZone = null) -> CampusAudioZone:
	if level_id != campus_level:
		for entry in zones:
			if entry.level_ids.has(level_id):
				return entry
		return null
	if current != null and _distance(current, position, anchor_positions) <= current.radius + edge_margin:
		return current
	var best: CampusAudioZone = null
	var best_distance := INF
	for entry in zones:
		var distance := _distance(entry, position, anchor_positions)
		if distance <= entry.radius and distance < best_distance:
			best = entry
			best_distance = distance
	return best if best != null else zone(default_zone)


## How far `position` is from the nearest anchor of `entry` (INF without one).
static func _distance(entry: CampusAudioZone, position: Vector2, anchor_positions: Dictionary) -> float:
	var nearest := INF
	for anchor: StringName in entry.anchors:
		if anchor_positions.has(anchor):
			nearest = minf(nearest, position.distance_to(anchor_positions[anchor]))
	return nearest


## Every stream the config names, once each (the clips, ambiences, layers and enter sounds, then the footsteps).
func streams() -> Array[AudioStream]:
	var found: Array[AudioStream] = []
	for entry in zones:
		for stream: AudioStream in [entry.music, entry.ambience, entry.layer, entry.enter_sound]:
			if stream != null and not found.has(stream):
				found.append(stream)
	for stream in footsteps:
		if stream != null and not found.has(stream):
			found.append(stream)
	return found
