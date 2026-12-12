class_name CampusAudioZone
extends Resource
## One sound zone of the campus (data/audio/campus_audio.tres, read by CampusAudio): where it is and what plays there.
## A zone holds whole levels (`level_ids`, the interiors) and, on the campus, the ground within `radius` of its
## location anchors (`anchors`, the LocationTrigger IDs of data/locations). The radii are game data, not survey data.
## A stream left empty plays nothing: the owner adds the files (game/assets/audio/campus/README.md lists them).

## Stable ID, also the clip name in the music's AudioStreamInteractive.
@export var zone_id: StringName
@export var display_name: String = ""
## Levels that belong to the zone as a whole (an interior's every floor).
@export var level_ids: Array[StringName] = []
## Campus location IDs whose surroundings belong to the zone.
@export var anchors: Array[StringName] = []
## How far from an anchor the zone reaches (pixels of the campus).
@export var radius: float = 0.0
## The zone's music clip; empty: no music here (Nhà xe) or no file yet. Its tempo is the stream's own BPM and bar
## beats (set in the import dock): two clips with the same BPM change on the next bar, others at once.
@export var music: AudioStream
## The ambience loop under the music, and alone while the music rests.
@export var ambience: AudioStream
## An extra layer played in sync with `music` (AudioStreamSynchronized), heard only while a match runs: the drums of
## the basketball court.
@export var layer: AudioStream
## A short sound when the player walks into the zone (not at the first zone of a session).
@export var enter_sound: AudioStream
## The music fades out while someone plays the piano in this zone.
@export var quiet_for_piano: bool = false
## Levels of this zone's streams (decibels, before the Music bus).
@export var music_db: float = 0.0
@export var ambience_db: float = 0.0
