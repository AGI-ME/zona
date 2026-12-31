shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
uniform vec4 phase;
uniform bool down;
varying vec4 tint;
varying flat int kind;

void vertex() {
	int id = INSTANCE_ID;
	float t = phase.x;
	float age = phase.y;
	float warn = phase.z;
	float smoke = phase.w;
	vec3 r = fract((float(id)+.5) * vec3(.618034,.75488,.41919));
	float a = r.x*37. + t*(1.+r.z);
	float drift = min(1.,fract(t*(.07+.04*r.z)+r.y)*1.32);
	float h = drift;
	float pull = down ? warn : 1.;
	if (down) {
		h *= 1.-smoothstep(.0,.76,age);
		h += warn*(.16+.72*r.y);
	} else {
		h = mix(.16+.72*r.y,1.,smoothstep(0.,.54,age));
		h = mix(h,drift,smoothstep(.8,2.8,age));
	}
	vec3 pos = vec3((r.x-.5)*3.55+.1*sin(a), -1.36+2.7*h+.024*sin(a*4.), (r.z-.5)*5.+.1*cos(a));
	float angle = a;
	vec2 size = vec2(.009+r.y*.015);
	kind = 0;
	tint = vec4(.84,.71,.48, (.37+.43*warn)*(.1+.9*pull));
	if (id < 12) {
		kind = 1;
		size = vec2(.07,.116)*(.65+.5*r.z);
		angle = sin(a)*1.6;
		tint = vec4(.51,.425,.28,.85);
		if (id == 0) {
			pos = vec3(-2.12,-1.38+.11*pull,.64);
			angle = .14*sin(t*3.);
			size = vec2(.103,.22);
		}
		size.y *= .05+.95*pull;
	} else if (id < 25) {
		kind = 2;
		pos = vec3(-2.18+r.z*.22,-1.1+1.66*r.y,.5+.62*r.x);
		size = vec2(.017,.032)*pull;
		angle = 0.;
		tint = vec4(.56,.73,.87,.78);
	} else if (id < 57) {
		float u = clamp(age-.58-r.y*.24,0.,1.65);
		pos.y = -1.37 + u*(.22+r.z*.53);
		pos.xz *= .68+u*.24;
		size = vec2(.84+1.1*u,.33+.84*u)*(.76+.5*r.z);
		angle = (r.x-.5)*.84;
		kind = 3;
		tint = vec4(.39,.33,.25,down ? .23*smoothstep(0.,.22,u)*(1.-smoothstep(.24,1.65,u)) : 0.);
	} else if (id < 71) {
		float u = min(smoke,2.5)-r.x*.57;
		pos = vec3(.15*sin(a)*u,.32+u*.51,.13*cos(a)*u);
		size = vec2(.08+.25*u);
		tint = vec4(.25,.23,.21,.42*step(0.,u)*(1.-smoothstep(.15,1.75,u)));
		if (id < 62 && smoke < .32) {
			pos = vec3((r.x-.5)*smoke*3.,.32+smoke*(r.y*3.-smoke*6.),(r.z-.5)*smoke*3.);
			size = vec2(.026,.063);
			tint = vec4(5.,2.,.25,1.-smoothstep(.04,.31,smoke));
		}
	}
	if (tint.a <= .001) size = vec2(0.);
	tint.a *= smoothstep(.09,.55,length(MODELVIEW_MATRIX[3].xyz+mat3(MODELVIEW_MATRIX)*pos));
	vec2 v = VERTEX.xy*size;
	VERTEX = pos + mat3(INV_VIEW_MATRIX)*vec3(mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*v,0.);
}

void fragment() {
	vec2 p = UV*2.-1.;
	float r = dot(p,p);
	vec4 c = tint;
	if (kind == 1) {
		c.rgb *= .78+.22*abs(p.x);
		if (abs(p.x)<.75 && fract(UV.y*9.)<.16) c.rgb *= .42;
	} else if (kind == 2) {
		c.a *= 1.-smoothstep(.71,1.,r);
		c.rgb *= .24+.8*r+2.*exp(-35.*dot(p+.31,p+.31));
	} else if (kind == 3) {
		p.y += .13*sin(p.x*8.+p.y*6.)+.08*cos(p.x*16.-p.y*9.);
		c.a *= max(0.,1.-dot(p,p))*(1.-smoothstep(.24,1.,r));
	} else {
		c.a *= pow(max(0.,1.-r),2.);
	}
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
