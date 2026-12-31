shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled, shadows_disabled;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec2 slide = vec2(0.0); uniform float t = 0.0; uniform vec3 col; uniform float alpha = 0.3;
varying float a; varying vec2 q; varying float wy; varying float sd;
vec3 h3(float n) { return fract(sin(vec3(n, n+57.3, n+113.7))*vec3(43758.55, 22578.15, 19642.35)); }
void vertex() {
	float id = float(INSTANCE_ID);
	vec3 r = h3(id*7.77 + 2.0); vec3 cam = CAMERA_POSITION_WORLD;
	vec2 B = vec2(76.0);
	vec2 p = r.xy*B + slide*(0.7 + 0.6*r.z);
	p = cam.xz + mod(p - cam.xz + B*0.5, B) - B*0.5;
	vec2 to = p - cam.xz; float dist = length(to); vec2 n = to/max(dist, 0.01);
	vec3 side = vec3(-n.y, 0.0, n.x);
	float hh = 2.6 + 2.2*r.z;
	VERTEX = vec3(p.x, -0.15, p.y) + side*(UV.x-0.5)*(22.0 + 12.0*r.x) + vec3(0.0, 1.0-UV.y, 0.0)*hh;
	wy = 1.0-UV.y; q = UV; sd = r.x*3.7;
	a = alpha*smoothstep(9.0, 20.0, dist)*(1.0 - smoothstep(29.0, 37.0, dist));
	if ((p.x > -53.0 && p.x < -23.0 && p.y > -63.0 && p.y < -39.0) || (p.x > 41.0 && p.x < 57.0 && p.y > 51.0 && p.y < 65.0)) a *= 0.0;
}
void fragment() {
	float n = texture(noise, vec2(q.x*0.42 + sd + t*0.006, q.y*0.16 + sd*0.3 - t*0.003)).r*0.65 + texture(noise, vec2(q.x*1.1 - t*0.011 + sd, q.y*0.4)).r*0.35;
	float e = smoothstep(0.0, 0.28, q.x)*smoothstep(1.0, 0.72, q.x);
	float v = smoothstep(0.02, 0.28, wy)*(1.0 - smoothstep(0.25, 1.0, wy + (0.5-n)*0.7));
	ALBEDO = col; ALPHA = a*e*v*smoothstep(0.28, 0.62, n);
}
