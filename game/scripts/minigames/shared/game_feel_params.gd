class_name GameFeelParams
extends Resource
## The numbers of the shared game feel (GameFeel): what each tier does, the shake, the pop-up and the sounds, at
## 60 fps on the 640 x 360 grid. Read-only at runtime; tune them in game/data/minigames/shared/game_feel.tres.
## Arrays are indexed by GameFeel.Tier (SMALL, MEDIUM, BIG, LOSS).

## Frames the minigame's visuals freeze for (GameFeel caps it at GameFeel.MAX_HIT_STOP_FRAMES whatever this says).
@export var hit_stop_frames := PackedInt32Array([0, 4, 6, 0])
## Trauma added (0…1). The shake peaks near max_offset * trauma²: MEDIUM about 2 px, BIG about 5 px.
@export var trauma := PackedFloat32Array([0.0, 0.6, 0.95, 0.0])
## Particles of the burst (BIG: the confetti).
@export var particles := PackedInt32Array([3, 10, 32, 0])

@export_group("Shake")
## Trauma lost per second.
@export var trauma_decay: float = 1.5
## Offset at full trauma, in pixels; the shake is max_offset * trauma² * noise.
@export var max_offset: float = 6.0
## Rotation at full trauma, in degrees (at most 1; 0 keeps the pixel grid upright).
@export_range(0.0, 1.0) var max_rotation_deg: float = 0.0
## How fast the noise moves (its units per second).
@export var noise_speed: float = 60.0
## Share of the offset that leans toward the hit's direction.
@export_range(0.0, 1.0) var direction_bias: float = 0.35

@export_group("Pop-up")
## Pixels a pop-up rises over its life, the life and the fade at its end, in seconds.
@export var popup_rise: float = 14.0
@export var popup_seconds: float = 0.6
@export var popup_fade: float = 0.2
## How long a loss's kind line stays.
@export var line_seconds: float = 1.4
## Pixels above the scoring point where pop-ups and particles start (they never cover a ball, paddle or button).
@export var spawn_lift: float = 12.0

@export_group("Sound")
## SMALL's random pitch: 1 ± this.
@export var pitch_jitter: float = 0.05
## MEDIUM in a row raise the pitch one semitone each, at most this many.
@export var streak_steps: int = 5
## Decibels the Music bus goes down while the win jingle plays.
@export var duck_db: float = 6.0
@export var tap: AudioStream
@export var chime: AudioStream
@export var jingle: AudioStream
@export var soft: AudioStream
## Playback gain in dB per tier, before the SFX slider.
@export var level_db := PackedFloat32Array([-8, -16, -16, -15])

@export_group("End of a match")
## How long the end's sequence holds the result back. With ResultSlide.SECONDS (0.3) it is at most 1.8 s.
@export var end_seconds: float = 1.4
## How long the word takes to land after the hit-stop.
@export var land_seconds: float = 0.12
## The vibration as it lands (phones), in milliseconds.
@export var vibration_ms: int = 30
## Kind words after a loss (Vietnamese, player-facing); one is picked at random.
@export var loss_lines := PackedStringArray(["Ván sau nhé", "Suýt nữa rồi", "Thử lại nhé"])

@export_group("Rally")
## Every this many strokes of a rally, the burst loses a quarter of its particles (at least a quarter stays).
@export var rally_step: int = 6
