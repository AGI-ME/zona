shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Трава, очерет, папороть, кущі: пучок із трьох карток. INSTANCE_CUSTOM: x клітинка 0..7, y випадок, z ширина, w висота (м).
#include "res://shaders/foliage_wind.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 eye = vec3(0.0);
uniform float far_d = 40.0;
uniform float cut = 0.40;
uniform vec4 shot_eye = vec4(0.0); // xz камери, радіус, півширина
uniform vec4 shot_ends = vec4(0.0);
uniform vec4 disturbance = vec4(0.0);
float shot_distance(vec2 p, vec2 target) {
	vec2 v = target - shot_eye.xy;
	return length(p - v * clamp(dot(p, v) / max(dot(v, v), 0.001), 0.0, 1.0));
}
varying float hh;
varying float rnd;
varying float fade;
varying float ux;
varying float tone;
varying float stir;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	hh = UV2.x;
	rnd = INSTANCE_CUSTOM.y;
	tone = clamp(0.5 + 0.30 * sin(root.x * 0.31 + sin(root.z * 0.23) * 1.7) + 0.30 * sin(root.z * 0.37 + root.x * 0.17) + (rnd - 0.5) * 0.5, 0.0, 1.0);   // плями: солома, бура, сіра
	VERTEX *= vec3(INSTANCE_CUSTOM.z, INSTANCE_CUSTOM.w, INSTANCE_CUSTOM.z);
	float dist = distance(eye.xz, root.xz);
	float lim = far_d * (0.72 + 0.28 * fract(rnd * 7.31));
	fade = 1.0 - smoothstep(lim * 0.86, lim, dist);
	if (shot_eye.z > 0.0) {
		vec2 p = root.xz - shot_eye.xy;
		float d = min(shot_distance(p, shot_ends.xy), shot_distance(p, shot_ends.zw));
		float pad = 0.55 * INSTANCE_CUSTOM.z * length(MODEL_MATRIX[0].xyz);
		fade *= smoothstep(pad, pad + 0.5, min(length(p) - shot_eye.z, d - shot_eye.w));
	}
	float hgt = INSTANCE_CUSTOM.w;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 o = sway(w, root, hh * hh * (0.14 * hgt + 0.05), rnd, TIME * 1.25);
	stir = 0.0;
	if (disturbance.w > 0.0 && INSTANCE_CUSTOM.x == 3.0 && hh > 0.0) {
		vec2 delta = root.xz - disturbance.xz;
		float d2 = dot(delta, delta);
		if (d2 < 6.25) {
			float bend = disturbance.w * (1.0 - smoothstep(0.3, 6.25, d2));
			o.xz += delta * inversesqrt(max(0.01, d2)) * bend * (1.05 + 0.38 * sin(TIME * 13.0 + rnd * 6.28));
			o.y -= 0.55 * bend;
			stir = bend * hh * (0.75 + 0.25 * sin(TIME * 13.0 + rnd * 6.28));   // зігнуте листя показує світлий виворіт
		}
	}
	// трава розступається під ногами
	vec2 away = w.xz - eye.xz; float r = length(away);
	o.xz += away / max(r, 0.05) * smoothstep(0.75, 0.1, r) * hh * 0.35 * step(hgt, 1.4);
	VERTEX += transpose(mat3(MODEL_MATRIX)) * o / max(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), 0.01);
	if (fade <= 0.0) VERTEX = vec3(0.0, -40.0, 0.0);
	float c = INSTANCE_CUSTOM.x;
	vec2 u = vec2(rnd > 0.5 ? UV.x : 1.0 - UV.x, UV.y);
	ux = UV.x * 2.0 - 1.0;
	u = mix(vec2(0.006), vec2(0.994, 0.998), u);
	UV = (vec2(mod(c, 4.0), floor(c / 4.0)) + u) / vec2(4.0, 2.0);
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.75));
}
void fragment() {
	vec4 c = texture(tex, UV);
	vec2 q = UV * vec2(2048.0, 1024.0); vec2 dx = dFdx(q); vec2 dy = dFdy(q);
	float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = c.a * (1.0 + lod * 0.22) * fade;
	// низ пучка округлий і рваний, щоб не було прямого зрізу об землю
	ALPHA *= step(0.17 * ux * ux + 0.022 * sin(ux * 37.0 + rnd * 9.0), hh);
	ALPHA_SCISSOR_THRESHOLD = hash_cut(q, lod * 0.8, cut);
	// У просторі камери вимірюємо відстань до самої стеблини, а не до кореня.
	float dist_sq = dot(VERTEX, VERTEX);
	if (!IN_SHADOW_PASS && dist_sq < 0.9 * 0.9) {
		float coverage = smoothstep(0.45, 0.9, sqrt(dist_sq));
		float noise = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
		if (noise >= coverage) discard;
	}
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 col = c.rgb * (0.70 + 0.45 * rnd);
	col = mix(col, col * vec3(0.92, 1.02, 0.80), fract(rnd * 13.7) * 0.5);
	float lum = dot(col, vec3(0.35, 0.50, 0.15));
	col = mix(col, lum * mix(vec3(1.02, 0.96, 0.84), vec3(1.12, 0.92, 0.68), fract(rnd * 5.3)), 0.28 + 0.42 * tone) * mix(1.06, 0.74, tone);
	col *= mix(1.0, 0.68, wetness);
	float foot = smoothstep(0.0, 0.45, hh);
	col = mix(col, vec3(0.74, 0.78, 0.82), smoothstep(0.25, 1.0, snow_amount) * smoothstep(0.25, 0.9, hh) * 0.6);
	col = mix(col, vec3(lum) * vec3(2.5, 2.4, 2.0), min(stir, 1.0) * 0.75);
	ALBEDO = col * mix(0.45, 1.0, foot);
	AO = mix(0.45, 1.0, foot);
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = 0.95;
}
