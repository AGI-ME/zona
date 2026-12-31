shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, ambient_light_disabled;
// Бризки на землі: кожен примірник раз на цикл обирає нове місце навколо гравця.
uniform float clock = 0.0;
uniform float amount = 0.5;
uniform float ground_y = 0.0;
uniform float half_w = 7.0;
uniform float near_r = 0.0;
uniform vec3 color = vec3(0.70, 0.74, 0.78);
uniform vec3 hold_pos = vec3(0.0, -999.0, 0.0);
uniform float hold_r = 0.0;
uniform vec4 dry_min[8];
uniform vec4 dry_max[8];
uniform int dry_n = 0;
varying float v_a;
varying float v_f;
varying flat float v_up;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

void vertex() {
	vec3 seed = MODEL_MATRIX[3].xyz;
	float t = clock * (2.6 + seed.y) + seed.x * 17.0;
	float k = floor(t);
	float f = fract(t);
	vec3 cam = CAMERA_POSITION_WORLD;
	vec2 cell = floor(cam.xz / 2.0) * 2.0;
	vec2 rnd = vec2(hash(vec2(k, seed.x * 511.0)), hash(vec2(seed.z * 731.0, k + 3.0)));
	vec3 q = vec3(cell.x + (rnd.x * 2.0 - 1.0) * half_w, ground_y + 0.012, cell.y + (rnd.y * 2.0 - 1.0) * half_w);
	float vis = step(fract(seed.z * 13.7), amount) * step(near_r, distance(q.xz, cam.xz));
	for (int i = 0; i < dry_n; i++) {
		vec3 a = step(dry_min[i].xyz, q) * step(q, dry_max[i].xyz);
		vis *= 1.0 - a.x * a.y * a.z;
	}
	if (hold_r > 0.01) { vis *= step(hold_r, distance(q.xz, hold_pos.xz)); }
	v_up = step(0.45, fract(seed.x * 7.3));
	float dist = distance(q, cam);
	vec3 wp;
	if (v_up > 0.5) {	// вінчик крапель, що підстрибнули
		vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), cam - q));
		wp = q + r * VERTEX.x * mix(0.03, 0.09, f) + vec3(0.0, 1.0, 0.0) * (VERTEX.y + 0.5) * 0.07 * sin(f * 3.1416);
	} else {
		wp = q + vec3(VERTEX.x, 0.0, VERTEX.y) * mix(0.015, 0.11, f);
	}
	if (vis < 0.5) { wp = vec3(0.0, 5000.0, 0.0); }
	v_f = f;
	v_a = (1.0 - f) * (1.0 - smoothstep(half_w * 0.6, half_w, dist)) * smoothstep(0.8, 1.6, dist);
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a;
	if (v_up > 0.5) {
		vec2 g = fract(UV * vec2(5.0, 3.0) + vec2(0.0, floor(UV.x * 5.0) * 0.37)) - 0.5;
		a = (1.0 - smoothstep(0.12, 0.34, length(g))) * (1.0 - smoothstep(0.5, 1.0, r)) * 0.8;
	} else {
		a = smoothstep(0.62, 0.82, r) * (1.0 - smoothstep(0.86, 1.0, r)) * 0.28;
	}
	ALBEDO = color;
	ALPHA = a * v_a;
}
