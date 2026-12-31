shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_disabled;
// Листя й сміття, що здіймається в бурю
uniform float t = 0.0; uniform float rise = 0.0; uniform vec2 slide = vec2(0.0); uniform float amount = 0.0;
const vec3 BOX = vec3(26.0, 9.0, 26.0);
varying vec3 c; varying vec2 q;
vec3 h3(float n) { return fract(sin(vec3(n, n+57.3, n+113.7))*vec3(43758.55, 22578.15, 19642.35)); }
void vertex() {
	float id = float(INSTANCE_ID);
	vec3 r = h3(id*1.93 + 5.0); vec3 r2 = h3(id*3.17 + 1.0);
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = r*BOX; float ph = r2.x*6.283;
	p.xz += slide*(0.6+0.8*r2.y) + vec2(sin(t*1.7+ph), cos(t*1.3+ph))*0.7;
	p.xz = cam.xz + mod(p.xz - cam.xz + BOX.xz*0.5, BOX.xz) - BOX.xz*0.5;
	float yy = mod(r.y*BOX.y + rise*(0.5 + 0.9*r2.z), BOX.y);
	p.y = yy;
	float s = (0.022 + 0.035*r2.y)*step(r.z, amount)*smoothstep(0.0, 0.4, yy)*(1.0 - smoothstep(7.0, 9.0, yy));
	float a1 = t*(2.0+5.0*r2.x)+ph, a2 = t*(1.5+4.0*r2.z)+ph*2.0;
	vec3 u = vec3(cos(a1), sin(a1)*sin(a2), sin(a1)*cos(a2));
	vec3 v = normalize(cross(u, vec3(sin(a2), cos(a2), 0.31)));
	vec3 to = p - cam; if (length(to) < 0.7) s = 0.0;
	if ((p.x > -51.0 && p.x < -25.4 && p.z > -61.0 && p.z < -41.0) || (p.x > 43.0 && p.x < 55.0 && p.z > 53.0 && p.z < 63.0)) s = 0.0;
	VERTEX = p + (u*(UV.x-0.5)*1.4 + v*(UV.y-0.5)*2.0)*s;
	NORMAL = cross(u, v); q = UV*2.0-1.0;
	c = mix(vec3(0.10,0.055,0.02), vec3(0.20,0.13,0.035), r2.y); if (r2.x > 0.86) c = vec3(0.32,0.33,0.31);
}
void fragment() {
	float m = 1.0 - (q.x*q.x*(1.0+0.8*q.y) + q.y*q.y);
	ALBEDO = c*(0.75 + 0.35*smoothstep(0.0, 0.12, abs(q.x))); ROUGHNESS = 0.7;
	ALPHA = m; ALPHA_SCISSOR_THRESHOLD = 0.12;
}
