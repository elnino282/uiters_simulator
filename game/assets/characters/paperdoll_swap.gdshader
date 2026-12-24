shader_type canvas_item;
// Paperdoll palette swap (G4): every layer sheet is drawn with the skin and hair key ramps of
// game/art_source/char_paperdoll_v04/forms.py; each is replaced by the player's skin tone and hair colour.
// Exact colour match (nearest filtering, binary alpha); outlines and clothes are never touched.

uniform vec4 skin_from[4] : source_color;
uniform vec4 skin_to[4] : source_color;
uniform vec4 hair_from[4] : source_color;
uniform vec4 hair_to[4] : source_color;
// Distance from the origin to the eye columns and mouth row. Other users of the palette swap leave this off.
uniform vec2 face_sample = vec2(0.0);
const float TOLERANCE = 0.01;

void vertex() {
	float zoom = length(CANVAS_MATRIX[0].xy);
	if (face_sample.x > 0.0 && zoom > 0.0 && zoom < 1.0) {
		// At 0.8x both eyes fall between pixel centres. Shift all layers together
		// by half a texel at that zoom, keeping the mouth visible through the walk bob.
		vec2 distance_to_sample = abs(fract(face_sample * zoom) - 0.5);
		vec2 missed = step(vec2(0.5 * zoom), distance_to_sample);
		VERTEX += missed * (0.4 / zoom);
	}
}

void fragment() {
	vec4 c = COLOR;
	for (int i = 0; i < 4; i++) {
		if (distance(c.rgb, skin_from[i].rgb) < TOLERANCE) {
			c.rgb = skin_to[i].rgb;
		} else if (distance(c.rgb, hair_from[i].rgb) < TOLERANCE) {
			c.rgb = hair_to[i].rgb;
		}
	}
	COLOR = c;
}
