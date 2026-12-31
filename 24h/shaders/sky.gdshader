shader_type sky;
// Небо «Чорнотропу»: знімок похмурого неба (HDRI) як основа, два рухомі шари хмар, горобинова буря, що тягне все вгору.
// env_clock: x — час хмар, y — підйом бурі, z — спалах 0..1, w — азимут спалаху. Глобальний, щоб рух хмар не змушував перераховувати відбиття.
uniform sampler2D t_pano : filter_linear, repeat_enable, hint_default_white;
uniform sampler2D t_cloud : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 zenith = vec3(0.30, 0.34, 0.38);
uniform vec3 horizon = vec3(0.52, 0.54, 0.54);
uniform vec3 fog_col = vec3(0.45, 0.47, 0.48);
uniform vec3 ground = vec3(0.10, 0.10, 0.09);
uniform vec3 sun_col = vec3(1.0, 0.9, 0.78);
uniform vec3 sun_dir = vec3(0.4, 0.4, 0.4);
uniform float sun_glow = 0.6;
uniform float moon = 0.0;
uniform float pano_mix = 0.7;
uniform float pano_rot = 0.0;
uniform float cloud_dark = 0.55;
uniform float cloud_cover = 0.5;
uniform float haze = 9.0;
uniform float energy = 1.0;
uniform vec3 storm_low = vec3(1.10, 0.305, 0.085);
uniform vec3 storm_high = vec3(0.066, 0.040, 0.047);
uniform vec3 storm_from = vec3(-0.75, 0.0, 0.66);
global uniform float storm_amount;
global uniform vec4 env_clock;

vec3 calm(vec3 d, bool cube) {
	float el = max(d.y, 0.0);
	vec3 col = mix(horizon, zenith, pow(el, 0.42));
	vec2 pu = vec2(atan(d.x, -d.z) / TAU + 0.5 + pano_rot, acos(clamp(d.y, -1.0, 1.0)) / PI);
	vec3 pano = textureLod(t_pano, pu, 0.0).rgb;
	float pl = dot(pano, vec3(0.3, 0.55, 0.15));
	col *= mix(1.0, clamp(pl * 1.25 + 0.12, 0.35, 2.2), pano_mix);
	float sd = max(dot(d, sun_dir), 0.0);
	float dens = 0.0;
	float thin = 0.5;
	if (!cube && el > 0.004) {
		vec2 p = d.xz / (el + 0.16);
		vec2 w = vec2(0.82, 0.35) * env_clock.x;
		float a = textureLod(t_cloud, p * 0.085 + w * 0.0021, 0.0).r;
		float b = textureLod(t_cloud, p * 0.21 + w * 0.0046 + a * 0.10, 0.0).g;
		float c = textureLod(t_cloud, p * vec2(0.62, 0.55) + w * 0.0088 + b * 0.12, 0.0).a;
		float n = a * 0.52 + b * 0.34 + c * 0.14;
		// світло з боку сонця: різниця густоти
		float a2 = textureLod(t_cloud, (p + sun_dir.xz * 0.35) * 0.085 + w * 0.0021, 0.0).r;
		dens = smoothstep(0.62 - cloud_cover * 0.32, 0.86 - cloud_cover * 0.24, n);
		thin = clamp(0.5 + (a - a2) * 2.6 + (b - 0.5) * 0.5, 0.0, 1.3);
		vec3 cl = col * mix(1.0 - cloud_dark, 1.18, thin);
		cl *= mix(vec3(0.92, 0.97, 1.05), vec3(1.05, 1.0, 0.93), thin);
		col = mix(col * 1.05, cl, dens * smoothstep(0.0, 0.10, el));
	}
	float open = mix(1.0, 0.35 + 0.65 * thin, dens);
	if (moon > 0.0 && !cube) {
		float disc = smoothstep(0.99988, 0.99993, sd);
		col += sun_col * disc * moon * 4.5 * pow(1.0 - dens * 0.97, 2.0);
	}
	col += sun_col * sun_glow * (pow(sd, 6.0) * 0.16 + pow(sd, 40.0) * 0.30 + pow(sd, 400.0) * 0.55) * open;
	// тепла смуга при землі з боку сонця
	float sh = max(dot(normalize(d.xz + 0.0001), normalize(sun_dir.xz)), 0.0);
	col += sun_col * sun_col * sun_glow * pow(sh, 3.0) * exp(-el * 5.5) * 0.34;
	return col;
}

vec3 stormy(vec3 d, float s, bool cube) {
	float el = clamp(d.y, 0.0, 1.0);
	float m = asin(el) / 1.5708;
	float side = dot(normalize(d.xz + 0.0001), normalize(storm_from.xz)) * 0.5 + 0.5;  // звідки суне фронт
	float low = pow(1.0 - m, 7.5);
	vec3 col = mix(storm_high * 1.3, storm_low * 0.62, low * (0.55 + 0.45 * side));
	if (!cube) {
		float a = atan(d.z, d.x) / TAU;
		float up = -log(1.03 - m) * 0.62;
		float tw = up * 0.15 + env_clock.y * 0.012;
		// стовпи хмар тягнуться вгору й закручуються до зеніту
		vec2 q = vec2((a + tw) * 3.0, up * 0.75 - env_clock.y * 0.11);
		float n1 = textureLod(t_cloud, q, 3.0).r;
		float n1l = textureLod(t_cloud, q + vec2(0.012, -0.030), 3.0).r;	// густота трохи нижче: звідти світить заграва
		vec2 q2 = vec2((a + tw * 1.25) * 6.0 + n1 * 0.22, up * 2.1 - env_clock.y * 0.23 + n1 * 0.20);
		float n2 = textureLod(t_cloud, q2, 1.6 + m).g;
		float n2l = textureLod(t_cloud, q2 + vec2(0.015, -0.028), 1.6 + m).g;
		vec2 q3 = vec2((a + tw * 1.1) * 12.0 + n1 * 0.3, up * 3.4 - env_clock.y * 0.31);
		float n3 = textureLod(t_cloud, q3, 1.4 + m).a;
		float n = n1 * 0.48 + n2 * 0.36 + n3 * 0.16;
		float body = smoothstep(0.34, 0.60, n);
		float shade = clamp(0.42 + (n1 - n1l) * 3.4 + (n2 - n2l) * 2.4, 0.0, 1.0);	// підсвічене черево хмари
		vec3 gap = mix(storm_high * 1.7, storm_low * 1.0, low);
		vec3 cl_d = mix(storm_high * 0.26, storm_low * vec3(0.10, 0.07, 0.12), low);
		vec3 cl_l = mix(storm_high * 1.75, storm_low * vec3(0.52, 0.40, 0.45), pow(1.0 - m, 3.6));
		col = mix(gap, mix(cl_d, cl_l, shade * shade), body * 0.94);
		// прожилки світла в хмарах
		float vein = textureLod(t_cloud, vec2((a + tw) * 4.0 + n2 * 0.10, up * 0.8 - env_clock.y * 0.16 + n1 * 0.12), 0.7).b;
		float beat = 0.55 + 0.45 * sin(env_clock.x * 2.1 + n1 * 22.0);
		col += vec3(1.9, 0.50, 0.16) * pow(vein, 3.0) * beat * smoothstep(0.45, 1.0, s) * smoothstep(0.42, 0.62, n1) * (0.18 + 0.7 * low);
		// спалах усередині хмар
		if (env_clock.z > 0.002) {
			vec3 fd = vec3(cos(env_clock.w), 0.42, sin(env_clock.w));
			float f = pow(max(dot(d, normalize(fd)), 0.0), 5.0);
			col += vec3(1.7, 1.15, 1.05) * env_clock.z * (f * 0.95 + 0.06) * (0.25 + 1.1 * shade);
		}
	}
	// смуга жару над землею
	col += storm_low * exp(-m * 15.0) * (0.35 + 0.65 * side) * 0.55;
	return col;
}

void sky() {
	vec3 d = EYEDIR;
	float s = storm_amount;
	vec2 dh = normalize(d.xz + 0.0001);
	vec3 hz = fog_col;
	float k = 0.0;
	if (s > 0.001) {	// фронт: спершу заграва при землі з одного боку, далі накриває все небо
		float side = dot(dh, normalize(storm_from.xz)) * 0.5 + 0.5;
		float front = s * 1.75 - (1.0 - side) * 0.62 - clamp(d.y, 0.0, 1.0) * 0.55 * (1.0 - s);
		k = smoothstep(0.02, 0.62, front);
		hz = mix(fog_col * mix(1.0, 0.6, s), mix(vec3(0.30, 0.160, 0.092), storm_low * 0.40, side * side), k * 0.9);
	}
	vec3 col = vec3(0.0);
	if (k < 0.998) { col = calm(d, AT_CUBEMAP_PASS) * mix(vec3(1.0), vec3(0.50, 0.42, 0.44), smoothstep(0.0, 0.7, s)); }
	if (k > 0.002) { col = mix(col, stormy(d, s, AT_CUBEMAP_PASS), k); }
	float sh = max(dot(dh, normalize(sun_dir.xz)), 0.0);
	hz += sun_col * sun_col * sun_glow * pow(sh, 3.0) * 0.20 * (1.0 - s);
	col = mix(col, hz, exp(-max(d.y, 0.0) * haze) * 0.92);
	if (d.y < 0.0) { col = mix(hz, ground * hz * 2.0, smoothstep(0.0, -0.35, d.y)); }
	COLOR = max(col, vec3(0.0)) * energy;
}
