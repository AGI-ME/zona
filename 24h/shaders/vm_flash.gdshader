shader_type spatial;
// Спалах біля дула від першої особи: живе в просторі зброї, тож не відстає від ствола під час віддачі.
// UV2.x: 0 перша зірка, 1 друга зірка, 2 язик уперед, 3 м'яке сяйво довкола.
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
uniform sampler2D flash : source_color, filter_linear_mipmap, repeat_disable;
uniform float fov = 56.0;
uniform float zclip = 0.35;
uniform float power = 1.0;
uniform vec3 seed = vec3(0.0);   // клітинки двох зірок і поворот
varying flat float v_kind;

void vertex() {
	v_kind = UV2.x;
	if (UV2.x < 1.5) {
		float a = seed.z * (UV2.x < 0.5 ? 1.0 : -1.7) + UV2.x * 2.1;
		VERTEX.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
		float c = UV2.x < 0.5 ? seed.x : seed.y;
		UV = (vec2(mod(c, 2.0), floor(c / 2.0)) + mix(vec2(0.01), vec2(0.99), UV)) * 0.5;
	} else if (UV2.x < 2.5) {
		UV = vec2(0.5) + mix(vec2(0.01), vec2(0.99), UV) * 0.5;
	}
	float f = 1.0 / tan(radians(fov) * 0.5);
	float asp = abs(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0]);
	PROJECTION_MATRIX[1][1] = sign(PROJECTION_MATRIX[1][1]) * f;
	PROJECTION_MATRIX[0][0] = f / asp;
	Z_CLIP_SCALE = zclip;
}

void fragment() {
	vec3 c;
	if (v_kind > 2.5) {
		float r = length(UV * 2.0 - 1.0);
		float g = max(0.0, 1.0 - r);
		c = vec3(1.0, 0.50, 0.20) * g * g * 0.10;
	} else {
		c = textureLod(flash, UV, 0.0).rgb * vec3(1.0, 0.86, 0.68);
	}
	ALBEDO = c * power;
}
