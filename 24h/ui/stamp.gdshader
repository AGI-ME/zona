shader_type canvas_item;
// Ціла марка: зубчики, білі береги, картинка «друкується» — трохи вицвіла, з зерном і тонким растром.
uniform vec2 size_px = vec2(492.0, 338.0);
uniform vec3 tone : source_color = vec3(0.3, 0.25, 0.2);
uniform sampler2D paper_tex : filter_linear_mipmap, repeat_enable;
uniform float seed = 0.0;
uniform float lit = 0.0;
varying vec2 lp;

void vertex() { lp = UV; }

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }

void fragment() {
	vec2 p = lp * size_px;
	// зубчики: ціле число дірок на кожен бік
	vec2 n = round(size_px / 20.0);
	vec2 stp = size_px / n;
	float d = 1e6;
	vec2 near = (floor(p / stp) + 0.5) * stp;
	float r = 5.8 + 0.7 * (hash(floor(p / stp) + seed) - 0.5);
	d = min(d, length(vec2(p.x - near.x, p.y)) - r);
	d = min(d, length(vec2(p.x - near.x, p.y - size_px.y)) - r);
	d = min(d, length(vec2(p.x, p.y - near.y)) - r);
	d = min(d, length(vec2(p.x - size_px.x, p.y - near.y)) - r);
	float aa = fwidth(p.x) * 0.8;
	float mask = smoothstep(-aa, aa, d);
	// папір
	vec3 pap = texture(paper_tex, p / 900.0 + vec2(seed * 0.31, seed * 0.17)).rgb;
	vec3 col = mix(vec3(0.93, 0.90, 0.82), pap, 0.75) * (1.0 + 0.05 * lit);
	// вікно картинки 16:9
	vec2 a = vec2(27.0, 24.0);
	vec2 b = size_px - vec2(27.0, 68.0);
	vec2 q = (p - a) / (b - a);
	vec2 e2 = min(p - a, b - p);
	float edge = min(e2.x, e2.y);
	float wob = (hash(floor(p * 0.6)) - 0.5) * 0.7;
	float inside = smoothstep(-0.7, 0.7, edge + wob);
	// зберегти пропорції картинки
	vec2 ts = 1.0 / TEXTURE_PIXEL_SIZE;
	float want = (b.x - a.x) / (b.y - a.y);
	float have = ts.x / ts.y;
	vec2 uv = q - 0.5;
	if (have > want) uv.x *= want / have; else uv.y *= have / want;
	vec3 pic = texture(TEXTURE, clamp(uv + 0.5, 0.0, 1.0)).rgb;
	float l = dot(pic, vec3(0.3, 0.59, 0.11));
	// дві фарби: темна — тон марки, світла — папір
	vec3 duo = mix(tone * 0.32, vec3(0.97, 0.93, 0.83), smoothstep(0.0, 0.95, l));
	pic = mix(pic, duo, 0.42 - 0.12 * lit);
	pic = pic * 0.93 + 0.045;
	vec2 g = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 1.35;
	float dots = sin(g.x) * sin(g.y);
	pic *= 1.0 + 0.055 * dots * (1.0 - abs(l - 0.45));
	pic *= 0.96 + 0.08 * hash(floor(p) + seed);
	col = mix(col, pic * mix(vec3(1.0), pap * 1.1, 0.35), inside);
	// тонка рамка
	float fr = smoothstep(1.4, 0.4, abs(edge + 4.0) );
	col = mix(col, tone * 0.7, fr * 0.8);
	// край паперу темніший
	float ed = min(min(p.x, size_px.x - p.x), min(p.y, size_px.y - p.y));
	col *= mix(0.86, 1.0, smoothstep(0.0, 12.0, ed));
	COLOR = vec4(col, mask * COLOR.a);
}
