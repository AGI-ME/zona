shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;
// Болотна вода: непрозора чорна торф'яна гладінь із ряскою й листям (без прозорості — дешево).
// На мілкому за шумом відступає й відкриває дно (swamp_shore.gdshaderinc).
global uniform float wind_strength;
global uniform float snow_amount;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray alb : source_color, filter_linear_mipmap, repeat_enable;
uniform float rain = 0.35;
uniform float pud_rough = 0.16;
#include "res://shaders/swamp_shore.gdshaderinc"
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float s = shore_s(wp.xz, textureLod(map_h, (wp.xz + 130.5) / 261.0, 0.0).r);
	if (s > 0.0) discard;
	vec3 col; vec2 nn; float ice;
	float cover = swamp_water(wp.xz, length(VERTEX), -s, wind_strength, snow_amount, col, nn, ice);
	vec3 n = normalize(vec3(nn.x, 1.0, nn.y));
	vec3 ray = reflect(mat3(INV_VIEW_MATRIX) * (-VIEW), n);
	RADIANCE = swamp_reflection(wp.xz, ray, max(cover, ice));
	NORMAL = mat3(VIEW_MATRIX) * n;
	ALBEDO = col;
	ROUGHNESS = mix(mix(pud_rough, 0.40, smoothstep(-0.03, 0.0, s)), 0.55, max(cover, ice * 0.5));
	SPECULAR = 0.42;
}
// Сонце за серпанком: широка тьмяна доріжка. Ліхтар, постріл і вогонь лишаються різкими.
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * nl / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float a = LIGHT_IS_DIRECTIONAL ? max(ROUGHNESS, 0.46) : max(ROUGHNESS, 0.14);
	a *= a;
	float dn = nh * nh * (a * a - 1.0) + 1.0;
	float fr = 0.034 + 0.6 * pow(1.0 - clamp(dot(VIEW, h), 0.0, 1.0), 5.0);
	float sp = a * a / (PI * dn * dn) * fr;
	sp = LIGHT_IS_DIRECTIONAL ? 0.16 * sp / (sp + 0.16) : min(sp, 6.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * nl * SPECULAR_AMOUNT * sp;
}
