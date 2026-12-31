shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform vec3 origin;
uniform vec3 across;
uniform vec3 visitor;
uniform float hit;
varying vec3 pos;
varying float dust;

// Відстань до краю тіні в площині дверей, у метрах.
float shade(vec2 p, float blur) {
	float lean = visitor.y;
	float breath = visitor.z;
	float h = p.y - 0.025 * breath;
	float x = p.x + lean * 0.11 * (h - 0.55) + 0.022 * breath;
	float head = length(vec2(x, (h - 1.62) * 0.73)) - 0.142;
	float coat = max(abs(x) - 0.235 - 0.05 * h, abs(h - 1.04) - 0.42 - lean * x * 0.32);
	float legs = max(abs(abs(p.x) - 0.13) - 0.09, h - 0.78);
	float stick = max(abs(p.x + 0.43 - h * 0.10) - 0.036, h - 1.23);
	float lower = max(min(legs, stick), 0.88 - lean - h);
	float edge = min(min(head, coat), lower);
	return 1.0 - visitor.x * (1.0 - smoothstep(-blur, blur, edge));
}

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - origin;
	dust = -1.0;
	if (INSTANCE_CUSTOM.x > 0.05) {
		vec4 seed = INSTANCE_CUSTOM;
		float phase = TIME * (0.55 + seed.w) + seed.x * 48.0;
		float z = 0.07 + 1.85 * seed.z + 0.06 * sin(phase);
		float x = (floor(seed.y * 5.0) - 2.0) * 0.193 - 0.038 + 0.029 * cos(phase);
		float y = 1.85 * seed.x + 0.06 * sin(phase * 1.7) + hit * 0.12;
		vec3 point = origin + across * x * (1.0 + 0.12*z) + cross(across, vec3(0.,1.,0.)) * z + vec3(0.,y,0.);
		vec4 eye = VIEW_MATRIX * vec4(point, 1.0);
		eye.xy += VERTEX.xy * (0.005 + 0.009 * seed.w) * smoothstep(0.2,0.7,-eye.z);
		POSITION = PROJECTION_MATRIX * eye;
		float h = y + z * 0.44;
		dust = shade(vec2(x,h), 0.08) * (1.0 - smoothstep(1.8,1.95,h));
		dust *= (0.24 + hit) * pow(abs(sin(phase)), 4.0);
	} else {
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	}
}

void fragment() {
	float z = dot(pos, cross(across, vec3(0.0, 1.0, 0.0)));
	float spread = max(z, 0.0);
	// У півтіні віяло світла ширшає, краї на бетонові розмиті.
	vec2 p = vec2(dot(pos, across) / (1.0 + 0.12*spread), pos.y + z * 0.44);
	float bounced = smoothstep(0.002, 0.16, spread);
	float width = 0.0015 + spread * 0.017 + bounced * 0.009;
	float x = p.x;
	float y = p.y;
	float grain = sin(41.0*y + 18.0*x) * sin(9.0*y - 7.0*x);
	float split = x + 0.038 + 0.0015 * grain + 0.0007 * sin(193.0*y);
	float gap = min(abs(split), min(abs(abs(split) - 0.193), abs(abs(split) - 0.393)));
	float rim = min(abs(y - 0.008), min(abs(y - 0.827), abs(y - 1.915))) + 0.0007 * sin(73.0*x);
	float mask = (1.0 - smoothstep(0.45, 0.51, abs(x))) * (1.0 - smoothstep(1.92,1.96,y));
	float broken = smoothstep(-0.72, 0.72, grain + 0.61 * sin(y * 12.0 + 23.0*x) + 0.1);
	broken *= 0.65 + 0.35 * cos(19.0*x - y*3.5);
	float seam = (1.0 - smoothstep(0.0, width * 2.0 + fwidth(x), gap)) * broken;
	seam += 0.13 * exp(-gap / (width * 6.0 + 0.008)) * broken;
	float edge = (1.0 - smoothstep(0.0, width * 2.6 + fwidth(y), rim)) * (0.45 + 0.26 * sin(x*21.0 + y));
	float spill = 0.09 * exp(-rim / (width * 3.0 + 0.022));
	float light = (max(seam, edge) + spill) * mask * shade(p, 0.062 + spread * 0.023);
	light *= smoothstep(-0.01,0.0,z) * (1.0 + 0.08 * sin(TIME * 3.9) + hit * 0.4);
	light *= mix(1.65, 0.29, bounced) / (1.0 + spread * 1.3);
	if (dust >= 0.0) {
		light = dust * (1.0 - smoothstep(0.0, 0.5, length(UV - 0.5)));
	}
	ALBEDO = vec3(1.0, 0.055, 0.018) * light;
	ALPHA = 1.0;
}
