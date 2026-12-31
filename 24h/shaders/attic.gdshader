shader_type spatial;
// Ледь помітне марево Горища: слабкі висхідні струмені, видно лише збоку й зблизька.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float dim = 1.0;     // уночі марево тьмяніє разом зі світом
uniform float pulse = 0.0;   // мить, коли Горище щось схопило: стовп видно весь
varying vec3 wp;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = UV.x * 28.0;
	float s = n(vec2(a, UV.y * 5.0 + TIME * 0.55)) * n(vec2(a * 2.7 + 5.0, UV.y * 11.0 + TIME * 0.9));
	s = smoothstep(0.3, 0.75, s);
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fade = smoothstep(1.0, 0.8, UV.y) * smoothstep(0.0, 0.5, UV.y);
	float dist = length(wp - CAMERA_POSITION_WORLD);
	ALBEDO = vec3(0.55, 0.6, 0.62) * dim;
	ALPHA = s * edge * edge * fade * 0.06 * smoothstep(13.0, 4.0, dist) * smoothstep(1.0, 3.5, dist);
	if (pulse > 0.001) {
		float rush = n(vec2(a * 1.6, UV.y * 7.0 + TIME * 7.0)) * n(vec2(a * 4.1 + 9.0, UV.y * 16.0 + TIME * 11.0));
		ALPHA += smoothstep(0.12, 0.6, rush) * (0.25 + 0.75 * edge) * smoothstep(1.0, 0.9, UV.y) * smoothstep(0.0, 0.12, UV.y) * 0.34 * pulse * smoothstep(45.0, 25.0, dist);
	}
}
