shader_type canvas_item;
render_mode unshaded, blend_mix;
// Один повноекранний прохід: іній, рана, опромінення, віньєтка, зерно, спалах. Екран не читає — лише накладає колір.
uniform sampler2D t_frost : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float frost = 0.0;
uniform float chill = 0.0;             // Невпадь: холодна темінь по краях
uniform float hurt = 0.0;
uniform float radiation = 0.0;
uniform float vignette = 0.3;
uniform float grain = 0.02;
uniform float flash = 0.0;
uniform float dark = 0.0;              // повільне затемнення (0..1)
uniform vec3 dark_col = vec3(0.0);
uniform float aspect = 1.78;
uniform float tick = 0.0;

float hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

// накласти колір b з часткою k поверх (премножене нагромадження)
void over(inout vec3 c, inout float a, vec3 b, float k) {
	c = c * (1.0 - k) + b * k;
	a = a * (1.0 - k) + k;
}

void fragment() {
	vec2 p = SCREEN_UV * 2.0 - 1.0;
	float r2 = dot(p * vec2(0.86, 0.94), p * vec2(0.86, 0.94));
	vec3 c = vec3(0.0);
	float a = 0.0;
	over(c, a, vec3(0.0, 0.004, 0.006), vignette * smoothstep(0.35, 1.75, r2));
	if (chill > 0.002) { over(c, a, vec3(0.018, 0.045, 0.065), chill * (0.06 + 0.62 * smoothstep(0.25, 1.5, r2))); }
	if (frost > 0.002) {
		vec2 fu = SCREEN_UV * vec2(aspect, 1.0);
		vec3 t = texture(t_frost, abs(fract(fu * 0.42 + 0.03) * 2.0 - 1.0)).rgb;
		vec3 t2 = texture(t_frost, abs(fract(fu * 0.83 + 0.31) * 2.0 - 1.0).yx).rgb;
		float edge = mix(max(abs(p.x), abs(p.y)), sqrt(r2), 0.6);
		float reach = edge + (t.g - 0.5) * 0.28 + (t.b - 0.4) * 0.30;
		float m = smoothstep(1.36 - frost * 0.86, 1.72 - frost * 0.66, reach);
		float cr = clamp(t.r * 1.15 + t2.r * 0.55, 0.0, 1.0);
		float f = m * (0.10 + 0.20 * t.b + 0.70 * cr) + smoothstep(0.55, 1.0, m) * 0.22;
		vec3 fc = mix(vec3(0.36, 0.45, 0.52), vec3(0.86, 0.93, 0.97), clamp(cr * 1.2, 0.0, 1.0));
		over(c, a, fc, clamp(f, 0.0, 0.86) * min(frost * 3.0, 1.0));
	}
	if (hurt > 0.002) {
		float n = texture(t_frost, SCREEN_UV * vec2(aspect, 1.0) * 0.4 + 0.17).g;
		float m = smoothstep(1.25 - hurt * 0.95, 2.1 - hurt * 0.75, r2 + (n - 0.5) * 0.45);
		over(c, a, mix(vec3(0.16, 0.008, 0.006), vec3(0.035, 0.0, 0.0), smoothstep(0.6, 1.6, r2)), clamp(m * (0.35 + 0.65 * hurt), 0.0, 0.92));
	}
	float g = grain + radiation * 0.13;
	if (g > 0.001) {
		vec2 px = floor(FRAGCOORD.xy / 1.5);
		float h = hash(px + tick * vec2(37.0, 17.0));
		float k = g;
		if (radiation > 0.01) {	// спалахи крупинок, ніби частинки б'ють у плівку
			float h2 = hash(floor(FRAGCOORD.xy / 3.0) + tick * vec2(11.0, 71.0));
			float sp = step(1.0 - radiation * 0.0028, h2);
			over(c, a, vec3(0.92, 0.97, 0.86), sp * 0.8);
			over(c, a, vec3(0.10, 0.13, 0.05), radiation * 0.12);
		}
		over(c, a, vec3(step(0.5, h)), k * abs(h - 0.5) * 2.0);
	}
	if (flash > 0.002) { over(c, a, vec3(1.0, 0.90, 0.86), flash * 0.10); }
	if (dark > 0.001) { over(c, a, dark_col, dark); }
	COLOR = vec4(c / max(a, 0.0001), a);
}
