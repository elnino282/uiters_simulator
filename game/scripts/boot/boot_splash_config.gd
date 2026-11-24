class_name BootSplashConfig
extends Resource
## What the boot splash plays and when (PD-071): read-only at runtime, edited in data/boot/boot_splash.tres.
## Times are seconds. The slogan appears in parts, each at its cue after the voice starts.

@export_group("Texts")
@export var press_text: String = "Nhấn để bắt đầu"
## The slogan cut where the voice pauses; joined, they are the line on screen.
@export var slogan_parts: PackedStringArray = PackedStringArray()
## Seconds after the voice starts at which each part appears; as many as slogan_parts.
@export var slogan_cues: PackedFloat32Array = PackedFloat32Array()

@export_group("Audio")
@export var voice: AudioStream
@export var music: AudioStream
@export var voice_seconds: float = 2.9
## The music starts this long before the voice ends, and rises to music_db in music_fade_seconds.
@export var music_lead_seconds: float = 0.45
@export var music_fade_seconds: float = 1.2
@export var music_db: float = -6.0
## Where the music starts from, and where Bắt đầu takes it back to in music_out_seconds.
@export var music_silent_db: float = -40.0
@export var music_out_seconds: float = 0.3

@export_group("Full intro")
## The light screen closes over the picture, and opens on the title at the end, in this time.
@export var shutter_seconds: float = 0.3
## The logo's block sizes, largest first; the last is 1.
@export var logo_blocks: PackedInt32Array = PackedInt32Array([16, 12, 8, 6, 4, 3, 2, 1])
@export var logo_step_seconds: float = 0.15
## Between the finished logo and the voice.
@export var logo_hold_seconds: float = 0.4
## Between the music reaching its level and the title.
@export var end_hold_seconds: float = 0.4

@export_group("Short intro")
@export var short_logo_blocks: PackedInt32Array = PackedInt32Array([8, 4, 2, 1])
@export var short_logo_step_seconds: float = 0.12
@export var short_hold_seconds: float = 0.4

@export_group("Background work")
## How long the server probe may take before it is dropped.
@export var probe_timeout_seconds: float = 3.0


func slogan() -> String:
	return "".join(slogan_parts)


## What is wrong with the values, one line each; empty when the splash can play them.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if voice == null:
		found.append("no voice stream")
	if music == null:
		found.append("no music stream")
	if slogan_parts.is_empty() or slogan_parts.size() != slogan_cues.size():
		found.append("slogan_parts and slogan_cues must have the same, non-zero, size")
	for index in slogan_cues.size():
		if slogan_cues[index] < 0.0 or slogan_cues[index] > voice_seconds or (index > 0 and slogan_cues[index] <= slogan_cues[index - 1]):
			found.append("slogan_cues must rise and stay inside the voice")
			break
	for blocks: PackedInt32Array in [logo_blocks, short_logo_blocks]:
		if blocks.is_empty() or blocks[blocks.size() - 1] != 1:
			found.append("a logo block list must end on 1")
	for seconds: float in [voice_seconds, music_fade_seconds, music_out_seconds, shutter_seconds, logo_step_seconds, short_logo_step_seconds]:
		if seconds <= 0.0:
			found.append("durations must be positive")
			break
	return found
