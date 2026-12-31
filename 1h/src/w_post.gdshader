shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
uniform vec4 flash = vec4(0.0); uniform float vig = 0.42; uniform float grain = 0.045; uniform float seed = 0.0;
void fragment() {
	vec2 c = UV - 0.5; float d = dot(c, c)*2.0;
	float v = vig*smoothstep(0.16, 1.0, d);
	vec2 px = floor(FRAGCOORD.xy*0.75);
	float g = fract(sin(dot(px, vec2(12.9898, 78.233)) + seed)*43758.5453) - 0.5;
	g *= grain;
	vec3 col = vec3(max(g, 0.0)); float al = clamp(v + max(-g, 0.0), 0.0, 1.0);
	col *= 1.0 - v;
	COLOR = vec4(mix(col, flash.rgb, flash.a), mix(al, 1.0, flash.a));
}
