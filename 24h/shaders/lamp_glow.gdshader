shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform int kind; // 0 скло, 1 ореол, 2 земля, 3 вікно
varying float strength;
uniform sampler2D ground : filter_nearest, repeat_disable;

void vertex() {
	float d = length(MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD);
	strength = INSTANCE_CUSTOM.x * (1.0 - smoothstep(45.0, 110.0, d));
	if (kind == 1) {
		MODELVIEW_MATRIX = mat4(vec4(1.,0.,0.,0.), vec4(0.,1.,0.,0.), vec4(0.,0.,1.,0.), MODELVIEW_MATRIX[3]);
		VERTEX.xy *= 1.0 + 0.018 * d;
		strength *= smoothstep(4.3, 10.0, d);
	}
	if (kind == 2) {
		strength *= 1.0 - smoothstep(20.0, 48.0, d);
		ivec2 cell = ivec2(round(MODEL_MATRIX[3].xz + VERTEX.xz)) + textureSize(ground, 0) / 2;
		VERTEX.y = texelFetch(ground, cell, 0).r + 0.035;
	}
	if (strength <= 0.0) VERTEX = vec3(0.);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = dot(p,p);
	vec3 tint = vec3(1.0, 0.64, 0.21);
	float light = 6.0;
	if (kind == 1) {
		light = (0.23 * exp(-4.8*r) + 1.9 * exp(-52.0*r)) * (1.0 - smoothstep(0.5,1.0,r));
	} else if (kind == 2) {
		light = 0.081 * pow(max(0.0,1.0-r), 2.4);
	} else if (kind == 3) {
		light = (0.42 - 0.21 * UV.y) * (1.0 - 0.38 * r);
		light *= smoothstep(0.025, 0.065, abs(p.x));
	}
	ALBEDO = tint * light * strength;
	ALPHA = 1.0;
}
