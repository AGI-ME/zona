shader_type spatial;
// Листя, що падає вгору: кожен листок перекидається по-своєму.
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D leaf : source_color, filter_linear_mipmap;
varying float tint;

float h(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	float id = float(INSTANCE_ID);
	float a = TIME * mix(0.6, 2.4, h(id)) + h(id + 7.0) * 6.283;
	float b = TIME * mix(-1.6, 1.6, h(id + 3.0)) + h(id + 11.0) * 6.283;
	mat3 rx = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(a), sin(a)), vec3(0.0, -sin(a), cos(a)));
	mat3 ry = mat3(vec3(cos(b), 0.0, -sin(b)), vec3(0.0, 1.0, 0.0), vec3(sin(b), 0.0, cos(b)));
	vec3 p = VERTEX;
	p.z += (p.x * p.x) * 5.0;	// листок трохи скручений
	VERTEX = ry * rx * p;
	NORMAL = ry * rx * NORMAL;
	tint = mix(0.45, 1.15, h(id + 5.0));
}

void fragment() {
	vec4 t = texture(leaf, UV);
	ALBEDO = t.rgb * tint * vec3(1.0, mix(0.72, 1.05, tint), 0.9);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 0.8;
	BACKLIGHT = vec3(0.18, 0.11, 0.04);
}
