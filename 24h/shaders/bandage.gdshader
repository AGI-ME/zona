shader_type spatial;
// Бинт: навскісні витки, бруд і пляма, що проступила.
varying vec3 v;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.7, 311.9))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { v = VERTEX; }
void fragment() {
	float a = atan(v.x, v.z);
	float turn = fract(v.y * 34.0 + a * 0.32 + 0.12 * sin(a * 3.0));
	float edge = smoothstep(0.0, 0.16, turn) * smoothstep(1.0, 0.9, turn);
	float weave = 0.92 + 0.08 * sin(v.y * 1900.0) * sin(a * 160.0);
	float dirt = noise(vec2(a * 4.0, v.y * 38.0)) * 0.6 + noise(vec2(a * 13.0, v.y * 110.0)) * 0.4;
	vec3 cloth = mix(vec3(0.42, 0.38, 0.29), vec3(0.20, 0.16, 0.11), smoothstep(0.35, 0.85, dirt)) * weave * mix(0.45, 1.0, edge);
	float spot = length(vec2(a * 0.09, v.y * 1.15) + (dirt - 0.5) * 0.035);
	ALBEDO = mix(cloth, vec3(0.105, 0.014, 0.009), smoothstep(0.066, 0.03, spot) * 0.9);
	ROUGHNESS = 0.97;
	SPECULAR = 0.15;
}
