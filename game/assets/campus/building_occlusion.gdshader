shader_type canvas_item;

// Localized smooth radial cutout around the occluded player (PD-072).
// Preserves per-strip Y-sorting (PD-024..030): only strips whose ground pivot (MODEL_MATRIX[3].y)
// sits in front of the player's feet fade, leaving walls behind the player 100% opaque.

uniform vec2 player_center_world = vec2(0.0, 0.0);
uniform float player_feet_y = 0.0;
uniform float fade_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec2 outer_radii = vec2(56.0, 68.0);
uniform float inner_ratio : hint_range(0.1, 0.9) = 0.46;
uniform float core_alpha : hint_range(0.0, 1.0) = 0.08;
uniform float y_feather : hint_range(1.0, 32.0) = 10.0;

varying vec2 v_world_pos;
varying float v_pivot_y;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	v_pivot_y = MODEL_MATRIX[3].y;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	if (fade_strength <= 0.001 || tex.a <= 0.001) {
		COLOR = tex;
	} else {
		float behind_mask = smoothstep(player_feet_y - 2.0, player_feet_y + y_feather, v_pivot_y);
		vec2 norm_delta = (v_world_pos - player_center_world) / max(outer_radii, vec2(1.0));
		float dist = length(norm_delta);
		float window = smoothstep(inner_ratio, 1.0, dist);
		float veil = (1.0 - window) * fade_strength * behind_mask;
		float target_a = mix(core_alpha, 1.0, window);
		float final_a = mix(1.0, target_a, fade_strength * behind_mask);
		vec3 tinted_rgb = mix(tex.rgb, tex.rgb * vec3(0.92, 0.94, 1.0), veil * 0.25);
		COLOR = vec4(tinted_rgb, tex.a * final_a);
	}
}
