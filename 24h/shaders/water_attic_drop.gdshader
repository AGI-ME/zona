shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float dim = 1.0;
uniform float ceiling_y = 13.0;
varying float fade;
void vertex() {
	fade = 1.0 - smoothstep(ceiling_y - 0.22, ceiling_y, MODEL_MATRIX[3].y);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	ALBEDO = mix(vec3(0.48,0.54,0.57), vec3(0.07,0.11,0.13), smoothstep(-0.55,0.3,p.y)) * dim;
	ALPHA = 0.76 * fade * (1.0 - smoothstep(0.55,1.0,dot(p,p)));
}
