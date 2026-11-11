shader_type canvas_item;
// Placeholder UIT uniform (CHAPTER_1 §9, owner 2026-11-11): until player art exists, the placeholder's yellow shirt
// turns white. The brown backpack is left alone. Exact colour match only (nearest filtering); no alpha change.

uniform vec4 shirt_from : source_color = vec4(0.937255, 0.721569, 0.309804, 1.0); // #efb84f
uniform vec4 shirt_to : source_color = vec4(0.933333, 0.898039, 0.811765, 1.0); // #eee5cf
const float TOLERANCE = 0.02;

void fragment() {
	vec4 c = COLOR;
	if (distance(c.rgb, shirt_from.rgb) < TOLERANCE) {
		c.rgb = shirt_to.rgb;
	}
	COLOR = c;
}
