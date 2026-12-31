shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Картки гілок: тонкі прутики й хвоя, вирізані за альфою.
#include "res://shaders/foliage_wind.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 tex_size = vec2(2048.0, 1024.0);
uniform vec3 tint : source_color = vec3(1.0);
uniform float cut = 0.42;
varying vec4 d;
varying float rnd;
void vertex() {
	d = CUSTOM0;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rnd = fract(root.x * 0.37 + root.z * 0.73);
	vec3 o = sway(w, root, d.g * 1.1, d.a, TIME);
	VERTEX += transpose(mat3(MODEL_MATRIX)) * o / max(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), 0.01);
}
void fragment() {
	vec4 c = texture(tex, UV);
	// далекі рівні деталей вицвічують альфу тонких прутиків — повертаємо покриття
	vec2 q = UV * tex_size; vec2 dx = dFdx(q); vec2 dy = dFdy(q);
	float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = c.a * (1.0 + lod * 0.10);
	ALPHA_SCISSOR_THRESHOLD = hash_cut(q, lod, cut);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;      // нормалі «кулі» крони, а не картки
	vec3 col = c.rgb * tint * (0.82 + 0.36 * rnd);
	col *= mix(1.0, 0.72, wetness);
	float sn = smoothstep(0.3, 1.0, snow_amount) * smoothstep(0.0, 0.8, NORMAL.y * 0.4 + 0.45 + d.r * 0.3);
	col = mix(col, vec3(0.70, 0.74, 0.78), sn * 0.55);
	ALBEDO = col * d.r;
	ROUGHNESS = 0.9;
	AO = d.r;
	AO_LIGHT_AFFECT = 0.5;
}
