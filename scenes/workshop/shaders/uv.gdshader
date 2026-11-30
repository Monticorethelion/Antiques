shader_type canvas_item;
// P4 blacklight: dark violet room with a torch pool that tints what it touches.
uniform vec2 torch = vec2(640.0, 400.0);
uniform float radius = 110.0;
uniform vec2 rect_size = vec2(1280.0, 720.0);
uniform float on = 1.0;

void fragment() {
	vec2 p = UV * rect_size;
	float d = length(p - torch) / radius;
	float pool = smoothstep(1.0, 0.55, d);
	vec3 dark = vec3(0.05, 0.02, 0.12);
	vec3 violet = vec3(0.42, 0.18, 0.85);
	float a = mix(0.86, 0.38, pool) * on;
	vec3 c = mix(dark, violet, pool * 0.85);
	COLOR = vec4(c, a);
}
