shader_type spatial;
// Іскри, спалах, трасери: світяться самі.
render_mode blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, unshaded, shadows_disabled, fog_disabled;
#include "res://shaders/fx_common.gdshaderinc"
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D flash : source_color, filter_linear_mipmap, repeat_disable;
varying flat vec4 v_col;

void vertex() {
	vec3 a;
	vec3 b;
	float life;
	vec2 uv = UV;
	particle(MODEL_MATRIX, INSTANCE_CUSTOM, uv, VIEW_MATRIX, VIEWPORT_SIZE, PROJECTION_MATRIX, 0.0, a, b, life);
	v_cell = INSTANCE_CUSTOM.y;
	v_life = life;
	VERTEX = a;
	NORMAL = b;
	vec2 cc = mix(vec2(0.01), vec2(0.99), uv);
	float cell = floor(v_cell + 0.5);
	if (cell > 15.5) {
		float k = cell - 16.0;
		// бічний язик лежить у текстурі вздовж X, а рух — уздовж Y квада
		if (k > 2.5) {
			cc = vec2(cc.y, cc.x);
		}
		UV = (vec2(mod(k, 2.0), floor(k / 2.0)) + cc) * 0.5;
	} else {
		UV = (vec2(mod(cell, 4.0), floor(cell / 4.0)) + cc) * 0.25;
	}
	v_col = COLOR;
}

void fragment() {
	vec4 a = textureLod(atlas, UV, 0.0);
	vec3 b = textureLod(flash, UV, 0.0).rgb;
	vec3 c = v_cell > 15.5 ? b : a.rgb * a.a;
	ALBEDO = c * v_col.rgb * (1.0 - v_life * v_life);
}
