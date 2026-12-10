shader_type spatial;
render_mode unshaded;
// Animated LED advertising board (original abstract graphics, no real brands).

uniform vec3 color_a : source_color = vec3(0.78, 1.0, 0.24);
uniform vec3 color_b : source_color = vec3(0.14, 0.88, 1.0);
uniform vec3 color_bg : source_color = vec3(0.03, 0.05, 0.12);
uniform float length_m = 100.0;
uniform float brightness = 1.6;

void fragment() {
	vec2 p = vec2(UV.x * length_m, UV.y);
	float t = TIME * 0.35;
	float phase = floor(mod(t, 3.0));
	vec3 col = color_bg;
	// Pattern 1: diagonal chevrons sweeping
	float chev = step(0.5, fract((p.x + abs(p.y - 0.5) * 2.0) * 0.25 - TIME * 0.8));
	// Pattern 2: gradient wave
	float wave = 0.5 + 0.5 * sin(p.x * 0.15 - TIME * 2.0);
	// Pattern 3: blocks
	float blocks = step(0.55, fract(sin(floor(p.x * 0.5) * 12.9898 + floor(TIME * 2.0)) * 43758.5453));
	vec3 c1 = mix(color_bg, color_a, chev * 0.9);
	vec3 c2 = mix(color_b, color_a, wave);
	vec3 c3 = mix(color_bg, color_b, blocks);
	float f = fract(t);
	float blend = smoothstep(0.85, 1.0, f);
	vec3 cur = phase < 0.5 ? c1 : (phase < 1.5 ? c2 : c3);
	vec3 nxt = phase < 0.5 ? c2 : (phase < 1.5 ? c3 : c1);
	col = mix(cur, nxt, blend);
	// LED pixel grid
	vec2 px = fract(vec2(p.x * 40.0, p.y * 40.0));
	col *= 0.75 + 0.25 * step(0.15, px.x) * step(0.15, px.y);
	// Top/bottom trims
	col = mix(col, vec3(0.02), step(p.y, 0.06) + step(0.94, p.y));
	ALBEDO = col * brightness;
}
