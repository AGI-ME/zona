shader_type spatial;
render_mode cull_disabled;
// Розмотаний бинт: UV.x уздовж стрічки в метрах, UV.y упоперек 0..1.
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.7, 311.9))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = vec2(UV.x * 15.0, UV.y);
	float n = noise(p * vec2(2.0, 2.5)) * 0.6 + noise(p * vec2(9.0, 8.0)) * 0.4;
	float weave = 0.86 + 0.14 * sin(UV.x * 2600.0) * sin(UV.y * 190.0);
	vec3 cloth = mix(vec3(0.43, 0.39, 0.31), vec3(0.22, 0.18, 0.13), smoothstep(0.4, 0.85, n)) * weave;
	// Пляма проступала крізь кожен виток, далі від ноги — блідіша.
	float turn = abs(fract(UV.x / 0.43 + 0.5) - 0.5) * 0.43;
	float blood = smoothstep(0.075, 0.02, turn + (n - 0.5) * 0.07 + abs(UV.y - 0.5) * 0.05) * exp(-UV.x * 0.55);
	ALBEDO = mix(cloth, vec3(0.105, 0.014, 0.009), blood * 0.95);
	float frayed = min(UV.y, 1.0 - UV.y) + noise(vec2(UV.x * 140.0, 3.0)) * 0.05;
	ALPHA = step(0.035, frayed);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.97;
	SPECULAR = 0.1;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
