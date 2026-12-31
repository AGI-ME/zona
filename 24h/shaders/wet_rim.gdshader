shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
// Мокрий полиск потопленого: здалеку відділяє його від темної води, зблизька зникає.
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.2);
	float up = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.6 + 0.4, 0.0, 1.0);	// світить лише небо
	float far = smoothstep(5.0, 15.0, length(VERTEX));
	ALBEDO = vec3(0.30, 0.37, 0.36) * rim * up * mix(0.10, 0.85, far);
	ALPHA = 1.0;
}
