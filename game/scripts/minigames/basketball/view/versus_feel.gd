class_name VersusFeel
extends Resource
## How the side-view versus match looks and feels on screen (G8R, PD-059), read-only at runtime:
## data/minigames/basketball/versus_feel.tres. View only: nothing here reaches MatchSim, so the match is the same with
## any of these numbers (a hitstop freezes the drawing, never the simulation or the netcode). Times are view ticks
## (60 per second) unless a name says otherwise; distances are screen pixels.

@export_group("Animation")
## The sim's pose (MatchSim.pose_of) → what the athlete sheet plays: {pose: {"anim": the sheet's animation
## (athlete_v02_frames.json), "frames": the frame indices to show, "clock": how they advance}}. Clocks:
## &"loop" cycles the frames at the sheet's fps; &"ticks" shows frames[i] from the action's tick ticks[i] on, so
## anticipation and release line up with the simulation; &"air" picks [take-off, rising, falling, landing] from the
## jump (take-off below `takeoff_ticks`, landing while falling lower than `landing_height`).
@export var pose_anims: Dictionary = {}
@export var takeoff_ticks: int = 4
@export var landing_height: float = 14.0
## A held ball bounces from the hand to the floor and back this many times per dribble cycle.
@export var dribble_bounces: int = 2
## The ball turns one frame per this many pixels it travels.
@export var ball_px_per_frame: float = 6.0
## The ball's sprite is drawn this many times its size (G8T-2: 1.5, to match its physics radius 9 in versus_ball.tres;
## not a whole number, so its pixels are a little uneven until a 24 px sprite is drawn).
@export var ball_scale: float = 1.5
## The athlete's shadow shrinks to this share of its width at this height, and fades to this alpha.
@export var shadow_min_scale: float = 0.5
@export var shadow_fade_height: float = 120.0
@export var shadow_min_alpha: float = 0.35

@export_group("Shake")
## Screen shake (the court and the players, never the HUD): amplitude in pixels and duration.
@export var dunk_shake: float = 3.0
@export var dunk_shake_ticks: int = 12
@export var block_shake: float = 2.0
@export var block_shake_ticks: int = 8

@export_group("Hitstop")
## The drawing of the court stands still this long (60 to 80 ms) on a block and on a super shot's release.
@export var block_hitstop_ticks: int = 5
@export var super_hitstop_ticks: int = 4

@export_group("FX")
## Ticks per frame of the one-shot effects and the net's swish (about 70 and 80 ms).
@export var burst_frame_ticks: int = 4
@export var swish_frame_ticks: int = 5
@export var dust_frame_ticks: int = 4
@export var flame_fps: float = 12.0
@export var stars_fps: float = 8.0
## Arc dots behind a flying shot: one every this many pixels, this faint.
@export var arc_dot_spacing: float = 12.0
@export var arc_dot_alpha: float = 0.45
## The tree crowns sway between their two frames this often.
@export var tree_sway_seconds: float = 1.0

@export_group("Callouts")
## A word over the court (CHẶN!, +3 …) pops up `pop_rise` px over `pop_ticks`, holds, then falls and fades.
@export var pop_ticks: int = 6
@export var pop_rise: float = 10.0
@export var hold_ticks: int = 26
@export var fall_ticks: int = 18
@export var fall_distance: float = 14.0
## Words are lifted this far above the athlete's head (or the rim) they belong to.
@export var callout_lift: float = 26.0

@export_group("Countdown")
## "Bắt đầu!", "Hết giờ!" and "Hiệp phụ!" stay this long.
@export var banner_ticks: int = 60

@export_group("Big moments")
## G8S S1 (PD-060). Offline only: while a shot that would tie or win flies with at most `slowmo_clock_ticks` left
## on the clock, the screen steps the match once every `slowmo_every` frames (1: never slower). The match is the
## same, only shown slower; online the server sets the pace, so never there.
@export var slowmo_every: int = 3
@export var slowmo_clock_ticks: int = 90
## A dunk that goes down: the drawing holds this long (with the dunk's shake).
@export var slam_hitstop_ticks: int = 6
## A release in the green: the meter keeps glowing this long after the ball leaves.
@export var meter_flash_ticks: int = 20
## A basket: the scorer's number on the scoreboard flashes this long.
@export var score_flash_ticks: int = 30
## G8T-4: a counter (a dunk blocked, a ball stolen in the air, a charge) holds the drawing and shakes the court.
@export var counter_hitstop_ticks: int = 6
@export var counter_shake: float = 2.5
@export var counter_shake_ticks: int = 10
