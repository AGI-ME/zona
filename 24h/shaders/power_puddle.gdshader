shader_type spatial;
render_mode specular_schlick_ggx, shadows_disabled;
// Калюжа під обірваним дротом: темна вода з відбитим небом, берег рваний і м'який. center у координатах моделі.
uniform vec2 center = vec2(0.6, -0.3);
uniform float radius = 1.42;
varying vec2 q;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { q = VERTEX.xz - center; }
void fragment() {
	float d = length(q);
	float shore = radius * (0.72 + 0.26 * noise(q * 1.7 + 7.0) + 0.06 * noise(q * 9.0));
	float wet = smoothstep(shore, shore - 0.16, d);
	float ring = sin(d * 21.0 - TIME * 5.0) * exp(-d * 1.7) * 0.10;
	float rain = (noise(q * 14.0 + TIME * 1.3) - noise(q * 14.0 - TIME * 1.1 + 5.0)) * 0.035;
	vec2 dir = d > 0.01 ? q / d : vec2(0.0);
	vec3 n = normalize(vec3(dir.x * ring + rain, 1.0, dir.y * ring - rain));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = mix(vec3(0.024, 0.018, 0.012) * (0.7 + 0.6 * noise(q * 11.0)), vec3(0.010, 0.011, 0.010), wet);
	ROUGHNESS = mix(0.6, 0.07, wet);
	// Навколо сосни, а не чисте небо: відбиток темніший і рваний.
	SPECULAR = mix(0.2, 0.05 + 0.3 * smoothstep(0.35, 0.75, noise(q * 1.3 + n.xz * 3.0 + 2.0)), wet);
	ALPHA = mix(0.88, 0.95, wet);
}
