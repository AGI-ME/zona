shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, fog_disabled, ambient_light_disabled;
// Великі повільні пасма туману біля землі. Без читання глибини: м'якість дають край картки, висота й відстань.
uniform sampler2D t_card : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform vec3 color = vec3(0.45, 0.47, 0.48);
uniform float alpha = 0.2;
uniform float span = 78.0;
uniform float near_from = 5.0;
uniform float near_to = 15.0;
uniform float base_y = 0.0;
uniform vec4 dry_min[8];
uniform vec4 dry_max[8];
uniform int dry_n = 0;
global uniform vec4 env_clock;
varying float v_a;
varying float v_y;

void vertex() {
	vec3 seed = MODEL_MATRIX[3].xyz;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec2 p = seed.xz * span + vec2(0.42, 0.18) * env_clock.x * (0.5 + seed.y);
	vec2 q = mod(p - cam.xz + span * 0.5, span) - span * 0.5 + cam.xz;
	vec2 to = cam.xz - q;
	float d = length(to);
	to /= max(d, 0.01);
	vec2 r = vec2(to.y, -to.x);
	float h = 4.6 + 3.4 * fract(seed.y * 7.7);
	float w = h * (1.9 + 0.8 * seed.y);
	vec3 wp = vec3(q.x + r.x * VERTEX.x * w * 2.0, base_y - 0.6 + (VERTEX.y + 0.5) * h, q.y + r.y * VERTEX.x * w * 2.0);
	v_y = wp.y - base_y;
	v_a = smoothstep(near_from, near_to, d) * (1.0 - smoothstep(span * 0.36, span * 0.49, d));
	vec3 cq = vec3(q.x, base_y + 1.0, q.y);
	for (int i = 0; i < dry_n; i++) {
		vec3 a = step(dry_min[i].xyz - vec3(9.0, 3.0, 9.0), cq) * step(cq, dry_max[i].xyz + vec3(9.0, 3.0, 9.0));
		v_a *= 1.0 - a.x * a.y * a.z;
	}
	if (v_a < 0.004) { wp = vec3(0.0, 5000.0, 0.0); }
	if (fract(seed.x * 9.0) > 0.5) { UV.x = 1.0 - UV.x; }
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	ALBEDO = color;
	ALPHA = texture(t_card, UV).r * alpha * v_a * smoothstep(-0.05, 0.9, v_y);
}
