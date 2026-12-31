shader_type spatial;
// Іскра перед ударом блискавки: тонка зламана нитка, що біжить угору. Біля самих очей гасне.
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying float v_fade;
varying flat float v_id;
void vertex() {
	v_id = float(INSTANCE_ID);
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - at;
	float dist = length(to);
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 right = normalize(cross(up, to / max(dist, 0.001)));
	float h = VERTEX.y * length(MODEL_MATRIX[1].xyz);
	float step_ = floor((UV.y * 5.0) + 0.001);
	float jag = (fract(sin(dot(vec2(step_, v_id + floor(TIME * 24.0)), vec2(12.99, 78.23))) * 43758.5) - 0.5) * 0.045;
	// Удалині не тонша за піксель, зблизька не товща за нитку.
	float w = max(0.0035, dist * 0.0007) * (1.0 - UV.y * 0.7);
	vec3 p = at + up * h + right * (sign(UV.x - 0.5) * w + jag);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	v_fade = smoothstep(0.7, 1.9, dist);
}
void fragment() {
	float blink = step(0.35, fract(sin(v_id * 7.13 + floor(TIME * 18.0) * 3.7) * 917.3));
	ALBEDO = vec3(0.55, 0.85, 1.35) * v_fade * blink * smoothstep(1.0, 0.6, UV.y) * smoothstep(0.0, 0.15, UV.y) * 1.6;
}
