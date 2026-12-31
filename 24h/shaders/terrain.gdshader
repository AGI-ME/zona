shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx;
// Земля: 5 шарів у масиві (0 асфальт, 1 багнюка, 2 листя, 3 мох/трава, 4 чорна земля),
// у пікселі змішуються два найважчі. Вибірок: 3 карти + 2 колір + 2 нормаль + (калюжі) 1.
global uniform float wetness;
global uniform float snow_amount;
global uniform float wind_strength;
uniform sampler2D map_w : filter_linear_mipmap, repeat_disable;
uniform sampler2D map_m : filter_linear_mipmap, repeat_disable;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nrm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 0.42;          // повторів на метр
uniform float rain = 0.35;          // кільця на калюжах
uniform sampler2D attic_dry : hint_default_black, filter_linear, repeat_disable;
uniform float pud_rough = 0.15;     // Forward+ ставить менше: там калюжа віддзеркалює будинки (SSR)
#include "res://shaders/swamp_shore.gdshaderinc"
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}
// кільця від крапель: клітинки, кожна зі своєю фазою
vec2 ripple(vec2 p, float t) {
	vec2 o = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 q = p * (2.7 + float(k) * 1.3) + float(k) * 17.3;
		vec2 c = floor(q);
		vec2 f = q - c - 0.5;
		vec2 h = fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453);
		float ph = fract(t * (0.75 + 0.4 * h.y) + h.x);
		vec2 d = f - (h - 0.5) * 0.45;
		float r = length(d);
		float w = sin((r - ph * 0.42) * 62.0) * smoothstep(0.07, 0.0, abs(r - ph * 0.42)) * (1.0 - ph);
		o += d / max(r, 0.02) * w * step(h.y, rain);
	}
	return o;
}
void fragment() {
	vec2 muv = wp.xz / 260.0 + 0.5;
	vec4 w4 = texture(map_w, muv);
	vec3 m = texture(map_m, muv).rgb;             // калюжі, затінення, пляма
	vec4 nz = texture(noise_t, wp.xz * 0.117);
	float w0 = w4.r + (nz.a - 0.5) * 0.35 * step(0.02, w4.r);
	float w1 = w4.g;
	float w2 = w4.b + (nz.g - 0.5) * 0.5 * step(0.04, w4.b);
	float w3 = w4.a + (nz.a - 0.5) * 0.4 * step(0.04, w4.a);
	float w5 = max(1.0 - w4.r - w4.g - w4.b - w4.a, 0.0);
	// два найважчі шари без масивів: індексовані масиви на вбудованій графіці дорогі
	float a = 0.0; float b = 1.0; float wa = w0; float wb = w1;
	if (w1 > w0) { a = 1.0; b = 0.0; wa = w1; wb = w0; }
	if (w2 > wa) { b = a; wb = wa; a = 2.0; wa = w2; } else if (w2 > wb) { b = 2.0; wb = w2; }
	if (w3 > wa) { b = a; wb = wa; a = 3.0; wa = w3; } else if (w3 > wb) { b = 3.0; wb = w3; }
	if (w5 > wa) { b = a; wb = wa; a = 4.0; wa = w5; } else if (w5 > wb) { b = 4.0; wb = w5; }
	vec2 uv = wp.xz * tile;
	vec4 ca = texture(alb, vec3(uv, a));
	vec3 na = texture(nrm, vec3(uv, a)).xyz;
	vec4 cb = ca; vec3 nb = na;
	if (wb > 0.03) {              // другий шар лише там, де він є
		cb = texture(alb, vec3(uv, b));
		nb = texture(nrm, vec3(uv, b)).xyz;
	}
	float ha = ca.a * 0.55 + wa;
	float hb = cb.a * 0.55 + wb;
	float k = clamp(0.5 + (hb - ha) * 5.0, 0.0, 1.0) * step(0.03, wb);
	vec3 col = mix(ca.rgb, cb.rgb, k);
	vec3 nr = mix(na, nb, k);
	float h = mix(ca.a, cb.a, k);
	float asph = mix(a == 0.0 ? 1.0 : 0.0, b == 0.0 ? 1.0 : 0.0, k);
	float leaf = mix(a == 2.0 ? 1.0 : 0.0, b == 2.0 ? 1.0 : 0.0, k);
	float mud = mix(a == 1.0 ? 1.0 : 0.0, b == 1.0 ? 1.0 : 0.0, k);
	// великі плями ховають повтор
	float big = (m.b - 0.5) * 0.7 + (nz.r - 0.5) * 0.8;
	col *= 1.0 + big * 0.75;
	col = mix(col, col * vec3(1.10, 1.0, 0.82), clamp(nz.g * 1.6 - 0.55, 0.0, 1.0) * 0.6);
	// вода: рівень росте з вологістю й заповнює низини висоти
	float lvl = m.r * (0.35 + 0.95 * wetness) + (nz.g - 0.5) * 0.35 - 0.16;
	float has = step(0.05, m.r);
	float pud = smoothstep(0.0, 0.10, lvl - h * 0.42) * has;
	float damp = clamp(wetness * (0.55 + 0.45 * mud + 0.25 * asph) + smoothstep(-0.35, 0.05, lvl - h * 0.42) * has * 0.6, 0.0, 1.0);
	// Площа. Під Горищем навіть у дощ немає калюж.
	if (abs(wp.x) < 48.0 && wp.z > 16.0 && wp.z < 72.0) {
		float wet = 1.0 - textureLod(attic_dry, (wp.xz + vec2(48.0, -16.0)) / vec2(96.0, 56.0), 0.0).r;
		pud *= wet;
		damp *= wet;
	}
	float rough = nr.z;
	col *= mix(1.0, 0.56 + 0.22 * leaf, damp);
	rough = mix(rough, rough * (0.50 + 0.22 * leaf + 0.30 * mud) - 0.04 * asph, damp * 0.9);
	rough = max(rough, 0.42 * mud);
	vec2 nn = (nr.xy * 2.0 - 1.0) * (1.05 - 0.35 * asph - 0.30 * mud);
	if (pud > 0.01) {
		vec2 rp = ripple(wp.xz, TIME) * smoothstep(16.0, 6.0, length(VERTEX)) * 0.16;
		vec2 wob = (textureLod(noise_t, wp.xz * 0.6 + TIME * vec2(0.03, 0.02), 1.0).ga - 0.5) * 0.035;
		float deep = smoothstep(0.02, 0.32, lvl - h * 0.42);
		col = mix(col, mix(col * 0.75, vec3(0.022, 0.019, 0.014), deep), pud);
		nn = mix(nn, rp + wob, pud);
		rough = mix(rough, pud_rough, pud);
	}
	// болото: торф із мохом і листям, а біля води — мокра твань і та сама гладінь, що й у води
	float bog = smoothstep(-51.0, -57.0, wp.x + nz.g * 6.0) * smoothstep(-24.0, -19.0, wp.z + nz.a * 3.0) * smoothstep(60.0, 54.0, wp.z + nz.a * 3.0);
	float sw = 0.0;
	if (bog > 0.01) {
		float s = shore_s(wp.xz, wp.y);
		vec4 nm = texture(noise_t, wp.xz * 0.37);
		vec4 cm = texture(alb, vec3(uv * 1.3, 3.0));
		vec4 cl = texture(alb, vec3(uv * 1.1, 2.0));
		// лише острівці й смуга вздовж води: город і двір лишаються як були
		float near = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 o = vec2(i < 2 ? 3.5 : -3.5, (i & 1) == 0 ? 3.0 : -3.0);
			near += smoothstep(-0.18, -0.32, textureLod(map_h, (wp.xz + o + 130.5) / 261.0, 0.0).r);
		}
		float up = smoothstep(0.03, 0.15, s) * bog * (1.0 - pud) * smoothstep(0.0, 1.0, near);
		col = mix(col, col * 1.55 + vec3(0.012, 0.010, 0.006), up);
		float mo = smoothstep(0.42, 0.60, nm.g * 0.55 + nz.g * 0.45 + cm.a * 0.12) * up;
		col = mix(col, cm.rgb * vec3(0.80, 0.88, 0.62), mo * 0.85);
		float lf = smoothstep(0.50, 0.60, nm.a * 0.5 + nz.a * 0.35 + cl.a * 0.22) * up * (1.0 - mo * 0.6);
		col = mix(col, cl.rgb * 0.82, lf * 0.9);
		rough = mix(rough, 0.86, max(mo, lf) * 0.8);
		// мокра смуга
		float wet = (1.0 - smoothstep(0.015, 0.10 + 0.06 * nm.r, s)) * bog;
		col = mix(col, col * 0.50 + vec3(0.010, 0.009, 0.004), wet);
		rough = mix(rough, 0.34 + 0.25 * h, wet * 0.85);
		float sc = smoothstep(0.50, 0.58, nm.a * 0.5 + texture(noise_t, wp.xz * 5.1).g * 0.5) * wet * smoothstep(0.09, 0.02, s);   // обсохла ряска
		col = mix(col, vec3(0.044, 0.050, 0.018), sc * 0.8);
		sw = (1.0 - smoothstep(-0.006, 0.004, s)) * bog;
		if (sw > 0.01) {
			vec3 wc; vec2 wnn; float ice;
			float cv = swamp_water(wp.xz, length(VERTEX), max(-s, 0.0), wind_strength, snow_amount, wc, wnn, ice);
			col = mix(col, wc, sw);
			nn = mix(nn, vec2(wnn.x, -wnn.y), sw);
			rough = mix(rough, mix(mix(pud_rough, 0.40, smoothstep(-0.03, 0.0, s)), 0.55, max(cv, ice * 0.5)), sw);
		}
	}
	// перший сніг: лягає на верхи, тане в калюжах і на мокрій багнюці
	float sn = 0.0;
	if (snow_amount > 0.001) {	// лежить великими кулісами, на краях проступає земля
		vec4 nw = texture(noise_t, wp.xz * 0.031);
		sn = snow_amount * 1.42 - (1.0 - h) * 0.34 - nw.r * 0.55 - nz.a * 0.22 - (1.0 - m.b) * 0.12 - pud * 1.2 - mud * 0.18 - (1.0 - m.g) * 0.5 - sw * 1.2;
		sn = smoothstep(-0.02, 0.42, sn);
		sn *= sn * (3.0 - 2.0 * sn);
	}
	col = mix(col, vec3(0.60, 0.64, 0.69) * (0.86 + 0.24 * nz.g), sn);
	rough = mix(rough, 0.75, sn);
	nn *= 1.0 - 0.6 * sn;
	float ao = m.g * mix(0.62 + 0.38 * h, 1.0, max(pud, sn));
	ao = mix(ao, 1.0, sw);
	vec3 n = normalize(mix(wn, vec3(0.0, 1.0, 0.0), sw) + vec3(nn.x, 0.0, -nn.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = col * mix(1.0, ao, 0.55);
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	SPECULAR = mix(0.35 + 0.15 * damp - 0.22 * mud, 0.5, pud);
	if (bog > 0.01) {      // мокрий берег віддзеркалює той самий ліс, а не голе небо
		vec4 rf = swamp_reflection(wp.xz, reflect(mat3(INV_VIEW_MATRIX) * (-VIEW), n), max(sn, 1.0 - max(max(sw, pud), damp)));
		RADIANCE = vec4(rf.rgb, rf.a * bog);
	}
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
}
