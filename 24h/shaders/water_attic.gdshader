shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float dim = 1.0;
uniform float pulse = 0.0;
uniform float clock = 0.0;
uniform float height = 13.17;
varying float strength;

void vertex() {
	// UV2 — фаза й швидкість окремого уривка. Від'ємна швидкість — крапля з краю.
	float t = fract(UV2.x + clock * abs(UV2.y));
	float y = UV2.y < 0.0 ? 1.0 - t*t : t;
	vec3 p = VERTEX;
	p.y += y * height;
	float a = UV2.x * 57.0 + p.y * 1.6 + clock * 0.8;
	p.xz += vec2(sin(a), cos(0.73*a)) * (UV2.y < 0.0 ? 0.018 : 0.065);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	float w = max(COLOR.r * 0.021, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz) * 0.00068);
	strength = smoothstep(0.0, 0.025, min(t, 1.0-t)) * step(0.0,p.y) * step(p.y,height);
	p.y = clamp(p.y, 0.0, height);
	VERTEX = p + (right * mat3(MODEL_MATRIX)) * (UV.x * 2.0 - 1.0) * w * (1.0 + 0.5*pulse);
}

void fragment() {
	float edge = abs(UV.x * 2.0 - 1.0);
	float tip = smoothstep(0.0, 0.23, min(UV.y, 1.0-UV.y));
	float glint = smoothstep(0.46, 0.9, UV.x);
	ALBEDO = mix(vec3(0.13,0.17,0.18), vec3(0.62,0.68,0.70), glint) * dim;
	ALPHA = strength * (1.0 - smoothstep(0.23, 1.0, edge / max(0.01,tip))) * (0.54 + 0.36*pulse);
}
