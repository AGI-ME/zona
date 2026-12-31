shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;
// Брудне скло. broken > 0: тріщини й дірки за картою скалок.
uniform sampler2D t_noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_shards : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float broken = 0.0;
uniform float grime = 0.55;
global uniform float wetness;
global uniform float snow_amount;
varying vec3 v_pos;
varying vec3 v_nor;
varying vec3 v_col;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_col = COLOR.g + COLOR.b > 1.99 ? vec3(COLOR.r, 0.0, 0.0) : COLOR.rgb;
}

void fragment() {
	vec3 wn = normalize(v_nor);
	vec2 suv = abs(wn.y) > 0.7 ? v_pos.xz : vec2(v_pos.x * wn.z - v_pos.z * wn.x, -v_pos.y);
	vec4 n = texture(t_noise, suv * 0.37);
	vec4 st = texture(t_noise, suv * vec2(1.3, 0.35));
	float g = clamp(grime + v_col.g * 0.5, 0.0, 1.0);
	float d = clamp(g * (0.30 + 0.75 * smoothstep(0.15, 0.95, n.r * 0.5 + st.b * 0.35 + n.g * 0.15)), 0.0, 1.0);
	vec3 c = mix(vec3(0.02, 0.028, 0.026), vec3(0.115, 0.112, 0.097) * (0.7 + 0.5 * n.r), d);
	float a = mix(0.34, 0.86, d);
	float rough = mix(0.05, 0.6, d);
	float crack = 0.0;
	if (broken > 0.0) {
		vec3 s = texture(t_shards, UV * 0.83 + floor(v_pos.xz * 0.37) * 0.31).rgb;
		if (s.g < broken) { discard; }
		crack = s.r;
		c = mix(c, vec3(0.32, 0.36, 0.35), crack * 0.8);
		a = max(a, crack * 0.7);
		rough = mix(rough, 0.4, crack);
	}
	ALBEDO = c;
	ALPHA = a;
	ROUGHNESS = rough;
	METALLIC = 0.0;
	SPECULAR = 0.75 * smoothstep(0.0, 0.7, v_col.r);
	AO = v_col.r;
	NORMAL = normalize((VIEW_MATRIX * vec4(FRONT_FACING ? wn : -wn, 0.0)).xyz + (n.rga - 0.5) * 0.02);
}
