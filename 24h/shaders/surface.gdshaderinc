// Спільне тіло шейдера поверхонь «Чорнотропу». Варіанти вмикає materials.gd через #define:
// PAINT — шар олійної фарби, що лущиться; HQ — другий зразок від повторів і дрібна нормаль; PARALLAX — глибина за картою висот.
uniform sampler2D t_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_arm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_noise : hint_default_white, filter_linear_mipmap, repeat_enable;
#ifdef PARALLAX
uniform sampler2D t_disp : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float depth_m = 0.02;
#endif
uniform float inv_size = 0.5;          // 1 / розмір плитки в метрах
uniform vec3 tint = vec3(1.0);
uniform float saturation = 1.0;
uniform float normal_depth = 1.0;
uniform float rough_mul = 1.0;
uniform float rough_add = 0.0;
uniform float metal_mul = 0.0;
uniform float porous = 1.0;            // наскільки темніє від води
uniform float puddles = 0.0;           // скільки калюж на горизонталях
uniform float macro = 0.35;            // сила великих плям
uniform float flatten = 0.0;           // стирає власні плями плитки (0..1), щоб повтор не кидався в очі на великих стінах
uniform float low_lod = 7.0;           // рівень, де плитка має 8×8 крапок
uniform float grime = 0.0;             // бруд усюди, на додачу до COLOR.g
uniform float moss_all = 0.0;          // мох усюди, на додачу до COLOR.b
uniform float dust = 0.0;              // пил на верхніх гранях
uniform float spec = 0.5;
uniform float detile = 0.0;            // HQ: змішування другого зразка (лише для безладних текстур)
uniform vec3 paint_color = vec3(0.1, 0.2, 0.3);
uniform float paint_wear = 0.3;        // 0 — ціла фарба, 1 — обсипалась
uniform float paint_rough = 0.38;
uniform vec4 dry_min[8];               // коробки приміщень: туди не затікає дощ і мало світла неба
uniform vec4 dry_max[8];
uniform int dry_n = 0;
uniform float dry_dark = 0.42;
uniform float dry_fill = 0.02;         // око звикає до темряви: у приміщенні стіни ледь видно й без лампи

global uniform float wetness;
global uniform float snow_amount;

varying vec3 v_pos;
varying vec3 v_nor;
varying vec3 v_col;

float is_dry(vec3 p) {
	float d = 0.0;
	for (int i = 0; i < dry_n; i++) {
		vec3 a = step(dry_min[i].xyz, p) * step(p, dry_max[i].xyz);
		d = max(d, a.x * a.y * a.z);
	}
	return d;
}

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_nor = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_col = COLOR.rgb;
	// меш без кольору вершин приходить білим: тоді бруду й моху нема
	if (COLOR.g + COLOR.b > 1.99) { v_col = vec3(COLOR.r, 0.0, 0.0); }
}

void fragment() {
	vec3 wn = normalize(FRONT_FACING ? v_nor : -v_nor);
	float up = wn.y;
	vec2 uv = UV * inv_size;
	// світові координати для плям: на стінах уздовж стіни й угору, на підлозі xz
	vec2 wall = vec2(v_pos.x * wn.z - v_pos.z * wn.x, -v_pos.y);
	float flat_f = step(0.7, abs(up));
	vec2 suv = mix(wall, v_pos.xz, flat_f);
	vec4 nbig = texture(t_noise, suv * 0.043);
	vec4 nmid = texture(t_noise, suv * 0.31 + 0.37);

	#ifdef PARALLAX
	float dist = length(VERTEX);
	if (dist < 9.0) {
		vec3 vt = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), dot(VIEW, NORMAL));
		vec2 sh = vec2(-vt.x, vt.y) / max(vt.z, 0.3) * depth_m * inv_size * smoothstep(9.0, 5.0, dist);
		float h = 1.0;
		float ph = 1.0;
		float s = texture(t_disp, uv).r;
		float ps = s;
		vec2 gx = dFdx(uv);
		vec2 gy = dFdy(uv);
		for (int i = 0; i < 12; i++) {
			if (s >= h) { break; }
			ps = s;
			ph = h;
			h -= 1.0 / 12.0;
			s = textureGrad(t_disp, uv + sh * (1.0 - h), gx, gy).r;
		}
		float w = clamp((ph - ps) / max((ph - ps) + (s - h), 0.0001), 0.0, 1.0);
		uv += sh * (1.0 - mix(ph, h, w));
	}
	#endif

	vec3 c = texture(t_color, uv).rgb;
	vec3 nm = texture(t_normal, uv).rgb;
	vec3 arm = texture(t_arm, uv).rgb;
	#ifdef HQ
	if (detile > 0.0) {	// другий зразок в іншому масштабі: ховає повтори
		float m = smoothstep(0.4, 0.62, nmid.r * 0.5 + nbig.g * 0.5) * detile;
		c = mix(c, texture(t_color, uv * 0.71 + vec2(0.31, 0.57)).rgb, m);
		nm = mix(nm, texture(t_normal, uv * 0.71 + vec2(0.31, 0.57)).rgb, m);
	}
	{
		float dn = smoothstep(4.5, 1.0, length(VERTEX));
		vec2 d = texture(t_normal, uv * 6.3 + 0.13).rg - 0.5;
		nm.rg += d * 0.4 * dn;
	}
	#endif
	float open = 1.0 - is_dry(v_pos);
	if (flatten * open > 0.0) {	// надворі, на великих стінах; обидва зразки — з найдрібніших рівнів плитки
		vec3 avg = textureLod(t_color, vec2(0.5), 12.0).rgb;
		vec3 low = textureLod(t_color, uv, low_lod).rgb;
		c *= mix(vec3(1.0), clamp(avg / max(low, vec3(0.01)), vec3(0.4), vec3(2.2)), flatten);
	}
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(vec3(lum), c, saturation) * tint;
	float rough = clamp(arm.g * rough_mul + rough_add, 0.04, 1.0);
	float metal = arm.b * metal_mul;
	float nd = normal_depth;
	float por = porous;

	float ao_v = v_col.r;

	#ifdef PAINT
	{	// фарба: облуплюється великими плямами, більше там, де бруд
		float n = nmid.g * 0.6 + texture(t_noise, suv * 1.7).g * 0.4;
		float wear = paint_wear + (nbig.r - 0.5) * 0.35 + v_col.g * 0.22;
		float p = smoothstep(wear - 0.015, wear + 0.015, n);
		float edge = smoothstep(wear - 0.06, wear, n) * (1.0 - smoothstep(wear, wear + 0.035, n));
		vec3 pc = paint_color * (0.84 + 0.32 * nmid.r) * mix(0.8, 1.12, clamp(lum * 2.0, 0.0, 1.0));
		c = mix(c * mix(1.0, 0.7, edge), pc * mix(1.0, 1.2, edge), p);
		rough = mix(rough, paint_rough + (nmid.a - 0.5) * 0.14, p);
		metal *= 1.0 - p;
		nd = mix(nd, nd * 0.5, p);
		por = mix(por, 0.2, p);
	}
	#endif

	// великі плями тону: ховають повтори, додають віку
	float mac = (nbig.r - 0.5) * 1.2 + (nmid.r - 0.5) * 0.5;
	c *= 1.0 + mac * macro * vec3(1.0, 1.0, 0.94);

	// патьоки й бруд
	float drip = texture(t_noise, vec2(suv.x * 0.45, suv.y * mix(0.11, 0.45, flat_f))).b;
	float g = clamp(v_col.g + grime, 0.0, 1.0);
	float dirt = g * smoothstep(1.0 - g, 1.45 - g, drip * 0.6 + nmid.g * 0.4);
	c = mix(c, c * vec3(0.27, 0.245, 0.21) + vec3(0.010, 0.008, 0.006), dirt * 0.9);
	rough = mix(rough, 0.92, dirt * 0.6);
	metal *= 1.0 - dirt * 0.8;

	// пил
	float dd = dust * smoothstep(0.5, 0.95, up) * (0.55 + 0.45 * nmid.r);
	c = mix(c, vec3(0.20, 0.185, 0.16), dd * 0.75);
	rough = mix(rough, 0.95, dd);

	// мох і вогкість
	float ms = clamp(v_col.b + moss_all, 0.0, 1.0);
	float moss = ms * smoothstep(1.0 - ms * 0.9, 1.25 - ms * 0.85, nmid.g * 0.7 + nmid.a * 0.25 + max(up, 0.0) * 0.12);
	moss = clamp(moss * 1.4, 0.0, 1.0);
	c = mix(c, mix(vec3(0.030, 0.040, 0.012), vec3(0.105, 0.115, 0.034), clamp(nmid.a * (0.4 + lum), 0.0, 1.0)), moss * 0.9);
	rough = mix(rough, 0.96, moss);
	metal *= 1.0 - moss;
	nd = mix(nd, nd * 1.25, moss);

	// вода: темнішає, блищить, на рівному стоять калюжі
	float wet = wetness * open * smoothstep(-0.55, 0.45, up) * mix(1.0, 0.45, moss) * smoothstep(0.05, 0.55, ao_v);
	wet = max(wet, v_col.b * 0.5 * (1.0 - moss));
	c *= mix(1.0, 0.55, wet * por * 0.85);
	rough = mix(rough, rough * mix(0.8, 0.5, por), wet * 0.9);
	float hgt = lum * 0.6 + arm.r * 0.25;
	float pd = 0.0;
	if (puddles > 0.0) {
		float lvl = puddles * wetness * open;
		float pn = nbig.r * 0.6 + nmid.r * 0.4 - (hgt - 0.35) * 0.18;
		pd = smoothstep(1.0 - lvl * 0.62, 1.10 - lvl * 0.62, pn) * smoothstep(0.965, 0.995, up);
		c = mix(c, c * vec3(0.42, 0.40, 0.36), pd);
		rough = mix(rough, 0.035, pd);
		nd *= 1.0 - pd * 0.96;
		metal *= 1.0 - pd;
	}

	// перший сніг
	if (snow_amount > 0.001) {
		float s_up = smoothstep(0.3, 0.8, up + (nm.g - 0.5) * 0.35);
		float sn = s_up * open * smoothstep(1.0 - snow_amount, 1.2 - snow_amount * 0.8, nmid.g * 0.22 + nmid.r * 0.30 + nbig.r * 0.30 + nmid.a * 0.10 + hgt * 0.15) * (1.0 - pd);
		c = mix(c, vec3(0.62, 0.66, 0.71) * (0.88 + 0.24 * nmid.a), sn * 0.95);
		rough = mix(rough, 0.86, sn);
		metal *= 1.0 - sn;
		nd *= 1.0 - sn * 0.6;
	}

	float ao = clamp(arm.r * ao_v * mix(dry_dark, 1.0, open), 0.0, 1.0);
	ALBEDO = clamp(c, 0.0, 1.0);
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = nd;
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	METALLIC = metal;
	SPECULAR = spec * smoothstep(-0.1, 0.8, ao);
	AO = ao;
	AO_LIGHT_AFFECT = 0.25;
	EMISSION = c * vec3(0.85, 1.0, 1.15) * (dry_fill * (1.0 - open) * arm.r * (0.3 + 0.7 * ao_v));
}
