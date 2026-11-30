shader_type canvas_item;
// P4 cleaning: shows a (cleaner) render of the item through a painted mask.
uniform sampler2D mask_tex : filter_linear;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float m = texture(mask_tex, UV).r;
	COLOR = vec4(c.rgb, c.a * smoothstep(0.0, 1.0, m));
}
