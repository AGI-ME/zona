shader_type spatial;
render_mode cull_disabled, diffuse_lambert;

global uniform float wind_strength;
global uniform float wetness;
uniform vec2 flight;
uniform float fall = -1.0;
uniform float roof = 3.76;
varying flat vec2 print_data;

vec2 direction(float a) {
	return vec2(cos(a), sin(a));
}

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float t = flight.x;
	float phase = r.x * TAU;
	float a = phase + t * (0.62 + 0.5 * r.w) + 0.27 * sin(t * 1.9 + phase);
	float h = fract(r.y + (t + 0.23 * sin(t * 2.1 + phase)) * (0.058 + 0.047 * r.z));
	float y = 0.14 + 12.86 * h;
	float open_air = smoothstep(4.05, 9.5, y);
	float radius = (0.28 + 0.52 * r.w + 0.10 * sin(2.4 * t + phase) + 0.18 * flight.y)
		* (1.0 + open_air * (2.12 + 0.44 * flight.y));
	vec2 pos = direction(a) * radius;
	float scale = smoothstep(0.0, 0.045, h) * (1.0 - smoothstep(0.83, 1.0, h));
	// Притиснуті до штукатурки з боку зали.
	bool pinned = INSTANCE_ID % 7 == 0;
	if (pinned) {
		pos = direction(-0.39 + r.x * 3.92) * (1.87 + 0.78 * r.y + 0.04 * sin(t * 9.0 + phase));
		y = 3.31 + 0.08 * r.z + 0.035 * sin(t * 11.0 + phase);
		scale = 1.0;
	}
	float flutter = t;
	float flatness = 0.0;
	if (fall >= 0.0) {
		float f = min(1.0, fall / (5.0 + 2.0 * r.w));
		float sink = f * f * (2.0 - f);
		float sweep = smoothstep(0.0, 0.6, f);
		float sway = sin(f * PI) * sin(f * 19.0 + phase);
		float ground = 0.0;
		vec2 landing;
		if (y > 7.3 && r.z > 0.65) {
			// Спершу перелетіти карниз, тоді опуститися на траву.
			landing = vec2(r.x * 7.8 - 3.9, 4.5 + 1.9 * r.y);
			ground = -0.12;
			sweep = smoothstep(0.0, 0.42, f);
		} else if (y > 5.0 && (radius > 1.19 || r.z > 0.48)) {
			landing = direction(a) * (2.32 + 0.7 * r.x);
			ground = roof;
		} else {
			landing = vec2(4.7 * r.x - 2.6, 2.9 * r.z - 0.65);
			if (!pinned) {
				pos *= 1.0 - 0.55 * smoothstep(0.0, 0.24, f);
				sweep = smoothstep(0.0, 0.98, 1.0 - min(1.0, y * (1.0 - sink) / min(y, 3.25)));
			}
		}
		pos = mix(pos, landing, sweep) + direction(phase) * sway * 0.27;
		y = mix(y, ground + 0.009 + 0.012 * r.w, sink);
		flutter += f * (5.0 + 2.0 * r.w);
		flatness = smoothstep(0.78, 1.0, f);
		if (fract(r.y * 5.17 + r.x) > 0.38) { scale *= 1.0 - smoothstep(0.69, 1.0, f); }
	}
	// На розвилці тонке ребро зникає між пікселями. Збільшуємо лише силует над дахом.
	float far_view = smoothstep(13.0, 31.0, distance(CAMERA_POSITION_WORLD, NODE_POSITION_WORLD));
	scale *= 1.0 + 0.72 * far_view * smoothstep(3.9, 5.5, y);
	float kind = mod(float(INSTANCE_ID), 3.0);
	vec2 size = kind < 0.5 ? vec2(0.254, 0.128) : (kind < 1.5 ? vec2(0.19, 0.134) : vec2(0.243, 0.344));
	float pitch = 0.55 + 1.16 * sin(phase + flutter * (1.4 + r.z)) + (0.13 + 0.15 * wind_strength) * sin(flutter * 6.3 + a);
	if (pinned) { pitch = mix(1.57 + 0.21 * sin(11.0 * t + a), pitch, smoothstep(0.0, 0.65, fall)); }
	vec2 tilt = direction(mix(pitch, PI * 0.5, flatness));
	vec2 yaw = direction(a + phase + flutter * (r.y - 0.48) * 2.3);
	vec3 right = vec3(yaw.x, 0.0, yaw.y);
	vec3 up = vec3(-yaw.y * tilt.y, tilt.x, yaw.x * tilt.y);
	vec3 face = cross(right, up);
	float bend = (0.016 + 0.009 * sin(8.0 * flutter + phase)) * (1.0 - flatness);
	vec2 paper = VERTEX.xy * size;
	vec3 offset = right * paper.x + up * paper.y + face * (bend * abs(VERTEX.x * 2.0));
	VERTEX = vec3(pos.x, y, pos.y) + offset * scale * (0.91 + 0.26 * r.z);
	NORMAL = normalize(face - right * paper.x * bend * 68.0);
	print_data = vec2(kind, r.w);
}

void fragment() {
	vec2 uv = UV;
	float kind = print_data.x;
	vec3 paper = mix(vec3(0.27, 0.26, 0.225), vec3(0.78, 0.765, 0.70), print_data.y);
	float stain = smoothstep(0.6, 1.0, uv.y + 0.08 * sin(uv.x * 14.0 + print_data.y * 8.0));
	paper *= 1.0 - stain * 0.26;
	if (kind < 1.5) {
		vec2 edge = abs(uv - vec2(0.84, 0.2));
		float stamp = smoothstep(0.0, 0.014, min(0.084 - edge.x, 0.12 - edge.y));
		paper *= mix(vec3(1.0), vec3(0.75, 0.46, 0.41), stamp);
		if (kind < 0.5 && !FRONT_FACING) {
			paper *= 0.78 + 0.22 * smoothstep(0.0, 0.024, abs(uv.y + abs(uv.x - 0.5) - 0.56));
		}
	}
	float lines = kind > 1.5 ? 14.0 : 3.0;
	vec2 block = abs(uv - vec2(0.56, 0.57));
	if (block.x < 0.29 && block.y < (kind > 1.5 ? 0.31 : 0.108)) {
		paper *= 0.90 + 0.10 * sin(uv.y * lines * 9.0);
	}
	ALBEDO = paper;
	BACKLIGHT = paper * 0.21;
	ROUGHNESS = 0.68 - 0.28 * wetness + 0.08 * stain;
	SPECULAR = 0.24;
}
