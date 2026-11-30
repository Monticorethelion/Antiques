shader_type canvas_item;
// P4 loupe: magnifies whatever is drawn beneath it (screen texture) inside a circle,
// with a little barrel bulge, chromatic fringe at the rim and a glassy highlight.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec2 center_uv = vec2(0.5);
uniform float zoom = 2.0;
uniform float aspect = 1.7778;

void fragment() {
	vec2 d = UV - vec2(0.5);
	float r = length(d) * 2.0;
	if (r > 1.0) discard;
	float bulge = 1.0 - 0.18 * r * r;
	vec2 off = SCREEN_UV - center_uv;
	vec2 suv = center_uv + off * bulge / zoom;
	vec3 col = texture(screen_tex, suv).rgb;
	float fr = smoothstep(0.75, 1.0, r) * 0.004;
	col.r = texture(screen_tex, suv + off * fr * 8.0).r;
	col.b = texture(screen_tex, suv - off * fr * 8.0).b;
	// brighten a touch (lit loupe) and vignette toward the rim
	col *= 1.08 - 0.25 * smoothstep(0.6, 1.0, r);
	// glass highlight
	float hl = smoothstep(0.30, 0.0, length(d - vec2(-0.18, -0.2))) * 0.18;
	col += vec3(hl);
	float edge = smoothstep(1.0, 0.96, r);
	COLOR = vec4(col, edge);
}
