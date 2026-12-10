shader_type spatial;
// Procedural football pitch: mowing stripes (with view-dependent sheen),
// multi-octave colour variation, goal-mouth wear and every IFAB marking drawn
// analytically with screen-space anti-aliasing. All sizes in metres.

uniform vec3 grass_a : source_color = vec3(0.20, 0.45, 0.13);
uniform vec3 grass_b : source_color = vec3(0.16, 0.38, 0.11);
uniform vec3 grass_outer : source_color = vec3(0.14, 0.33, 0.10);
uniform vec3 worn_color : source_color = vec3(0.36, 0.33, 0.18);
uniform vec3 line_color : source_color = vec3(0.93, 0.95, 0.93);
uniform float half_length = 52.5;
uniform float half_width = 34.0;
uniform float line_width = 0.12;
uniform float stripe_width = 5.25;
uniform float detail = 1.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

float rect_outline(vec2 p, vec2 c, vec2 h) {
	vec2 d = abs(p - c) - h;
	return abs(length(max(d, 0.0)) + min(max(d.x, d.y), 0.0));
}

// Distance to the nearest marking centre-line (lines) and to filled spots.
float markings(vec2 p, out float spot) {
	float lw2 = line_width * 0.5;
	float hl = half_length;
	float hw = half_width;
	float d = rect_outline(p, vec2(0.0), vec2(hl - lw2, hw - lw2));
	d = min(d, seg(p, vec2(0.0, -hw), vec2(0.0, hw)));
	d = min(d, abs(length(p) - (9.15 - lw2)));
	spot = length(p) - 0.15;
	// Mirror to the right half for the boxes.
	vec2 m = vec2(abs(p.x), p.y);
	float pa_d = 16.5;
	float pa_w = 20.16;
	float ga_d = 5.5;
	float ga_w = 9.16;
	d = min(d, rect_outline(m, vec2(hl - pa_d * 0.5, 0.0), vec2(pa_d * 0.5 - lw2, pa_w - lw2)));
	d = min(d, rect_outline(m, vec2(hl - ga_d * 0.5, 0.0), vec2(ga_d * 0.5 - lw2, ga_w - lw2)));
	vec2 ps = vec2(hl - 11.0, 0.0);
	spot = min(spot, length(m - ps) - 0.13);
	float arc = abs(length(m - ps) - (9.15 - lw2));
	if (m.x > hl - pa_d) {
		arc = 1e3;
	}
	d = min(d, arc);
	vec2 q = abs(p);
	float corner = abs(length(q - vec2(hl, hw)) - (1.0 - lw2));
	if (q.x > hl || q.y > hw) {
		corner = 1e3;
	}
	d = min(d, corner);
	return d;
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 q = abs(p);
	bool on_pitch = q.x < half_length + 1.5 && q.y < half_width + 1.5;

	// Mowing stripes run across the pitch (bands along X).
	float stripe = mod(floor((p.x + half_length) / stripe_width), 2.0);
	// View-dependent sheen: grass blades lean with the mower direction.
	vec3 view_w = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float sheen = 0.5 + 0.5 * view_w.x * (stripe * 2.0 - 1.0);
	vec3 col = mix(grass_b, grass_a, mix(stripe, sheen, 0.35));
	if (!on_pitch) {
		col = grass_outer;
	}

	// Colour variation (large patches + fine blades).
	float n_large = fbm(p * 0.08);
	float n_fine = vnoise(p * 9.0) * detail;
	col *= 0.86 + 0.24 * n_large;
	col *= 0.93 + 0.12 * n_fine;
	col = mix(col, col * vec3(1.08, 1.04, 0.82), smoothstep(0.55, 0.85, fbm(p * 0.21 + 7.0)) * 0.5);

	// Wear in the goal mouths and centre circle.
	float wear = 0.0;
	vec2 gm = vec2(q.x - (half_length - 4.0), p.y);
	wear = max(wear, (1.0 - smoothstep(1.0, 5.0, length(gm * vec2(0.7, 0.45)))) * 0.38);
	wear = max(wear, (1.0 - smoothstep(0.3, 2.2, length(vec2(q.x - (half_length - 11.0), p.y)))) * 0.3);
	wear = max(wear, (1.0 - smoothstep(0.0, 2.5, length(p))) * 0.35);
	wear *= 0.45 + 0.55 * smoothstep(0.3, 0.7, fbm(p * 0.9));
	col = mix(col, worn_color, wear);

	// Markings
	float spot;
	float d = markings(p, spot);
	float aa = max(fwidth(d), 0.002) * 1.2;
	float lw2 = line_width * 0.5;
	float line_mask = 1.0 - smoothstep(lw2 - aa, lw2 + aa, d);
	float aas = max(fwidth(spot), 0.002);
	line_mask = max(line_mask, 1.0 - smoothstep(-aas, aas, spot));
	line_mask *= 0.88 + 0.12 * n_fine;
	col = mix(col, line_color, line_mask);

	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.75, line_mask);
	SPECULAR = 0.25;
	// Fine normal variation reads as grass texture at grazing angles.
	vec2 g = vec2(vnoise(p * 14.0), vnoise(p * 14.0 + 31.0)) - 0.5;
	NORMAL_MAP = normalize(vec3(g * 0.35 * detail, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
}
