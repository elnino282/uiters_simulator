shader_type canvas_item;
// Paperdoll palette swap (G4): every layer sheet is drawn with the skin and hair key ramps of
// game/art_source/char_paperdoll_v02/make_paperdoll.py; each is replaced by the player's skin tone and hair colour.
// Exact colour match (nearest filtering, binary alpha); outlines and clothes are never touched.

uniform vec4 skin_from[4] : source_color;
uniform vec4 skin_to[4] : source_color;
uniform vec4 hair_from[4] : source_color;
uniform vec4 hair_to[4] : source_color;
const float TOLERANCE = 0.01;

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
