shader_type canvas_item;

// Subtle rimmed silhouette drawn above occluding buildings/canopies while the player is behind them (PD-073).
// Clamps neighbor sampling inside the current paperdoll frame (7x4 grid) so adjacent frames never bleed.

uniform vec2 sheet_grid = vec2(7.0, 4.0);
uniform vec4 fill_color : source_color = vec4(0.133333, 0.12549, 0.203922, 0.18);
uniform vec4 rim_color : source_color = vec4(0.933333, 0.898039, 0.811765, 0.82);
uniform float strength : hint_range(0.0, 1.0) = 0.0;

bool inside_cell(vec2 uv, vec2 cell_min, vec2 cell_max) {
	return uv.x >= cell_min.x && uv.x <= cell_max.x && uv.y >= cell_min.y && uv.y <= cell_max.y;
}

void fragment() {
	if (strength <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec2 cell_size = vec2(1.0) / max(sheet_grid, vec2(1.0));
		vec2 cell_index = floor(UV * sheet_grid);
		vec2 cell_min = cell_index * cell_size;
		vec2 cell_max = cell_min + cell_size - TEXTURE_PIXEL_SIZE * 0.5;
		float center = texture(TEXTURE, UV).a;
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec2 uv_up = UV + vec2(0.0, -px.y);
		vec2 uv_down = UV + vec2(0.0, px.y);
		vec2 uv_left = UV + vec2(-px.x, 0.0);
		vec2 uv_right = UV + vec2(px.x, 0.0);
		float up = inside_cell(uv_up, cell_min, cell_max) ? texture(TEXTURE, uv_up).a : 0.0;
		float down = inside_cell(uv_down, cell_min, cell_max) ? texture(TEXTURE, uv_down).a : 0.0;
		float left = inside_cell(uv_left, cell_min, cell_max) ? texture(TEXTURE, uv_left).a : 0.0;
		float right = inside_cell(uv_right, cell_min, cell_max) ? texture(TEXTURE, uv_right).a : 0.0;
		bool is_inside = center > 0.5;
		bool is_rim = !is_inside && (up > 0.5 || down > 0.5 || left > 0.5 || right > 0.5);
		if (is_rim) {
			COLOR = vec4(rim_color.rgb, rim_color.a * strength);
		} else if (is_inside) {
			COLOR = vec4(fill_color.rgb, fill_color.a * strength);
		} else {
			COLOR = vec4(0.0);
		}
	}
}
