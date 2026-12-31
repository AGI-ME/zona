shader_type spatial;
// Дим, пил, бризки, тріски: освітлення по вершинах, одна текстура, один виклик малювання.
render_mode blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, vertex_lighting, specular_disabled, shadows_disabled;
global uniform float wind_strength;
#include "res://shaders/fx_common.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
varying flat vec4 v_col;
varying flat float v_near;

void vertex() {
	vec3 a;
	vec3 b;
	float life;
	vec2 uv = UV;
	particle(MODEL_MATRIX, INSTANCE_CUSTOM, uv, VIEW_MATRIX, VIEWPORT_SIZE, PROJECTION_MATRIX, wind_strength, a, b, life);
	v_cell = INSTANCE_CUSTOM.y;
	v_life = life;
	VERTEX = a;
	NORMAL = b;
	float cell = floor(v_cell + 0.5);
	UV = (vec2(mod(cell, 4.0), floor(cell / 4.0)) + mix(vec2(0.01), vec2(0.99), uv)) * 0.25;
	v_col = COLOR;
	v_near = cell < 3.5 ? smoothstep(0.12, 0.7, -a.z) : 1.0;
}

void fragment() {
	vec4 t = texture(atlas, UV);
	bool soft = v_cell < 3.5 || v_cell > 11.5;
	float fade = soft ? (1.0 - v_life) * smoothstep(0.0, 0.08, v_life) : 1.0 - smoothstep(0.75, 1.0, v_life);
	ALBEDO = t.rgb * v_col.rgb;
	ALPHA = clamp(t.a * v_col.a * fade * v_near, 0.0, 1.0);
	ROUGHNESS = 1.0;
}
