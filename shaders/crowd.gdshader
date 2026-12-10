shader_type spatial;
// Painted crowd for a stand slope: rows of seats (UV.y), seats along UV.x.
// Each seat cell randomly holds a spectator (shirt + head) that bobs; the
// excitement uniform raises occupancy motion (goal celebrations).

uniform vec2 seats = vec2(200.0, 24.0);   // seats along, rows up
uniform vec3 seat_color : source_color = vec3(0.07, 0.12, 0.28);
uniform vec3 home_color : source_color = vec3(0.85, 0.12, 0.18);
uniform vec3 away_color : source_color = vec3(0.95, 0.95, 0.97);
uniform float occupancy = 0.86;
uniform float excitement = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 g = UV * seats;
	vec2 id = floor(g);
	vec2 f = fract(g);
	float h = hash(id);
	float h2 = hash(id + 17.3);
	vec3 col = seat_color * (0.7 + 0.3 * f.y);
	// Step riser shading
	col *= mix(0.55, 1.0, smoothstep(0.0, 0.18, f.y));
	if (h < occupancy) {
		float speed = 1.5 + h2 * 2.5 + excitement * 6.0;
		float bob = sin(TIME * speed + h * 40.0) * (0.04 + excitement * 0.14);
		vec2 c = f - vec2(0.5, 0.42 + bob);
		vec3 shirt = mix(home_color, away_color, step(0.78, h2));
		shirt = mix(shirt, vec3(h2, fract(h2 * 7.0), fract(h2 * 13.0)), step(0.9, h));
		shirt *= 0.75 + 0.35 * hash(id + 3.1);
		float body = 1.0 - smoothstep(0.26, 0.3, length(c * vec2(1.0, 1.3)) );
		body *= step(c.y, 0.05);
		vec2 hc = c - vec2(0.0, 0.22);
		float head = 1.0 - smoothstep(0.12, 0.15, length(hc));
		vec3 skin = mix(vec3(0.95, 0.75, 0.6), vec3(0.35, 0.22, 0.15), hash(id + 9.0));
		col = mix(col, shirt, body);
		col = mix(col, skin, head);
		// Raised arms when excited
		float arm = excitement * step(0.5, fract(h * 3.0)) * (1.0 - smoothstep(0.03, 0.05, abs(c.x - 0.22 * sign(c.x)))) * step(0.1, c.y) * step(c.y, 0.45);
		col = mix(col, skin, arm);
	}
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
