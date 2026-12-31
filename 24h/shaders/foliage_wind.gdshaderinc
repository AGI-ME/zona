// Спільний вітер: повільні пориви йдуть полем, дрібне тремтіння — фазою.
global uniform float wind_strength;
global uniform float snow_amount;
global uniform float wetness;
// Поріг вирізання: зблизька сталий, здалеку — випадковий по клітинках самої картинки (розмір ≈ піксель),
// тож крона з тонких прутиків лишається прозорою, а не злипається в пляму.
float hash_cut(vec2 q, float lod, float cut) {
	float l = floor(lod + 0.5);
	vec2 c = floor(q / exp2(l));
	float h = fract(sin(dot(c, vec2(12.9898, 78.233)) + l * 3.7) * 43758.5453);
	return mix(cut, 0.10 + 0.80 * h, clamp(lod * 0.9 - 0.15, 0.0, 1.0));
}
vec3 sway(vec3 wpos, vec3 root, float amount, float phase, float t) {
	float w = wind_strength;
	float g = sin(dot(root.xz, vec2(0.071, 0.053)) - t * 0.9) * 0.5 + 0.5;       // порив
	g = 0.35 + g * g * 0.9;
	float a = sin(t * (1.1 + phase * 0.5) + root.x * 0.7 + root.z * 0.4 + phase * 6.3);
	float b = sin(t * (3.1 + phase * 2.3) + wpos.x * 1.3 + wpos.y * 0.9 + phase * 19.0);
	vec2 dir = vec2(0.86, 0.5);
	vec2 o = dir * (0.55 * g + 0.45 * a * g + 0.12 * b) + vec2(-dir.y, dir.x) * (0.22 * b + 0.12 * a);
	float k = amount * w;
	return vec3(o.x * k, -k * k * 0.12, o.y * k);
}
