shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float dim = 1.0;
uniform float radius = 2.8;
uniform float clock = 0.0;
uniform bool overhead = false;
uniform float pulse = 0.0;
uniform float activity = 1.0;
varying vec2 pos;

void vertex() {
	pos = VERTEX.xz;
	if (overhead) {
		VERTEX.y += 0.018 * sin(pos.x*5.5 + clock*2.6) * cos(pos.y*6.0 - clock*1.8);
	}
}

void fragment() {
	float d = length(pos);
	float r = d - radius;
	float wave = sin(pos.x*6.0 + clock*1.9) * cos(pos.y*4.0 - clock*2.1);
	float ripple = sin(9.0*r - clock*5.0 + wave*0.36);
	float crest = smoothstep(0.83, 1.0, ripple);
	float alpha;
	if (overhead) {
		crest = smoothstep(0.55, 1.0, ripple * wave + 0.32*wave);
		alpha = (0.24 + 0.26*crest + 0.14*pulse) * (1.0 - smoothstep(-0.23,0.0,r + wave*0.12));
	} else {
		alpha = smoothstep(-0.24,0.06,r) * (1.0 - smoothstep(0.0,3.2,r));
		alpha *= (0.34 + 0.26*pulse) * (crest + smoothstep(0.8,1.0,-ripple)*0.56);
	}
	ALBEDO = mix(vec3(0.038,0.061,0.07), vec3(0.42,0.49,0.52), crest) * dim;
	ALPHA = alpha * mix(overhead ? 0.42 : 0.1, 1.0, activity);
}
