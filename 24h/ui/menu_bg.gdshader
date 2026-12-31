shader_type canvas_item;
// Тло меню: розмита гра (готові зменшені копії екрана — дешево), затемнення, віньєтка.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float blur = 3.0;
uniform float dim = 0.6;
uniform float side = 0.0;

void fragment() {
	vec3 c;
	vec2 uv = SCREEN_UV;
	if (blur > 0.05) {
		vec2 px = SCREEN_PIXEL_SIZE * exp2(blur) * 0.75;
		c = textureLod(screen, uv, blur).rgb * 0.28;
		c += textureLod(screen, uv + px * vec2(1.0, 0.35), blur).rgb * 0.18;
		c += textureLod(screen, uv + px * vec2(-1.0, -0.35), blur).rgb * 0.18;
		c += textureLod(screen, uv + px * vec2(-0.35, 1.0), blur).rgb * 0.18;
		c += textureLod(screen, uv + px * vec2(0.35, -1.0), blur).rgb * 0.18;
	} else c = textureLod(screen, uv, 0.0).rgb;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(g), dim * 0.5);
	c *= 1.0 - dim;
	vec2 q = UV - 0.5;
	c *= 1.0 - dot(q, q) * 0.8 * dim;
	// головний екран: темніше ліворуч, під написами
	float s = smoothstep(0.68, 0.0, UV.x) * 0.74 + smoothstep(0.7, 1.0, UV.y) * 0.25;
	c = mix(c, vec3(0.018, 0.021, 0.021), clamp(s, 0.0, 0.92) * side);
	COLOR = vec4(c, 1.0);
}
