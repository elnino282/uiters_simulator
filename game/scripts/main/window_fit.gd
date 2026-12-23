class_name WindowFit
extends RefCounted
## PD-069. Only free exploration on the outdoor campus may reveal extra world pixels.
## The Web opening and sign-in button use the fixed stage (uitersFit in web/shell.html).

const BASE := Vector2i(640, 360)


static func stage_size(window_size: Vector2i, campus: bool) -> Vector2i:
	if not campus or window_size.x < BASE.x or window_size.y < BASE.y:
		return BASE
	# Round down to even dimensions so the camera centre stays on the world pixel grid.
	@warning_ignore("integer_division")
	var scale := mini(window_size.x / BASE.x, window_size.y / BASE.y)
	@warning_ignore("integer_division")
	return (window_size / (2 * scale)) * 2


static func apply(window: Window, campus: bool = false) -> void:
	if DisplayServer.get_name() in ["Windows", "macOS", "X11", "Wayland"] and window.min_size != BASE:
		window.min_size = BASE
	var stage := stage_size(window.size, campus)
	# KEEP rounds the fitted rectangle down before integer scaling (1218x494 at
	# 2436x990 can drop to 1x). The expanded dimensions already fit at the same
	# whole scale on both axes, so skip that extra aspect calculation on campus.
	var aspect := Window.CONTENT_SCALE_ASPECT_KEEP if stage == BASE else Window.CONTENT_SCALE_ASPECT_IGNORE
	if window.content_scale_aspect != aspect:
		window.content_scale_aspect = aspect
	if window.content_scale_size != stage:
		window.content_scale_size = stage
