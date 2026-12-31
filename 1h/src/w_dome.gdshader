shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, ambient_light_disabled;
// Хмарне склепіння: чотири-шість вибірок шуму, рух хмар без перерахунку радіансу
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 c_dark; uniform vec3 c_light; uniform vec3 c_hor;
uniform vec3 sun_dir; uniform vec3 sun_col; uniform float haze = 1.0;
uniform vec2 drift; uniform float conv = 0.0; uniform float phase = 0.0; uniform float cover = 1.0;
uniform vec2 vc = vec2(0.0); uniform vec3 eye_col = vec3(0.0); uniform float vt = 0.0;
uniform vec3 band_col; uniform float band = 0.0;
uniform vec3 flash_dir = vec3(0.0,1.0,0.0); uniform vec3 flash_col; uniform float flash = 0.0;
varying vec3 dir;
void vertex() {
	dir = VERTEX;
	vec3 v = mat3(VIEW_MATRIX) * (VERTEX * 50.0);
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
	POSITION.z = POSITION.w * 0.00002;
}
vec2 rot(vec2 p, float a) { float s = sin(a), c = cos(a); return vec2(p.x*c - p.y*s, p.x*s + p.y*c); }
float cl(vec2 p) {
	float a = texture(noise, p*0.20 + drift).r;
	float b = texture(noise, p*0.53 + drift*1.7 + a*0.16).r;
	float c = texture(noise, p*1.60 + drift*2.6 - b*0.12).r;
	return a*0.52 + b*0.33 + c*0.15;
}
void fragment() {
	vec3 d = normalize(dir);
	float y = max(d.y, 0.0);
	vec2 p = d.xz / (y + 0.16);
	p -= vc * conv;
	float r = length(p);
	float f1 = fract(phase), f2 = fract(phase + 0.5);
	float sw = conv * 2.0 / (0.40 + r); float st = conv * 2.3 / (0.34 + r);
	float n = cl(rot(p * (1.0 + conv*f1*1.5), sw*f1 + st));
	if (conv > 0.001) {
		float m = cl(rot(p * (1.0 + conv*f2*1.5), sw*f2 + st));
		n = mix(m, n, 1.0 - abs(f1*2.0 - 1.0));
	}
	float k = smoothstep(0.30, 0.68, n);
	float arm = 0.5 + 0.5*sin(atan(p.y, p.x)*2.0 + 4.2*log(r + 0.12) - vt);
	float near_v = conv*(1.0 - smoothstep(0.7, 3.4, r));
	k = mix(k, k*(0.35 + 0.95*arm), near_v*0.85);
	vec3 col = mix(c_dark, c_light, k);
	float eye = 1.0 - smoothstep(0.10, 0.58, r + 0.16*(n - 0.5));
	col = mix(col, c_dark*0.22, eye*conv*0.92);
	float rim = (r - 0.70) / 0.26;
	col += eye_col * conv * exp(-rim*rim) * (0.25 + 1.5*k);
	float s = max(dot(d, sun_dir), 0.0);
	float s2 = s*s; float s8 = s2*s2*s2*s2;
	vec3 sg = sun_col * (s8*0.22 + pow(s, 60.0)*0.55 + pow(s, 900.0)*2.2);
	col += sg * mix(0.45 + 0.55*k, 1.0, 1.0 - cover);
	float h = 1.0 - smoothstep(0.05, 0.44, d.y);
	h = h*h*haze*(1.0 - 0.45*near_v);
	col = mix(col, c_hor + sg*0.55, clamp(h, 0.0, 1.0));
	float by = (d.y - 0.10 - 0.05*n) / 0.13;
	col += band_col * band * exp(-by*by) * (0.55 + 0.9*n);
	float fd = max(dot(d, flash_dir), 0.0);
	col += flash_col * flash * (0.10 + pow(fd, 5.0)*(0.25 + 1.3*n*n*1.6));
	ALBEDO = col;
}
