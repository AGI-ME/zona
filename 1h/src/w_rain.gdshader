shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled, shadows_disabled;
// Краплі рахуються у вершинному шейдері: fall — накопичений шлях, тож дощ може сповільнитись, зависнути й полетіти вгору
uniform vec3 box = vec3(20.0, 11.0, 20.0);
uniform float fall = 0.0; uniform vec2 slide = vec2(0.0); uniform vec3 vel = vec3(0.0,-7.0,0.0);
uniform float len = 0.2; uniform float wid = 0.004; uniform vec3 col; uniform float alpha = 0.3;
varying float a; varying vec2 q;
vec3 h3(float n) { return fract(sin(vec3(n, n+57.3, n+113.7))*vec3(43758.55, 22578.15, 19642.35)); }
bool inside(vec3 p) {
	if (p.y < 3.6 && p.x > -50.4 && p.x < -25.7 && p.z > -60.4 && p.z < -41.6) return true;
	if (p.y < 4.0 && p.x > 43.6 && p.x < 54.5 && p.z > 53.6 && p.z < 62.4) return true;
	if (p.y < 2.5 && p.x > 5.2 && p.x < 8.8 && p.z > 78.2 && p.z < 81.8) return true;
	return false;
}
void vertex() {
	float id = float(INSTANCE_ID);
	vec3 r = h3(id*1.317 + 3.1); vec3 r2 = h3(id*2.713 + 9.7);
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = r*box;
	p.y += fall*(0.72 + 0.56*r2.x);
	p.xz += slide*(0.8 + 0.4*r2.y);
	p = cam + mod(p - cam + box*0.5, box) - box*0.5;
	vec3 ax = normalize(vel + vec3(r2.y-0.5, 0.0, r2.z-0.5)*0.35);
	vec3 to = p - cam; float dist = length(to);
	vec3 side = normalize(cross(ax, to/dist));
	float w = max(wid*(0.6+0.9*r2.z), dist*0.00075);
	float l = len*(0.7 + 0.6*r2.y);
	q = UV;
	vec3 lp = p + side*(UV.x-0.5)*2.0*w + ax*(UV.y-0.5)*max(l, w*2.6);
	float e = max(abs(to.x)/(box.x*0.5), abs(to.z)/(box.z*0.5));
	a = alpha*smoothstep(0.7, 2.6, dist)*(1.0 - smoothstep(0.7, 1.0, e))*clamp(wid*(0.6+0.9*r2.z)/w + 0.25, 0.0, 1.0);
	if (inside(p) || p.y < -0.1) { lp = vec3(0.0,-50.0,0.0); a = 0.0; }
	VERTEX = lp;
}
void fragment() {
	float x = 1.0 - abs(q.x-0.5)*2.0; float y = 1.0 - abs(q.y-0.5)*2.0;
	ALBEDO = col*(0.8 + 0.5*x);
	ALPHA = a*smoothstep(0.0, 0.6, x)*smoothstep(0.0, 0.5, y);
}
