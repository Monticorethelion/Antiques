shader_type canvas_item;
// P4: soft round fade at the edges of a photographed square, so it melts into the felt behind.
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float d = length((UV - vec2(0.5)) * vec2(1.0, 1.05));
	c.a *= 1.0 - smoothstep(0.36, 0.5, d);
	COLOR = c;
}
