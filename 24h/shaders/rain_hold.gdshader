shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, ambient_light_disabled;
// Завислі краплі навколо Невпаді: висять у світі нерухомо, ледь тремтять, у кожній — перевернуте небо.
uniform vec3 center = vec3(0.0);
uniform float radius = 0.0;
uniform float box = 9.0;
uniform vec3 sky_c = vec3(0.62, 0.67, 0.72);
uniform vec3 low_c = vec3(0.05, 0.055, 0.05);
uniform float glint = 1.0;
uniform float fall = 0.0;              // 0 висять; >0 — відпущені, падають
global uniform vec4 env_clock;
varying float v_a;
varying flat float v_h;

void vertex() {
	vec3 seed = MODEL_MATRIX[3].xyz;
	v_h = fract(seed.x * 37.7 + seed.z * 91.3);
	vec3 q = mod(seed * box - center + box * 0.5, box) - box * 0.5 + center;
	q.y += sin(env_clock.x * 1.3 + v_h * 50.0) * 0.006 - fall * (0.8 + 0.4 * v_h);
	vec3 cam = CAMERA_POSITION_WORLD;
	float d = distance(q, center);
	float vis = 1.0 - smoothstep(radius * 0.8, radius, d);
	float cd = distance(q, cam);
	vis *= smoothstep(0.35, 0.8, cd);
	vec3 to = normalize(cam - q);
	vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	vec3 u = cross(to, r);
	float sz = (0.0065 + 0.0135 * v_h * v_h) * vis;
	sz = max(sz, cd * 0.0017 * vis);
	vec3 wp = q + r * VERTEX.x * 2.0 * sz + u * VERTEX.y * 2.0 * sz * 1.35;
	if (vis < 0.01) { wp = vec3(0.0, 5000.0, 0.0); }
	v_a = vis;
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// крапля-лінза: небо внизу, темна земля вгорі, яскравий обідок і відблиск
	float inv = smoothstep(-0.5, 0.6, p.y);
	vec3 c = mix(low_c, sky_c * 1.15, inv);
	c += sky_c * 0.8 * smoothstep(0.62, 0.92, r) * smoothstep(-0.2, 0.9, p.y);
	float tw = 0.6 + 0.4 * sin(env_clock.x * 3.0 + v_h * 90.0);
	c += vec3(1.6, 1.7, 1.8) * glint * (1.0 - smoothstep(0.0, 0.26, length(p - vec2(-0.32, -0.42)))) * tw;
	ALBEDO = c;
	ALPHA = (1.0 - smoothstep(0.82, 1.0, r)) * v_a * 0.92;
}
