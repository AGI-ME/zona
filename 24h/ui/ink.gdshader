shader_type canvas_item;
// Нерівний відбиток друкарської літери: де густо, де ледь торкнуло.
varying vec2 lp;
void vertex() { lp = VERTEX; }
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float big = noise(lp * 0.035 + 3.0);
	float fine = noise(lp * 0.75);
	float k = mix(0.72, 1.0, big) * mix(0.80, 1.0, smoothstep(0.12, 0.42, fine));
	COLOR.a *= k;
}
