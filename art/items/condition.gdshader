shader_type canvas_item;
// P3 condition / dirt presentation layer for item art (see ItemDB.apply_look / art_layers).
// Works on any square item texture (512 art or a thumb) on TextureRect / Sprite2D.
//
// Everything follows the illustration, not a screen-space noise field:
//  * every effect is clamped to the item's own silhouette with an inset, measured by sampling the
//    alpha around the pixel (rings x 8 directions), and the dark ink outline / ink linework is skipped;
//  * grime is low-frequency, multiply-blended brown-grey that pools toward the base, into crevices
//    (pixels darker than their surroundings) and against the inside of the outline, with less on
//    highlights; plus a dusty desaturation and a lifted black point; sparse specks are a light 2nd layer;
//  * chips are small tapered nicks that bite into the rim / silhouette edge only, showing the bisque /
//    underlying material with a thin dark rim; never discs in the middle of the body;
//  * per-category flavour readable at 128 px: tarnish & rust on metal, edge-toning & foxing on paper,
//    sun-fading & tide-ring stains on textiles, stained crazing on glaze, dried finish & scuffed edges on wood.
//
//   dirt  0..1  grime   wear  0..1  1 - condition/100
//   style 0 generic, 1 metal, 2 paper, 3 fabric, 4 glaze & enamel, 5 wood
//   shine 0..1  a slow glint sweep for clean, well-kept pieces (the payoff of clean + repair)

uniform float dirt : hint_range(0.0, 1.0) = 0.0;
uniform float wear : hint_range(0.0, 1.0) = 0.0;
uniform int style = 0;
uniform vec4 grime_col : source_color = vec4(0.30, 0.22, 0.13, 1.0);
uniform vec4 age_col : source_color = vec4(0.30, 0.36, 0.22, 1.0);
uniform vec4 chip_col : source_color = vec4(0.93, 0.90, 0.82, 1.0);
uniform float seed = 0.0;
uniform float shine = 0.0;
global uniform bool less_motion;   // Settings: the glint stays off the piece
// rw3: a piece that's sat on the booth shelf a week or more: washed-out and greyed (0 = off, 1 = stale)
uniform float stale : hint_range(0.0, 1.0) = 0.0;

const vec3 INK = vec3(0.231, 0.165, 0.125);
const float MAXD = 0.06;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * noise(p);
		p = p * 2.07 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v / 0.875;
}

// soft round spots on a jittered grid (sparse): 0..1 coverage
float spots(vec2 uv, float scale, float density, float rmin, float rmax) {
	vec2 g = uv * scale;
	vec2 i = floor(g);
	float best = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = i + vec2(float(x), float(y));
			if (hash(c + seed * 1.3) < density) {
				vec2 pos = c + vec2(hash(c + 3.1), hash(c + 7.7));
				float r = mix(rmin, rmax, hash(c + 11.3));
				best = max(best, 1.0 - smoothstep(r * 0.45, r, length(g - pos)));
			}
		}
	}
	return best;
}

// distance (in cell units) to the nearest voronoi cell border: crazing network
float craze_edge(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 pt = o + vec2(hash(i + o + 2.3), hash(i + o + 5.9)) * 0.85 + 0.075 - f;
			float d = dot(pt, pt);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return sqrt(d2) - sqrt(d1);
}

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

// a few short scratches at random angles
float scratches(vec2 uv, float density) {
	vec2 g = uv * 5.0;
	vec2 i = floor(g);
	float best = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = i + vec2(float(x), float(y));
			if (hash(c + seed + 21.7) < density) {
				vec2 m = c + vec2(hash(c + 1.9), hash(c + 4.4));
				float ang = hash(c + 8.8) * 3.14159;
				float len = 0.12 + 0.22 * hash(c + 6.6);
				vec2 dir = vec2(cos(ang), sin(ang)) * len;
				float d = seg_dist(g, m - dir, m + dir) / 5.0;
				best = max(best, (1.0 - smoothstep(0.0008, 0.0022, d)) * (0.5 + 0.5 * hash(c + 3.3)));
			}
		}
	}
	return best;
}

// chip bites: returns the bite depth (UV) at this point, 0 where there is none
float bite(vec2 uv, float density) {
	vec2 g = uv * 9.0;
	vec2 i = floor(g);
	float best = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = i + vec2(float(x), float(y));
			if (hash(c + seed * 0.7 + 13.1) < density) {
				vec2 pos = c + vec2(hash(c + 2.7), hash(c + 5.3));
				float rad = (0.03 + 0.02 * hash(c + 9.1));
				float dist = length(g - pos) / 9.0;
				best = max(best, rad - dist * 0.9);
			}
		}
	}
	return best;
}

varying vec4 vcol;

void vertex() {
	vcol = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec4 outc = c;
	bool active = (dirt > 0.005 || wear > 0.005);
	if (c.a > 0.5 && active) {
		vec2 suv = UV + vec2(seed * 0.37, seed * 0.61);
		// --- silhouette distance + neighbourhood brightness ---------------------------------------
		float d = MAXD;
		float lsum = 0.0;
		float wsum = 0.0;
		for (int k = 0; k < 8; k++) {
			float ang = float(k) * 0.7853982 + 0.3;
			vec2 dir = vec2(cos(ang), sin(ang));
			for (int i = 1; i <= 12; i++) {
				float r = float(i) * 0.005;
				vec4 s = texture(TEXTURE, UV + dir * r);
				if (s.a < 0.5) { d = min(d, r - 0.0025); }
				if (i == 7) {
					lsum += dot(s.rgb, vec3(0.299, 0.587, 0.114)) * s.a;
					wsum += s.a;
				}
			}
		}
		float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		float avgL = wsum > 0.01 ? lsum / wsum : lum;
		float inkness = 1.0 - smoothstep(0.07, 0.17, distance(c.rgb, INK));
		// effects stay inside the silhouette, clear of the outline band, and off ink linework
		float inner = smoothstep(0.003, 0.009, d);
		float mask = inner * (1.0 - inkness);
		float cav = clamp((avgL - lum) * 3.0, 0.0, 1.0);     // darker than surroundings: crevice
		float hi = clamp((lum - avgL) * 3.0, 0.0, 1.0);      // highlight
		float bottom = smoothstep(0.3, 0.92, UV.y);           // grime settles toward the base
		float rimacc = 1.0 - smoothstep(0.025, 0.06, d);      // and collects against the inner edge
		float lf = fbm(suv * 3.1);
		float lf2 = fbm(suv * 7.3 + 5.0);
		vec3 col = c.rgb;
		float alpha = c.a;
		float age = clamp(wear * 0.7 + dirt * 0.55, 0.0, 1.0);

		// --- per-material ageing --------------------------------------------------------------------
		if (style == 1) {
			// tarnish / rust: patchy film pooling in crevices, against edges and low down; dull highlights
			float t = smoothstep(0.42, 0.78, lf2 * 0.75 + cav * 0.35 + rimacc * 0.25 + bottom * 0.2);
			col = mix(col, age_col.rgb * (0.55 + 0.6 * lum), t * age * 0.75 * mask);
			col = mix(col, col * 0.78, hi * age * mask);
			float rs = spots(suv + 6.1, 26.0, 0.35, 0.12, 0.32) * smoothstep(0.45, 0.7, lf);
			col = mix(col, age_col.rgb * 0.85, rs * age * 0.6 * mask);
		} else if (style == 2) {
			// paper: overall toning, browned edges, clustered foxing
			float tone = 1.0 - smoothstep(0.02, 0.09, d);
			col = mix(col, col * vec3(0.95, 0.85, 0.64), age * (0.35 + 0.55 * tone) * (1.0 - inkness));
			float fx = spots(suv, 15.0, 0.3 + 0.3 * age, 0.12, 0.3) * smoothstep(0.35, 0.65, fbm(suv * 2.2 + 1.0));
			col = mix(col, age_col.rgb, fx * age * 0.6 * mask);
		} else if (style == 3) {
			// textiles: sun-fading from the top, patchy; greyer and lighter
			float fade = age * (0.35 + 0.45 * (1.0 - UV.y)) * (0.65 + 0.7 * lf);
			vec3 faded = mix(vec3(lum), col, 0.35) * 0.92 + vec3(0.12, 0.11, 0.08);
			col = mix(col, faded, clamp(fade, 0.0, 1.0) * 0.75 * mask);
			// tide-ring stains
			float st = spots(suv + 0.3, 4.0, 0.4, 0.22, 0.42);
			float ring = clamp(st * (1.0 - st) * 4.0, 0.0, 1.0);
			col = mix(col, col * vec3(0.78, 0.7, 0.56), (ring * 0.6 + st * 0.25) * dirt * mask);
			// a couple of tiny moth holes on badly worn cloth (dark, the lining shows)
			float moth = spots(suv + 4.2, 9.0, 0.12, 0.05, 0.1);
			col = mix(col, vec3(0.16, 0.12, 0.09), smoothstep(0.5, 0.8, moth) * step(0.6, wear) * mask);
		} else if (style == 4) {
			// glaze: stained crazing, darker toward the base, where dirt seeped in
			float ce = craze_edge(suv * 13.0);
			float cl = 1.0 - smoothstep(0.0, 0.045, ce);
			float craze = cl * (0.35 + 0.65 * bottom) * clamp(wear * 1.1 + dirt * 0.45, 0.0, 1.0);
			craze *= smoothstep(0.3, 0.55, fbm(suv * 2.5 + 7.0));
			col = mix(col, col * grime_col.rgb * 2.2, clamp(craze, 0.0, 1.0) * 0.55 * mask);
		} else if (style == 5) {
			// wood: dried-out finish, scuffed lighter edges
			col = mix(col, mix(vec3(lum), col, 0.55) * vec3(1.08, 0.98, 0.86), age * 0.35 * mask);
			float scuff = (1.0 - smoothstep(0.025, 0.045, d)) * smoothstep(0.5, 0.72, noise(suv * 22.0)) * wear;
			col = mix(col, chip_col.rgb, scuff * 0.6 * (1.0 - inkness));
		}

		// --- grime: dusty film, then low-frequency brown-grey multiply ------------------------------
		if (dirt > 0.0) {
			// dusty desaturation + lifted black point (dust settles everywhere, a bit more on top faces)
			col = mix(col, vec3(lum), dirt * 0.4 * mask);
			vec3 dust = vec3(0.64, 0.6, 0.53);
			col = mix(col, dust, dirt * (0.14 + 0.16 * (1.0 - bottom)) * mask);
			float gw = 0.12 + 0.85 * bottom + 0.5 * smoothstep(0.38, 0.78, lf) + 0.25 * smoothstep(0.5, 0.8, lf2)
				+ 0.4 * cav + 0.45 * rimacc - 0.5 * hi;
			float g = clamp(dirt * gw, 0.0, 1.0);
			vec3 gm = clamp(grime_col.rgb * 2.1, vec3(0.0), vec3(1.0));
			col = mix(col, col * gm, g * 0.85 * mask);
			// a damp tide-mark near the base
			float level = 0.76 + 0.05 * (noise(vec2(suv.x * 5.0, seed)) - 0.5);
			float tl = 1.0 - smoothstep(0.0, 0.006, abs(UV.y - level));
			float below = smoothstep(level - 0.004, level + 0.004, UV.y);
			float tw = smoothstep(0.5, 0.85, dirt);
			col = mix(col, col * gm, (tl * 0.45 + below * 0.25) * tw * mask);
			// sparse specks: dark grit and pale dust flecks
			float sp1 = spots(suv + 2.3, 48.0, dirt * 0.16, 0.12, 0.26);
			col = mix(col, grime_col.rgb * 0.7, sp1 * 0.55 * mask);
			float sp2 = spots(suv + 9.1, 56.0, dirt * 0.1, 0.12, 0.24);
			col = mix(col, dust * 1.1, sp2 * 0.4 * mask);
		}

		// --- wear: a few short scratches, hairline crack ------------------------------------------
		if (wear > 0.3 && style != 2 && style != 3) {
			float sc = scratches(suv, (wear - 0.3) * 0.5);
			vec3 sccol = lum < 0.45 ? mix(col, vec3(0.85, 0.82, 0.75), 0.45) : col * 0.72;
			col = mix(col, sccol, sc * 0.45 * mask);
		}
		if (wear > 0.65 && (style == 4 || style == 0)) {
			float cn = abs(fbm(suv * 3.0 + 9.0) - 0.5);
			float crack = (1.0 - smoothstep(0.0, 0.01, cn)) * (1.0 - smoothstep(0.06, 0.16, d))
				* step(0.62, noise(suv * 2.0 + 1.3));
			col = mix(col, col * 0.55, crack * 0.6 * mask);
		}

		// --- chips: a few small bites out of the rim / silhouette edge --------------------------------
		// Bite centres sit on a jittered grid; a bite only exists where its centre lands near the edge,
		// so it is a small rounded nick into the outline, never a disc in the middle of the body.
		if (wear > 0.25 && style != 2 && style != 3) {
			float depth = bite(suv, (wear - 0.25) * 0.7);
			depth *= 0.8 + 0.4 * noise(suv * 160.0);
			if (depth > 0.003 && d < depth) {
				// exposed body: bisque / bare metal / bare wood; the silhouette is kept (no see-through
				// specks), with a thin dark line along the fresh break and where the glaze/paint stops
				float t = d / depth;
				col = chip_col.rgb * mix(0.78, 1.0, smoothstep(0.0, 0.5, t));
				col = mix(col, col * 0.85, dirt * 0.5);
				float rim = smoothstep(0.68, 0.94, t) + (1.0 - smoothstep(0.004, 0.009, d));
				col = mix(col, INK * 1.15, clamp(rim, 0.0, 1.0) * 0.9);
			}
		}

		// leave the soft contact shadow (semi-transparent) untouched
		float body = smoothstep(0.55, 0.9, c.a);
		outc = vec4(mix(c.rgb, col, body), mix(c.a, alpha, body));
	}
	// --- shine: a soft glint sweep on clean, sound pieces -----------------------------------------
	if (shine > 0.0 && c.a > 0.5) {
		float lum2 = dot(outc.rgb, vec3(0.299, 0.587, 0.114));
		float band = less_motion ? -0.8 : fract(TIME * 0.18 + seed * 0.13) * 2.6 - 0.8;
		float sweep = 1.0 - smoothstep(0.0, 0.07, abs(UV.x + UV.y * 0.6 - band));
		float ink2 = 1.0 - smoothstep(0.07, 0.17, distance(outc.rgb, INK));
		vec3 sc = mix(outc.rgb, vec3(1.0, 0.98, 0.9), sweep * 0.32 * shine * smoothstep(0.35, 0.8, lum2 + 0.2) * (1.0 - ink2));
		outc.rgb = mix(sc, sc * 1.06, shine * 0.6);
	}
	if (stale > 0.0) {
		float lum3 = dot(outc.rgb, vec3(0.299, 0.587, 0.114));
		outc.rgb = mix(outc.rgb, vec3(lum3) * vec3(1.02, 0.99, 0.94), 0.6 * stale);
	}
	COLOR = outc * vcol;
}
