shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, vertex_lighting, shadows_disabled;
// Дальні дерева: одна картка, повернута до ока навколо вертикалі. INSTANCE_CUSTOM: x клітинка 0..23, y випадок, z дзеркало.
#include "res://shaders/foliage_wind.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 eye = vec3(0.0);
uniform float near_d = 34.0;            // ближче малюється справжнє дерево
uniform float cut = 0.40;
varying float fade;
varying float rnd;
varying float hh;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[1].xyz);
	vec2 to = eye.xz - root.xz;
	float dist = length(to);
	fade = smoothstep(near_d - 3.5, near_d - 0.5, dist);
	to /= max(dist, 0.01);
	vec3 side = vec3(to.y, 0.0, -to.x);
	float c = INSTANCE_CUSTOM.x;
	rnd = INSTANCE_CUSTOM.y;
	float top = INSTANCE_CUSTOM.w;          // висота дерева в частках клітинки: порожнє небо не малюємо
	VERTEX.y *= top;
	hh = VERTEX.y / max(top, 0.1);
	vec3 w = root + (side * VERTEX.x * 10.0 + vec3(0.0, VERTEX.y * 20.0, 0.0)) * s;
	w += sway(w, root, VERTEX.y * VERTEX.y * 0.5, rnd, TIME);
	if (dist < near_d - 3.5) w = root - vec3(0.0, 50.0, 0.0);
	vec2 u = vec2(VERTEX.x * INSTANCE_CUSTOM.z + 0.5, 1.0 - VERTEX.y);
	u = mix(vec2(0.012, 0.004), vec2(0.988, 0.998), u);
	UV = (vec2(mod(c, 8.0), floor(c / 8.0)) + u) / vec2(8.0, 3.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * normalize(vec3(to.x * 0.5, 0.9, to.y * 0.5)));
}
void fragment() {
	vec4 c = texture(tex, UV);
	vec2 q = UV * vec2(2048.0, 1536.0); vec2 dx = dFdx(q); vec2 dy = dFdy(q);
	float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = c.a * (1.0 + lod * 0.06) * fade;
	ALPHA_SCISSOR_THRESHOLD = hash_cut(q, lod + 0.6, cut);
	vec3 col = c.rgb * (0.78 + 0.4 * rnd) * mix(1.0, 0.78, wetness);
	col = mix(col, vec3(0.70, 0.74, 0.78), smoothstep(0.3, 1.0, snow_amount) * 0.30 * hh);
	ALBEDO = col * (0.72 + 0.28 * smoothstep(0.0, 0.25, hh));
	ROUGHNESS = 1.0;
}
