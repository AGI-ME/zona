shader_type spatial;
// Невпадь: завмерла крапля завбільшки з кулак. Усередині — догори дном увесь світ довкола (копія екрана,
// як у справжній скляній кулі) і власний дощ, що повільно йде вгору. Стиснута — вкривається памороззю й світиться.
render_mode cull_back;
uniform sampler2D scr : hint_screen_texture, repeat_disable, filter_linear;
uniform float squeeze = 0.0;
uniform float grow = 1.0;
uniform float radius = 0.036;
uniform float clk = 0.0;
uniform float fov = 0.0;
uniform float zclip = 1.0;
varying flat float v_r;     // радіус кульки в частках висоти екрана

void vertex() {
	float t = TIME;
	vec3 p = VERTEX;
	// повільне дрижання поверхні
	float w = sin(p.y * 70.0 + t * 1.7) * 0.012 + sin(p.x * 62.0 - t * 1.3) * 0.010 + sin(p.z * 80.0 + t * 2.1) * 0.008;
	w += squeeze * (sin(p.y * 160.0 - t * 23.0) * 0.022 + sin((p.x + p.z) * 130.0 + t * 19.0) * 0.016);
	p *= 1.0 + w;
	// ледь витягнута вгору
	p.y *= 1.0 + 0.10 * smoothstep(0.0, 0.04, p.y) - 0.05 * squeeze;
	VERTEX = p * grow * (1.0 - 0.16 * squeeze);
	if (fov > 0.0) {
		float f = 1.0 / tan(radians(fov) * 0.5);
		float asp = abs(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0]);
		PROJECTION_MATRIX[1][1] = sign(PROJECTION_MATRIX[1][1]) * f;
		PROJECTION_MATRIX[0][0] = f / asp;
		Z_CLIP_SCALE = zclip;
	}
	float cz = max(-(MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).z, 0.05);
	v_r = radius * grow * abs(PROJECTION_MATRIX[1][1]) * 0.5 / cz;
}

float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}
vec2 mir(vec2 u) { return clamp(1.0 - abs(1.0 - mod(u, 2.0)), 0.003, 0.997); }

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float nv = clamp(dot(n, v), 0.0, 1.0);
	vec3 side = n - v * nv;                    // напрям від середини диска до краю
	float r = clamp(length(side), 0.0, 1.0);
	vec2 dir = vec2(-side.x, side.y);          // SCREEN_UV росте вниз
	float asp = VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
	float k = v_r * (3.1 + 3.4 * r * r * r * r);
	vec2 to = vec2(dir.x * asp, dir.y) * k;
	vec3 ref;
	ref.r = textureLod(scr, mir(SCREEN_UV + to * 0.965), 0.0).r;
	ref.g = textureLod(scr, mir(SCREEN_UV + to), 0.0).g;
	ref.b = textureLod(scr, mir(SCREEN_UV + to * 1.04), 0.0).b;
	float lum = dot(ref, vec3(0.3, 0.55, 0.15));
	ref = mix(ref, vec3(lum) * vec3(0.78, 1.0, 1.10), 0.35) * vec3(0.86, 1.02, 1.08) * 1.25;
	ref *= mix(0.16, 1.0, smoothstep(0.02, 0.42, nv));                       // темний обідок
	ref += vec3(0.30, 0.42, 0.46) * smoothstep(0.82, 0.93, r) * smoothstep(1.0, 0.95, r) * (0.12 + 0.70 * max(-side.y, 0.0));
	// дощ усередині: три шари крапель, що йдуть угору
	vec3 rain = vec3(0.0);
	float shade = 1.0;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		vec2 q = side.xy * (1.0 + 0.45 * fi) * vec2(3.6, 2.3);
		q.x += fi * 3.7;
		q.y -= clk * (0.30 + 0.13 * fi);
		q.y += h1(vec2(floor(q.x), fi)) * 5.0;
		vec2 id = floor(q);
		vec2 f = fract(q) - 0.5;
		float hh = h1(id + fi * 17.0);
		f -= (vec2(h1(id + 3.1), h1(id + 7.7)) - 0.5) * 0.5;
		float sz = (0.10 + 0.13 * hh) * step(0.42, h1(id + 9.3));
		float d = length(f * vec2(1.0, 0.72)) / max(sz, 0.001);
		float a = smoothstep(1.0, 0.75, d) * (1.0 - 0.25 * fi) * smoothstep(0.96, 0.75, r);
		shade *= 1.0 - 0.55 * a * smoothstep(0.35, 0.95, d);
		rain += vec3(0.62, 0.86, 0.95) * a * (smoothstep(0.55, 0.0, length(f / max(sz, 0.001) - vec2(-0.25, 0.42))) * 1.1 + smoothstep(0.1, -0.9, f.y / max(sz, 0.001)) * 0.35);
	}
	float glow = 0.05 + 0.30 * squeeze;
	vec3 em = ref * shade + rain * (0.16 + 0.55 * lum + 0.75 * squeeze);
	em += vec3(0.30, 0.62, 0.72) * glow * (0.25 + 0.75 * nv * nv);
	// паморозь від країв, коли п'є тепло
	float fz = vn(side.xy * 7.0 + 3.0) * 0.6 + vn(side.xy * 17.0) * 0.4;
	float vein = smoothstep(0.80, 0.98, 1.0 - abs(2.0 * vn(side.yx * 11.0 + fz * 2.0) - 1.0));
	float frost = smoothstep(1.15 - 0.62 * squeeze, 1.35 - 0.62 * squeeze, r + fz * 0.45) * (0.45 + 0.55 * vein) * step(0.02, squeeze);
	em = mix(em, vec3(0.62, 0.74, 0.80) * (0.18 + 0.7 * lum + 0.35 * squeeze), frost * 0.8);
	ALBEDO = vec3(0.10) * frost;
	EMISSION = em;
	METALLIC = 0.0;
	ROUGHNESS = mix(0.05, 0.5, frost);
	SPECULAR = 0.42;
}
