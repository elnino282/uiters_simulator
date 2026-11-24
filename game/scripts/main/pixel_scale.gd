class_name PixelScale
extends RefCounted
## How the 640x360 game fills its window (audit Sprint 2; canvas_items stretch under PD-071). Whole-number scaling keeps
## every pixel-art texel the same size whenever 2x fits, and fractional scaling fills smaller windows (e.g. a 1366x650
## laptop browser) while dynamic UI fonts still rasterize sharply at native window resolution. Static, no autoload and
## no node of its own: the title screen and the shell call apply() every frame. web/shell.html uses the same rule to
## place Google's button.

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
