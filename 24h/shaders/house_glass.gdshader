shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec3 center;
uniform vec2 size_m;
uniform bool east;
uniform float fire;
varying vec2 p;
varying float dist;
varying float outside;

void vertex() {
	vec3 v = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - center;
	p = vec2(east ? -v.z : v.x, v.y) / size_m;
	dist = distance(CAMERA_POSITION_WORLD, center);
	vec3 eye = CAMERA_POSITION_WORLD - center;
	outside = smoothstep(0.,.3,east ? eye.x : eye.z);
}

float grain(vec2 v) {
	vec3 q = fract(v.xyx * vec3(.1031,.11369,.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 a = abs(p);
	float dirt = grain(floor(p*vec2(85., 7.))) * .16 + grain(floor(p*160.)) * .2;
	float border = smoothstep(.31,.51,max(a.x,a.y));
	float top = 1. - smoothstep(.022,.088,max(abs(p.y+.045-.035*p.x),a.x-.34));
	float leg = (1.-smoothstep(.009,.065,abs(a.x-.29))) * smoothstep(-.04,.02,p.y) * (1.-smoothstep(.365,.42,p.y));
	float bars = smoothstep(.012,.028,min(a.x,abs(p.y-.24)));
	float k = (1.0 - dirt - border*.31) * (1. - .86*outside*max(top,leg)) * (.14+.86*bars);
	vec2 d = p - vec2(.13,.08);
	float flame = (1.2 + 1.9*exp(-10.*dot(d,d))) * fire * k;
	ALBEDO = vec3(.042,.054,.06)*(1.-dirt) + vec3(1.,.47,.115)*flame*(1.-smoothstep(52.,92.,dist))*mix(.078,1.,outside);
}
