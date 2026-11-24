shader_type canvas_item;
// Shows the texture in square blocks of `block` texels (1 = as drawn). The boot splash steps it down from large
// blocks to 1 to let the UIT logo appear; whole steps only, no fades.
uniform float block = 1.0;

void fragment() {
	vec2 size = vec2(textureSize(TEXTURE, 0));
	float step_size = max(block, 1.0);
	vec2 texel = (floor(UV * size / step_size) + 0.5) * step_size;
	COLOR = texture(TEXTURE, clamp(texel, vec2(0.5), size - vec2(0.5)) / size);
}
