shader_type spatial;
// Сліди куль і крові: плаский квад трохи над поверхнею, одна текстура на все.
// Беремо вже освітлену поверхню разом з її тінню, AO й туманом. Не освітлюємо вдруге.
render_mode blend_mix, depth_draw_never, cull_back, unshaded, fog_disabled;
uniform sampler2D surface_color : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float now = 0.0;
varying flat vec4 v_col;
varying flat float v_wet;
varying flat float v_cell;
varying flat float v_seed;
varying vec2 v_local;

void vertex() {
	float cell = floor(INSTANCE_CUSTOM.y + 0.5);
	v_cell = cell;
	v_seed = INSTANCE_CUSTOM.z;
	v_local = UV * 2.0 - 1.0;
	UV = (vec2(mod(cell, 4.0), floor(cell / 4.0)) + mix(vec2(0.01), vec2(0.99), UV)) * vec2(0.25, 0.5);
	v_col = COLOR;
	v_wet = cell > 4.5 && cell < 5.5 ? 1.0 : 0.0;
	// кров розтікається перші півсекунди
	VERTEX *= mix(1.0, smoothstep(-0.25, 0.5, now - INSTANCE_CUSTOM.x), v_wet);
	// зсув до ока, щоб не мерехтіло
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wp += normalize(CAMERA_POSITION_WORLD - wp) * 0.004 * clamp(distance(CAMERA_POSITION_WORLD, wp) * 0.35, 0.3, 6.0);
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(wp, 1.0));
}

void fragment() {
	vec4 t = texture(atlas, UV);
	vec3 base = textureLod(surface_color, SCREEN_UV, 0.0).rgb;
	vec3 factor = t.rgb * v_col.rgb * 3.0;
	if (v_cell < 1.5) {
		// Нерівний зріз замість променів зірки. Фактура атласу дає крихту.
		float grain = texture(atlas, UV + vec2(0.018, 0.04) * v_seed).r;
		float r = length(v_local) + (grain - 0.22) * 0.40;
		float rim = 1.0 - smoothstep(0.36, 0.49, r);
		t.a = rim * mix(0.7, 1.0, t.a);
		factor = vec3(smoothstep(0.01, 0.34, t.r) * 1.42 + 0.04) * v_col.rgb;
	} else if (v_wet > 0.5) {
		factor = vec3(0.72, 0.035, 0.02) * (0.5 + t.r * 6.0);
	} else if (v_cell == 4.0) {
		factor = vec3(0.22) + t.rgb * 5.0;
	}
	ALBEDO = base * min(factor, vec3(1.5));
	ALPHA = clamp(t.a * v_col.a, 0.0, 1.0);
}
