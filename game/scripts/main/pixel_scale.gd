class_name PixelScale
extends RefCounted
## How the 640x360 game fills its window (audit Sprint 2; canvas_items stretch under PD-072). Whole-number scaling keeps
## every pixel-art texel the same size whenever 2x fits, and fractional scaling fills smaller windows (e.g. a 1366x650
## laptop browser) while dynamic UI fonts still rasterize sharply at native window resolution. Static, no autoload and
## no node of its own: the title screen and the shell call apply() every frame. web/shell.html uses the same rule to
## place Google's button.
##
## On a phone or tablet (audit RESP-01) the whole-number scale must also keep TOUCH_MIN_INTEGER_FILL of the fractional
## one: a DPR 3 phone with its address bar (2436x990 device pixels, fit 2.75) would otherwise drop to 2x and show the
## game, its 10 px text and its 44 px touch targets at 73 % of the size the screen allows.

const MIN_INTEGER_SCALE := 2
## On a touch device, the least share of the fractional scale (`fit`) that floor(fit) may keep and still be used.
const TOUCH_MIN_INTEGER_FILL := 0.85


## Integer scaling when `window_size` holds at least twice `base` and, on a touch device (`is_touch`), when the whole
## number keeps TOUCH_MIN_INTEGER_FILL of the fit; else fractional. Sizes are in device pixels.
static func stretch_for(window_size: Vector2i, base: Vector2i, is_touch: bool = false) -> Window.ContentScaleStretch:
	if window_size.x < base.x * MIN_INTEGER_SCALE or window_size.y < base.y * MIN_INTEGER_SCALE:
		return Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	if is_touch:
		var fit := minf(float(window_size.x) / base.x, float(window_size.y) / base.y)
		if floorf(fit) / fit < TOUCH_MIN_INTEGER_FILL:
			return Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	return Window.CONTENT_SCALE_STRETCH_INTEGER


## Sets the stretch `window` should have at its size now; does nothing when it already has it. A touch device is a
## phone or tablet as TouchSettings sees it (not any touch screen, so touch-screen laptops keep the desktop rule).
static func apply(window: Window) -> void:
	var stretch := stretch_for(window.size, window.content_scale_size, TouchSettings.is_mobile_platform())
	if window.content_scale_stretch != stretch:
		window.content_scale_stretch = stretch
