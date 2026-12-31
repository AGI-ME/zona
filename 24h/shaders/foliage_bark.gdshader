shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// Кора. CUSTOM0: R затінення, G гойдання, B висота 0..1, A фаза (0 — стовбур).
#include "res://shaders/foliage_wind.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform int kind = 0;       // 0 вільха, 1 береза, 2 сосна, 3 лежить на землі
varying vec4 d;
varying float up;
varying float wy;
varying float rnd;
void vertex() {
	d = CUSTOM0;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wy = w.y - root.y;
	rnd = fract(root.x * 0.37 + root.z * 0.73);
	vec3 o = sway(w, root, d.g * 1.1, d.a, TIME);
	VERTEX += transpose(mat3(MODEL_MATRIX)) * o / max(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), 0.01);
	vec3 t = normalize(cross(vec3(0.0, 1.0, 0.003), NORMAL) + vec3(0.0001));
	TANGENT = t;
	BINORMAL = cross(NORMAL, t);
	up = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
	UV.y = UV.y * (kind == 1 ? 0.55 : 0.8) + rnd * 3.0;
}
void fragment() {
	vec3 c = texture(tex, UV).rgb;
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	float branch = step(0.002, d.a);
	float rough = 0.92;
	if (kind == 1) {
		float base = (1.0 - smoothstep(0.15, 1.3 + rnd, wy + (lum - 0.4) * 1.2)) * (1.0 - branch);
		c = mix(c * 0.86, vec3(0.055, 0.048, 0.042) * (0.6 + lum), base);
		c = mix(c, vec3(0.115, 0.085, 0.072) * (0.55 + lum), branch * 0.93);
		rough = 0.7;
	} else if (kind == 2) {
		float o = max(smoothstep(0.32, 0.52, d.b + (lum - 0.2) * 0.35), branch * 0.6 * step(0.5, d.b));
		c = mix(c, vec3(0.42, 0.225, 0.115) * (0.45 + lum * 1.6), o * 0.85);
	} else if (kind == 3) {
		c = mix(c, vec3(0.085, 0.105, 0.035) * (0.5 + lum * 2.2), smoothstep(0.15, 0.75, up + (lum - 0.25) * 0.8) * 0.75);
	} else {
		c = mix(c, vec3(0.16, 0.18, 0.12) * (0.4 + lum * 2.0), smoothstep(0.9, 0.1, wy) * 0.45 * (1.0 - branch));
	}
	c *= mix(1.0, 0.62, wetness * (kind == 1 ? 0.35 : 0.8));
	float sn = smoothstep(0.35, 0.75, up + lum * 0.3) * smoothstep(0.25, 0.8, snow_amount);
	c = mix(c, vec3(0.74, 0.78, 0.82), sn);
	ALBEDO = c * mix(0.75, 1.0, d.r);
	NORMAL_MAP = texture(tex_n, UV).rgb;
	NORMAL_MAP_DEPTH = 1.1 * (1.0 - 0.7 * branch);
	ROUGHNESS = mix(rough, 0.55, wetness * 0.7);
	SPECULAR = 0.3;
	AO = d.r;
	AO_LIGHT_AFFECT = 0.4;
}
