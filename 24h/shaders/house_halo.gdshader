shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
uniform float fire;
varying float level;
varying vec2 offset_s;
varying vec2 offset_e;
varying vec2 visible_side;
void vertex() {
	float d = distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz);
	vec3 eye = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	level = fire*smoothstep(6.,14.,d)*(1.-smoothstep(52.,92.,d));
	vec3 s = mat3(VIEW_MATRIX)*vec3(-1.,-.06,1.25);
	vec3 e = mat3(VIEW_MATRIX)*vec3(1.2,-.06,-1.65);
	offset_s = VERTEX.xy - s.xy;
	offset_e = VERTEX.xy - e.xy;
	visible_side = smoothstep(vec2(1.25,1.2),vec2(3.),eye.zx);
	MODELVIEW_MATRIX = mat4(vec4(1.,0.,0.,0.),vec4(0.,1.,0.,0.),vec4(0.,0.,1.,0.),MODELVIEW_MATRIX[3]);
	VERTEX.xy *= 1.-3.6/max(4.,d);
	VERTEX.z += 3.6;
}
void fragment() {
	vec2 p = UV*2.-1.;
	float bloom = visible_side.x*exp(-.68*dot(offset_s,offset_s)) + visible_side.y*exp(-.68*dot(offset_e,offset_e));
	ALBEDO = vec3(1.,.47,.135)*level*.176*bloom*(1.-smoothstep(.66,1.,dot(p,p)));
	ALPHA = 1.;
}
