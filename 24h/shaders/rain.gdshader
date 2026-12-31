shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform, ambient_light_disabled;
// Дощ і сніг: зерна живуть у коробці навколо камери, рух рахує лише відеокарта. Зерно = початок координат примірника (0..1).
uniform vec3 box = vec3(16.0, 11.0, 16.0);
uniform float clock = 0.0;             // час, який веде гра (сповільнюється разом з нею)
uniform vec3 vel = vec3(0.6, -8.5, 0.3);
uniform float amount = 0.5;            // 0..1 частка видимих
uniform float snow = 0.0;              // 0 смужки, 1 лапатий сніг
uniform vec3 color = vec3(0.72, 0.76, 0.80);
uniform float alpha = 0.34;
uniform float streak = 0.42;
uniform float near_r = 0.0;            // у приміщенні: ближче за це дощу нема
uniform vec3 hold_pos = vec3(0.0, -999.0, 0.0);
uniform float hold_r = 0.0;            // куля завмерлих крапель
uniform vec4 dry_min[8];
uniform vec4 dry_max[8];
uniform int dry_n = 0;
varying float v_a;

void vertex() {
	vec3 seed = MODEL_MATRIX[3].xyz;
	float h = fract(seed.x * 37.7 + seed.z * 91.3);
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 v = vel * (0.85 + 0.3 * h);
	vec3 p = seed * box + v * clock;
	vec3 ax;
	if (snow > 0.5) {
		p.x += sin(clock * (0.7 + h) + h * 40.0) * 0.35;
		p.z += cos(clock * (0.6 + h * 0.8) + h * 70.0) * 0.35;
	}
	vec3 q = mod(p - cam + box * 0.5, box) - box * 0.5 + cam;
	float dist = distance(q, cam);
	float vis = step(fract(seed.y * 53.1 + h * 7.0), amount);
	vis *= smoothstep(0.7, 1.6, dist) * (1.0 - smoothstep(box.x * 0.36, box.x * 0.5, dist));
	vis *= step(near_r, dist);
	for (int i = 0; i < dry_n; i++) {
		vec3 a = step(dry_min[i].xyz, q) * step(q, dry_max[i].xyz + vec3(0.1, 0.4, 0.1));
		vis *= 1.0 - a.x * a.y * a.z;
	}
	if (hold_r > 0.01) { vis *= smoothstep(hold_r * 0.95, hold_r * 1.1, distance(q, hold_pos)); }
	vec3 to = normalize(cam - q);
	vec3 wp;
	if (snow > 0.5) {
		vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), to));
		vec3 u = cross(to, r);
		float sz = (0.007 + 0.011 * h) * step(0.001, vis);
		wp = q + (r * VERTEX.x + u * VERTEX.y) * 2.0 * sz;
		v_a = vis * 0.85;
	} else {
		ax = normalize(v);
		vec3 r = normalize(cross(ax, to));
		float wdt = max(0.0022, dist * 0.00085) * step(0.001, vis);
		wp = q + r * VERTEX.x * 2.0 * wdt + ax * VERTEX.y * streak * (0.6 + 0.7 * h);
		v_a = vis * alpha * mix(1.0, 0.55, smoothstep(2.0, 8.0, dist));
	}
	if (vis < 0.001) { wp = cam - to * 0.0 + vec3(0.0, 5000.0, 0.0); }
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	ALBEDO = color;
	float a;
	if (snow > 0.5) {
		float r = length(UV * 2.0 - 1.0);
		a = 1.0 - smoothstep(0.35, 1.0, r);
	} else {
		a = (1.0 - abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.25, UV.y) * smoothstep(1.0, 0.75, UV.y);
	}
	ALPHA = a * v_a;
}
