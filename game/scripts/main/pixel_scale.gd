class_name PixelScale
extends RefCounted
## How the 640x360 game fills its window (audit Sprint 2). Whole-number scaling keeps every pixel the same size, but a
## window that does not fit twice the base (a browser on a 1366x768 laptop is about 1366x650) would show the game at
## 1x in a quarter of the page. So the game scales by whole numbers whenever 2x fits, and by a fraction below that: it
## fills the window's height with slightly uneven pixels instead of sitting small in the middle. Fullscreen on such a
## laptop reaches 2x again. Static, no autoload and no node of its own: the title screen and the shell call apply()
## every frame, because in `viewport` stretch mode Godot 4.7.2 sends no signal or notification when the window is
## resized (the viewport keeps its size). web/shell.html uses the same rule to place Google's button.

const MIN_INTEGER_SCALE := 2


## Integer scaling when `window_size` holds at least twice `base`, else fractional.
static func stretch_for(window_size: Vector2i, base: Vector2i) -> Window.ContentScaleStretch:
	if window_size.x >= base.x * MIN_INTEGER_SCALE and window_size.y >= base.y * MIN_INTEGER_SCALE:
		return Window.CONTENT_SCALE_STRETCH_INTEGER
	return Window.CONTENT_SCALE_STRETCH_FRACTIONAL


## Sets the stretch `window` should have at its size now; does nothing when it already has it.
static func apply(window: Window) -> void:
	var stretch := stretch_for(window.size, window.content_scale_size)
	if window.content_scale_stretch != stretch:
		window.content_scale_stretch = stretch
