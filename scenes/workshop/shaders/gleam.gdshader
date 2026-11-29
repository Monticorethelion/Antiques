shader_type canvas_item;
// P4: the reveal photo of a finished piece. Cross-fades the fresh work (wet glue line, raw seam) into
// the cured look, and sweeps a warm specular gleam across the body (never over the ink outline).
uniform sampler2D fresh_tex : filter_linear;
uniform float cure_mix = 1.0;     // 0 = fresh photo, 1 = cured photo (TEXTURE)
uniform float sweep = -1.0;       // band position, -0.3 .. 1.3 across the piece
uniform float strength = 0.0;     // how much the piece can gleam (polish / quality)
uniform float glow = 0.0;         // a soft overall lift once it's done

void fragment() {
	vec4 cured = texture(TEXTURE, UV);
	vec4 fresh = texture(fresh_tex, UV);
	vec4 c = mix(fresh, cured, clamp(cure_mix, 0.0, 1.0));
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	float ink = 1.0 - smoothstep(0.07, 0.17, distance(c.rgb, vec3(0.231, 0.165, 0.125)));
	float body = smoothstep(0.55, 0.95, c.a) * (1.0 - ink) * smoothstep(0.1, 0.28, l);
	float d = (UV.x * 0.78 + UV.y * 0.62) - (sweep * 1.5 - 0.05);
	float band = exp(-d * d * 70.0) + 0.45 * exp(-(d + 0.11) * (d + 0.11) * 260.0);
	vec3 spec = c.rgb + (vec3(1.0, 0.97, 0.88) - c.rgb) * 0.75;
	c.rgb = mix(c.rgb, spec, clamp(band * strength * body, 0.0, 0.9));
	c.rgb = mix(c.rgb, c.rgb + (vec3(1.0) - c.rgb) * vec3(0.12, 0.1, 0.06), glow * body);
	COLOR = c;
}
