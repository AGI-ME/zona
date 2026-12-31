// Частки без процесорної імітації: усі дані польоту лежать у матриці екземпляра, рух рахує вершинний шейдер.
// стовпець 0 — швидкість; 1 — (розмір на початку, у кінці, тяжіння); 2 — (опір, життя, висота підлоги); 3 — місце.
// custom: (мить народження, клітинка атласу, випадкове 0..1, вид: 0 плаский до камери, 1 витягнутий уздовж руху, 2 лежить на землі, 3 без обертання)
uniform float now = 0.0;
varying flat float v_cell;
varying flat float v_life;

void particle(mat4 m, vec4 cu, vec2 uv, mat4 view, vec2 vp, mat4 proj, float wind, out vec3 out_v, out vec3 out_n, out float out_f) {
	vec3 vel = m[0].xyz;
	vec3 sz = m[1].xyz;
	vec3 mi = m[2].xyz;
	vec3 p0 = m[3].xyz;
	float t = now - cu.x;
	float f = t / max(mi.y, 0.001);
	out_f = f;
	float k = max(mi.x, 0.02);
	float e = (1.0 - exp(-k * t)) / k;
	vec3 p = p0 + vel * e - vec3(0.0, sz.z, 0.0) * (t - e) / k;
	vec3 v = vel * exp(-k * t) - vec3(0.0, sz.z, 0.0) * e;
	if (sz.z <= 0.0) {
		p += vec3(0.5, 0.0, 0.2) * wind * t * f;
	}
	bool streak = cu.w > 0.5 && cu.w < 1.5;
	float s = mix(sz.x, sz.y, streak ? f : 1.0 - (1.0 - f) * (1.0 - f));
	if (p.y < mi.z + s * 0.35) {
		p.y = mi.z + s * 0.35;
		v = vec3(0.0, 0.01, 0.0);
	}
	vec2 q = uv * 2.0 - 1.0;
	if (f < 0.0 || f > 1.0) {
		out_v = vec3(0.0, 0.0, 10.0);
		out_n = vec3(0.0, 0.0, 1.0);
	} else {
		vec3 pv = (view * vec4(p, 1.0)).xyz;
		if (cu.w > 1.5 && cu.w < 2.5) {
			vec3 wp = p + vec3(q.x * s, 0.01, q.y * s);
			out_v = (view * vec4(wp, 1.0)).xyz;
		} else if (streak) {
			vec3 vv = (view * vec4(v, 0.0)).xyz;
			float sp = length(vv);
			vec3 dir = vv / max(sp, 0.0001);
			vec3 side = normalize(cross(dir, normalize(pv)) + vec3(0.00001, 0.0, 0.0));
			float px = -pv.z * 1.4 / (abs(proj[1][1]) * vp.y);
			float w = max(s, px);
			float len = max(w, sp * cu.z);
			out_v = pv + side * q.x * w + dir * q.y * len;
		} else {
			float an = cu.w > 2.5 ? cu.z * 6.2832 : (cu.z * 6.2832 + (cu.z - 0.5) * 5.0 * e);
			float c = cos(an);
			float sn = sin(an);
			out_v = pv + vec3(q.x * c - q.y * sn, q.x * sn + q.y * c, 0.0) * s;
		}
		out_n = normalize((view * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.0, 0.7));
	}
}
