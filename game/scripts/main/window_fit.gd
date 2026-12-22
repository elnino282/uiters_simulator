class_name WindowFit
extends RefCounted
## How the 640x360 game fills a window that is not 16:9 (PD-069). A window within STRETCH_TOLERANCE of 16:9 (a browser
## window under its toolbars, most often) is covered edge to edge: the picture is stretched by that little, which the
## eye does not see. A window further off keeps the picture's proportions, with bars. Static, no autoload and no node
## of its own: the splash, the title screen and the shell call apply() every frame, since a window may be resized at
## any time. web/shell.html (window.uitersFit) uses the same rule for the loading screen and Google's button.
##
## The shell on a phone or a tablet asks for more (`expand`, owner 2026-12-22): a window between 4:3 and 22:9 gets a
## wider or taller view instead of bars (EXPAND: 360 px high and up to 880 wide, or 640 wide and up to 480 high). The
## walking HUD is anchored to the view's edges; minigames and the menu screens stay a 640x360 frame in its middle.

## The most a window's proportions may differ from the base's and still be covered by stretching.
const STRETCH_TOLERANCE := 0.05
## The window shapes (width / height) the shell's view grows to fill on a phone or a tablet.
const EXPAND_MIN_SHAPE := 4.0 / 3.0
const EXPAND_MAX_SHAPE := 22.0 / 9.0


## IGNORE (cover the window) when `window_size` is within STRETCH_TOLERANCE of `base`'s proportions; else EXPAND when
## `expand` is asked for and the window is between EXPAND_MIN_SHAPE and EXPAND_MAX_SHAPE; else KEEP.
static func aspect_for(window_size: Vector2i, base: Vector2i, expand: bool = false) -> Window.ContentScaleAspect:
	if window_size.x <= 0 or window_size.y <= 0 or base.x <= 0 or base.y <= 0:
		return Window.CONTENT_SCALE_ASPECT_KEEP
	var ratio := (float(window_size.x) / window_size.y) / (float(base.x) / base.y)
	if absf(ratio - 1.0) <= STRETCH_TOLERANCE:
		return Window.CONTENT_SCALE_ASPECT_IGNORE
	var shape := float(window_size.x) / window_size.y
	if expand and shape >= EXPAND_MIN_SHAPE - 0.001 and shape <= EXPAND_MAX_SHAPE + 0.001:
		return Window.CONTENT_SCALE_ASPECT_EXPAND
	return Window.CONTENT_SCALE_ASPECT_KEEP


## Sets the aspect `window` should have at its size now; does nothing when it already has it.
static func apply(window: Window, expand: bool = false) -> void:
	var aspect := aspect_for(window.size, window.content_scale_size, expand)
	if window.content_scale_aspect != aspect:
		window.content_scale_aspect = aspect
