shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 u = UV;
	float y = 1.0 - u.y;
	float t = TIME * 1.7 + seed;
	float w = n(vec2(u.x * 3.0 + seed, y * 2.5 - t * 1.6)) - 0.5;
	float x = (u.x - 0.5 + w * 0.35 * y) * 2.0;
	float d = n(vec2(u.x * 5.0 + seed, y * 4.0 - t * 2.4)) * 0.6 + n(vec2(u.x * 11.0, y * 8.0 - t * 3.6)) * 0.4;
	float shape = 1.0 - smoothstep(0.0, 1.0, abs(x) / max(0.06, (1.0 - y) * 0.85 * (0.55 + d * 0.7)));
	float body = shape * smoothstep(1.0, 0.25, y + (1.0 - d) * 0.55) * smoothstep(0.0, 0.08, y);
	vec3 c = mix(vec3(1.0, 0.22, 0.03), vec3(1.0, 0.72, 0.28), clamp(body * 1.5 - y * 0.6, 0.0, 1.0));
	ALBEDO = c * body * 1.9;
	ALPHA = clamp(body, 0.0, 1.0);
}
