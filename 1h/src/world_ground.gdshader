shader_type spatial;
uniform sampler2D c_forest : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D c_leaf : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D c_mud : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D c_road : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D n_forest : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D n_mud : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D n_road : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D tz : filter_linear_mipmap, repeat_enable;
uniform float rain = 1.0;
uniform float storm = 0.0;
varying vec3 wp;
void vertex(){ wp = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
float boxm(vec2 p, vec2 a, vec2 b, float s){
	vec2 d = min(p-a, b-p); return smoothstep(-s, s, min(d.x, d.y));
}
float ring(vec2 p, float t, out vec2 g){
	vec2 c = floor(p); vec2 f = fract(p)-0.5;
	float h = fract(sin(dot(c, vec2(12.7,78.2)))*4375.5); float h2 = fract(h*57.3);
	float ph = fract(t+h); vec2 o = f-(vec2(h2,fract(h2*13.1))-0.5)*0.5; float r = length(o);
	float w = sin((r-ph*0.45)*70.0)*smoothstep(0.05,0.0,abs(r-ph*0.45))*(1.0-ph);
	g = o/max(r,0.001)*w; return w;
}
void fragment(){
	vec2 p = wp.xz;
	float dist = length(VERTEX);
	float far = smoothstep(11.0, 17.0, dist);   // далі 17 м — один шар текстури, без нормалей і тріщин
	float n1 = texture(tz, p*0.0117).r;
	float n2 = texture(tz, p*0.053+vec2(.37,.11)).r;
	float n3 = texture(tz, p*0.27+vec2(.13,.71)).r;
	// зони
	float meadow = boxm(p, vec2(-62,2), vec2(-27,42), 4.0);
	float ruins = boxm(p, vec2(21,-19), vec2(58,18), 2.5);
	float yard = smoothstep(7.5, 4.0, length(p-vec2(-14,26))+(n2-.5)*3.0);
	float ex = abs(p.x); float ez = abs(p.y+25.0);
	float edge = (n3-0.5)*0.9+(n2-0.5)*0.8;
	float road = smoothstep(-0.05, 0.22, 3.0-ex+edge*0.75);
	float side = smoothstep(-0.05, 0.25, min(2.5-ez, min(p.x+20.0, 60.0-p.x))+edge);
	float crt = smoothstep(.40, .47, n2*.6+n1*.4)*ruins;
	road = max(road, max(side, crt*.93));
	// ґрунт
	float wl = smoothstep(0.46, 0.62, n1*0.6+n3*0.4);
	float wm = smoothstep(0.42, 0.60, n2*0.65+(1.0-n1)*0.35 + meadow*0.12 + yard*0.35 + smoothstep(5.5,3.0,ex)*0.2 + ruins*.15);
	vec3 alb = vec3(0.0); vec3 nm = vec3(0.5,0.5,1.0); float rough = 0.9;
	vec2 rp = mat2(vec2(.819,.574),vec2(-.574,.819))*p;
	if (road < 0.99) {
		vec3 f = vec3(0.0); vec3 l = vec3(0.0); vec3 m = vec3(0.0); vec3 nf = vec3(.5,.5,1.0); vec3 nmud = nf;
		if (wm < 0.99) {
			if (wl < 0.99) {
				float q = max(smoothstep(.4,.6,n2), far);
				if (q < 0.99) f = texture(c_forest, p*0.42).rgb;
				if (q > 0.01) f = mix(f, texture(c_forest, rp*0.23).rgb, q);
			}
			if (wl > 0.01) {
				float q = max(smoothstep(.4,.6,n3), far);
				if (q < 0.99) l = texture(c_leaf, p*0.5).rgb;
				if (q > 0.01) l = mix(l, texture(c_leaf, rp*0.31).rgb, q);
			}
			if (far < 0.99) nf = mix(texture(n_forest, p*0.42).rgb, nf, far);
		}
		if (wm > 0.01) {
			float q = max(smoothstep(.35,.65,n1), far);
			if (q < 0.99) m = texture(c_mud, rp*0.45).rgb;
			if (q > 0.01) m = mix(m, texture(c_mud, p*0.19).rgb, q);
			if (far < 0.99) nmud = mix(texture(n_mud, rp*0.45).rgb, nmud, far);
		}
		alb = mix(mix(f*vec3(.86,.92,.72), l*.85, wl), m*vec3(.72,.70,.66), wm);
		nm = mix(nf, nmud, wm);
		rough = mix(0.88, 0.62, wm);
		alb *= mix(vec3(1.0), vec3(.80,.90,.66), meadow*.6);
	}
	float crack = 0.0;
	if (road > 0.01) {
		float q = max(smoothstep(.42,.58,n2), far); vec3 r = vec3(0.0); vec3 rn = vec3(.5,.5,1.0);
		if (q < 0.99) r = texture(c_road, p*0.33).rgb;
		if (q > 0.01) r = mix(r, texture(c_road, rp*0.17).rgb, q);
		if (far < 0.99) rn = mix(texture(n_road, p*0.33).rgb, rn, far);
		if (dist < 32.0) {
			float cz = texture(tz, p*0.021+vec2(.5,.2)+vec2(n3,n2)*0.012).r;
			float cz2 = texture(tz, p.yx*0.043+vec2(.1,.8)+vec2(n2,n3)*0.02).r;
			crack = max(smoothstep(.0075,.002,abs(cz-.5)), smoothstep(.010,.003,abs(cz2-.47)))*smoothstep(32.0,20.0,dist);
		}
		r *= mix(.62, 1.05, n1)*vec3(1.04,1.0,.92);
		r *= 1.0-smoothstep(.55,.62,n1)*.18;
		// стерта осьова
		float on = step(0.45, fract(p.y/6.0))*smoothstep(.075,.055,ex)*step(p.y,130.0);
		float worn = smoothstep(.42,.60,n3*.6+n2*.4);
		r = mix(r, vec3(.52,.51,.46), on*worn*.7);
		// бруд з узбіччя й колії
		float dirt = smoothstep(1.7,3.1,ex*step(ex,4.)+edge*1.2)*step(ez,2.0)*0.0 + smoothstep(1.9,3.0,ex+edge)*(1.0-side)*(1.0-crt)*.75;
		dirt = max(dirt, smoothstep(.56,.68,n2*.5+n3*.5)*.7);
		if (dirt > 0.01) r = mix(r, texture(c_mud, rp*0.45).rgb*vec3(.62,.60,.56), dirt);
		r = mix(r, vec3(.025,.027,.02), crack*(1.0-dirt)*.9);
		alb = mix(alb, r, road);
		nm = mix(nm, rn, road);
		rough = mix(rough, mix(.50, .70, dirt)-smoothstep(.5,.7,n2)*.12, road);
	}
	alb *= mix(.72, 1.16, n1);
	// калюжі
	float th = 0.715 - meadow*0.135 - ruins*0.05 - road*0.03 - smoothstep(1.2,0.0,abs(ex-2.3))*0.075*step(abs(p.y),96.0) + yard*.12;
	float pn = n2*0.72+n3*0.13+n1*0.15;
	float wetm = smoothstep(th-0.10, th, pn);
	float pud = smoothstep(th, th+0.018, pn);
	alb *= mix(1.0, .52, wetm);
	rough = mix(rough, .33, wetm*.8);
	vec3 deep = mix(vec3(.020,.022,.017), vec3(.030,.034,.020), meadow);
	alb = mix(alb, mix(alb*.35, deep, .6), pud);
	rough = mix(rough, .035, pud);
	nm = mix(nm, vec3(.5,.5,1.0), pud);
	if (pud > 0.1 && dist < 14.0) {
		vec2 g1; vec2 g2; float t = TIME*1.1;
		ring(p*3.1, t, g1); ring(rp*4.3+3.3, t*1.27+.4, g2);
		nm.xy += (g1+g2)*.16*rain*smoothstep(14.0,5.0,dist)*pud;
	}
	ALBEDO = alb;
	ROUGHNESS = clamp(rough, .03, 1.0);
	SPECULAR = mix(.45, .75, pud);
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = mix(1.1, .8, road);
}
