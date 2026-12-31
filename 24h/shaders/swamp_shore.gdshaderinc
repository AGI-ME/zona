// Берег болота: спільне для землі й води, щоб межа збігалася піксель у піксель і не залежала від сітки рельєфу.
// Підключати після noise_t і alb.
global uniform float storm_amount;
uniform sampler2D map_h : filter_linear, repeat_disable;     // висоти, вузол на метр
const float SWAMP_Y = -0.17;
// >0 суходіл, <0 вода; метри над водою з розмитим рельєфом і шумом
float shore_s(vec2 p, float h) {
	if (abs(h - SWAMP_Y) > 0.30) return h - SWAMP_Y;
	vec4 wa = textureLod(noise_t, p * 0.113, 0.0); vec4 wb = textureLod(noise_t, p * 0.47, 0.0);
	vec2 u = (p + (wa.ga - 0.5) * 2.2 + (wb.ga - 0.5) * 0.9 + 130.5) / 261.0;      // хитаємо самі контури, щоб не лишалося прямих країв
	const float o = 0.75 / 261.0;
	float hs = (textureLod(map_h, u + vec2(o, o * 0.4), 0.0).r + textureLod(map_h, u + vec2(-o * 0.4, o), 0.0).r
		+ textureLod(map_h, u - vec2(o, o * 0.4), 0.0).r + textureLod(map_h, u - vec2(-o * 0.4, o), 0.0).r) * 0.25;
	float n = (textureLod(noise_t, p * 0.071, 0.0).g - 0.44) * 0.30 + (textureLod(noise_t, p * 0.23, 0.0).a - 0.5) * 0.20
		+ (textureLod(noise_t, p * 0.9, 0.0).g - 0.5) * 0.13 + (textureLod(noise_t, p * 3.7, 0.0).a - 0.5) * 0.045;
	// рівний верх стежки (висота біля нуля) завжди суходіл: де можна йти, те й видно
	float k = (1.0 - smoothstep(0.20, 0.30, SWAMP_Y - h)) * (1.0 - smoothstep(0.10, 0.20, h - SWAMP_Y));
	return mix(h, hs + n, k) - SWAMP_Y;
}
// колір гладіні з ряскою; повертає вкритість (0 чиста вода)
float swamp_water(vec2 p, float dist, float depth, float wind, float snow, out vec3 col, out vec2 nn, out float ice) {
	vec4 n1 = texture(noise_t, p * 0.021);
	vec4 n2 = texture(noise_t, p * 0.31 + TIME * 0.012 * vec2(1.0, 0.6));
	vec4 n3 = texture(noise_t, p * 1.9);
	vec4 n4 = texture(noise_t, p * 0.13);
	float edge = 1.0 - smoothstep(0.0, 0.10, depth);
	float duck = smoothstep(0.55, 0.63, n1.r * 0.45 + n4.g * 0.38 + n3.g * 0.20 + edge * 0.05);      // ряска острівцями, до берега густіша
	duck *= smoothstep(0.35, 0.55, n3.a + duck * 0.3);
	// зблизька ряска розпадається на окремі листочки
	float nearq = 1.0 - smoothstep(5.0, 13.0, dist);
	vec4 n5 = texture(noise_t, p * 8.3);
	float grain = smoothstep(0.40, 0.56, n5.g * 0.6 + n5.a * 0.4);
	duck *= mix(1.0, 0.35 + 0.65 * grain, nearq);
	vec3 leaf = texture(alb, vec3(p * 0.42, 2.0)).rgb;
	float lf = smoothstep(0.60 - edge * 0.03, 0.68, n1.g * 0.55 + n3.g * 0.45) * (1.0 - duck);
	float shore = 1.0 - smoothstep(0.0, 0.22, depth);
	col = mix(vec3(0.006, 0.005, 0.003), vec3(0.027, 0.019, 0.010), shore);
	col = mix(col, vec3(0.038, 0.052, 0.017) * (0.35 + 1.2 * n3.a) * (0.6 + 0.9 * n4.a) * mix(1.0, 0.55 + 0.9 * grain, nearq), duck * 0.9);
	col = mix(col, leaf * vec3(0.68, 0.32, 0.14), lf * 0.9);
	float cover = max(duck, lf * 0.7);
	nn = (n2.ga - 0.5) * (0.03 + 0.07 * wind) + (n3.ar - 0.5) * 0.35 * cover;
	ice = smoothstep(0.25, 0.9, snow * (0.6 + 0.8 * n1.g));
	col = mix(col, vec3(0.42, 0.46, 0.48), ice * 0.5);
	return cover;
}
// Що відбиває мокра гладінь болота: стіна лісу довкола, а в просвітах притлумлене небо.
const float FOREST_DARKNESS = 0.80; // До 1.0 — темніший ліс у воді.
const float FOREST_HEIGHT = 14.0;   // Метри. Підняти, щоб крони затулили більше неба.
const float SKY_STRENGTH = 0.32;    // Частка світла неба в просвітах. Зменшити, якщо сліпить.

vec4 swamp_reflection(vec2 p, vec3 ray, float cover) {
	// Коло навколо трьох плес із swampness(). Дальній перетин за азимутом променя.
	vec2 offset = p - vec2(-102.0, 16.0);
	float horizontal = max(length(ray.xz), 0.001);
	vec2 dir = ray.xz / horizontal;
	float b = dot(offset, dir);
	float dist = sqrt(max(0.0, b * b + 50.0 * 50.0 - dot(offset, offset))) - b;
	// На заході плесо обривається біля стіни дерев із Foliage._wall().
	if (dir.x < -0.001) dist = min(dist, (p.x + 121.0) / -dir.x);
	dist = max(dist, 2.0);
	vec2 bank = p + dir * dist;
	float height = ray.y * dist / horizontal;

	// Координата на березі фіксує стовбури у світі, брижі рухають сам промінь.
	vec4 trees = texture(noise_t, bank * 0.035);
	vec4 twigs = texture(noise_t, bank * 0.14 + vec2(0.0, height * 0.018));
	float crown = FOREST_HEIGHT * (0.40 + trees.g * 0.85 + twigs.a * 0.35);
	float above = smoothstep(crown - 0.9, crown + 0.9, height);
	float trunks = smoothstep(0.58, 0.68, trees.a);
	float gaps = 1.0 - smoothstep(0.29, 0.42, trees.g * 0.45 + trees.a * 0.55);
	float sky = mix(gaps * (1.0 - trunks) * 0.65, 1.0, above) * (1.0 - cover);
	vec3 haze = mix(vec3(0.325, 0.375, 0.295), vec3(0.35, 0.19, 0.118), storm_amount);
	vec3 forest = haze * (1.0 - FOREST_DARKNESS) * (0.45 + trees.r) * (1.0 - 0.75 * trunks);
	return vec4(forest * (1.0 - sky), 1.0 - SKY_STRENGTH * sky);
}
