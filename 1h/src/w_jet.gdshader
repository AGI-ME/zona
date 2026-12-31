shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled, shadows_disabled;
// Струмені з калюж: 25 клітин довкола камери, у кожній стовпчик крапель, що рвуться вгору
uniform float t = 0.0; uniform vec3 col; uniform float alpha = 0.0; uniform float amount = 0.0; uniform vec2 wind = vec2(0.0);
const float CELL = 11.0; const float PER = 56.0;
varying float a; varying vec2 q;
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)))*43758.5453); }
vec3 h3(float n) { return fract(sin(vec3(n, n+57.3, n+113.7))*vec3(43758.55, 22578.15, 19642.35)); }
void vertex() {
	float id = float(INSTANCE_ID);
	float ci = floor(id/PER); float k = id - ci*PER;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec2 cell = floor(cam.xz/CELL) + vec2(mod(ci, 5.0)-2.0, floor(ci/5.0)-2.0);
	float hx = h1(cell), hz = h1(cell+17.3), hs = h1(cell+41.9);
	vec2 c = (cell + 0.15 + 0.7*vec2(hx, hz))*CELL;
	vec3 r = h3(k*1.71 + hs*91.0);
	float life = fract(t*(0.55 + 0.4*r.x) + r.y);
	float y = life*life*7.5 + life*2.2;
	float ang = r.z*6.283 + life*3.0;
	float rad = (0.05 + 0.28*r.x)*(1.35 - life*0.9) + 0.25*exp(-life*14.0);
	vec3 p = vec3(c.x + cos(ang)*rad, y, c.y + sin(ang)*rad);
	p.xz += wind*life*life*1.2;
	vec3 to = p - cam; float dist = length(to);
	vec3 side = normalize(cross(vec3(0.0,1.0,0.0), to));
	float w = max(0.007 + 0.012*r.y, dist*0.0011);
	float l = 0.05 + life*0.42;
	q = UV;
	VERTEX = p + side*(UV.x-0.5)*2.0*w + vec3(0.0,1.0,0.0)*(UV.y-0.5)*l;
	a = alpha*smoothstep(0.0, 0.06, life)*(1.0-smoothstep(0.55, 1.0, life))*smoothstep(0.8, 2.0, dist)*(1.0-smoothstep(18.0, 25.0, dist));
	bool ins = (p.x > -51.0 && p.x < -25.4 && p.z > -61.0 && p.z < -41.0) || (p.x > 43.0 && p.x < 55.0 && p.z > 53.0 && p.z < 63.0);
	if (hs > amount || ins) { VERTEX = vec3(0.0,-50.0,0.0); a = 0.0; }
}
void fragment() {
	float x = 1.0 - abs(q.x-0.5)*2.0; float y = 1.0 - abs(q.y-0.5)*2.0;
	ALBEDO = col*(0.7 + 0.7*x);
	ALPHA = a*smoothstep(0.0, 0.7, x)*smoothstep(0.0, 0.5, y);
}
