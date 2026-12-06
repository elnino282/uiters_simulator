shader_type canvas_item;

// A pixel window around the occluded player (PD-073; owner 2026-11-28: no soft, blurred hole).
// Preserves per-strip Y-sorting (PD-024..030): only strips whose ground pivot (MODEL_MATRIX[3].y)
// sits in front of the player's feet open, leaving walls behind the player 100% opaque.
// Everything is decided per world pixel and a pixel is either drawn or not: the window is clear
// inside, its rim is an ordered 4x4 dither, and it opens by growing (fade_strength scales its size).

uniform vec2 player_center_world = vec2(0.0, 0.0);
uniform float player_feet_y = 0.0;
// 0 = closed, 1 = fully open.
uniform float fade_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec2 outer_radii = vec2(30.0, 38.0);
// The clear part of the window, as a share of its radius; the rest is the dithered rim.
uniform float inner_ratio : hint_range(0.1, 0.9) = 0.6;

const float BAYER[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };
// The rim steps through this many dither densities.
const float RIM_STEPS = 3.0;

varying vec2 v_world_pos;
varying float v_pivot_y;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	v_pivot_y = MODEL_MATRIX[3].y;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	COLOR = tex;
	if (fade_strength > 0.001 && tex.a > 0.001 && v_pivot_y > player_feet_y) {
		vec2 pixel = floor(v_world_pos);
		vec2 radii = max(outer_radii * fade_strength, vec2(1.0));
		float dist = length((pixel + 0.5 - floor(player_center_world)) / radii);
		if (dist < 1.0) {
			// 0 in the clear part, rising in steps to 1 at the edge of the window.
			float rim = clamp((dist - inner_ratio) / (1.0 - inner_ratio), 0.0, 1.0);
			float density = floor(rim * RIM_STEPS) / RIM_STEPS;
			int cell = int(mod(pixel.x, 4.0)) + int(mod(pixel.y, 4.0)) * 4;
			if ((BAYER[cell] + 0.5) / 16.0 >= density) {
				COLOR.a = 0.0;
			}
		}
	}
}
