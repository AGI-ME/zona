shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, vertex_lighting, shadows_disabled;
// Стрічка дальнього лісу за межею мапи.
global uniform float wetness;
global uniform float snow_amount;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
void fragment() {
	vec4 c = texture(tex, UV);
	vec2 q = UV * vec2(2048.0, 512.0); vec2 dx = dFdx(q); vec2 dy = dFdy(q);
	float lod = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	// підлісок: суцільна темна смуга під кронами, щоб не світився обрій
	float brush = 0.775 + 0.018 * sin(UV.x * 97.0) + 0.012 * sin(UV.x * 251.0 + 1.3) + 0.010 * sin(UV.x * 613.0);
	float low = step(brush, UV.y);
	// у просвіті — холодна імла, що темнішає донизу, й розмиті стовбури другого та третього рядів
	float deep = clamp((UV.y - brush) / 0.2, 0.0, 1.0);
	float t2 = textureLod(tex, vec2(UV.x * 2.1 + 0.37, mix(0.80, 0.97, deep)), 2.0).a;
	float t3 = textureLod(tex, vec2(UV.x * 4.3 + 0.11, mix(0.82, 0.95, deep)), 3.0).a;
	vec3 mist = mix(vec3(0.085, 0.115, 0.140), vec3(0.030, 0.038, 0.042), deep) * (1.0 - 0.55 * t2) * (1.0 - 0.35 * t3);
	c.rgb = mix(mist, c.rgb, max(c.a, 1.0 - low));
	ALPHA = max(c.a * (1.0 + lod * 0.3), low);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALBEDO = mix(c.rgb * mix(1.0, 0.8, wetness), vec3(0.62, 0.66, 0.70), smoothstep(0.3, 1.0, snow_amount) * 0.2);
	ROUGHNESS = 1.0;
}
