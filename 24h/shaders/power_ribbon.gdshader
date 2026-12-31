shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;

// Перша вісь задає відрізок, друга — півширину. Тримати ребро поперек погляду.
void vertex() {
	vec3 delta = mat3(VIEW_MATRIX) * MODEL_MATRIX[0].xyz;
	vec3 pos = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	vec3 across = cross(delta, pos);
	across /= max(length(across), 0.000001);
	VERTEX = pos + VERTEX.x * delta + VERTEX.y * across * INSTANCE_CUSTOM.x;
}

void fragment() {
	float edge = abs(UV.y * 2.0 - 1.0);
	ALBEDO = COLOR.rgb * (1.0 + 1.7 * (1.0 - smoothstep(0.0, 0.3, edge)));
	float tail = COLOR.r > COLOR.b ? 1.0 - smoothstep(0.1, 1.0, UV.x) : 1.0;
	ALPHA = COLOR.a * (1.0 - smoothstep(0.25, 1.0, edge)) * tail;
}
