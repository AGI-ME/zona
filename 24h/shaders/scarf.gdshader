// Сірий плетений шарф: резинка вздовж, ряди петель упоперек, дві темні смуги біля країв.
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform bool ring = false;     // виток на шиї: петлі йдуть уздовж кільця
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float rows = at.y * 118.0;
	float cols = UV.x * 1.0 + at.x * 150.0;
	if (ring) { rows = UV.x * 90.0; cols = UV.y * 26.0; }
	float stitch = abs(sin(rows * 3.14159 + abs(fract(cols * 0.5) - 0.5) * 5.0));
	float near = 1.0 - smoothstep(0.35, 0.9, fwidth(rows) + fwidth(cols));
	float band = smoothstep(0.004, 0.0, abs(at.y + 0.56) - 0.022) + smoothstep(0.004, 0.0, abs(at.y + 0.62) - 0.009);
	float worn = 0.85 + 0.15 * sin(at.y * 23.0 + sin(at.x * 61.0) * 2.0);
	vec3 wool = mix(vec3(0.2, 0.205, 0.215), vec3(0.05, 0.047, 0.05), clamp(band, 0.0, 1.0));
	if (ring) wool = vec3(0.105, 0.108, 0.115);
	ALBEDO = wool * worn * mix(0.78, mix(0.45, 1.05, stitch), near) * mix(0.55, 1.0, COLOR.r);
	ROUGHNESS = 1.0;
	AO = 0.7;
	AO_LIGHT_AFFECT = 0.35;
}
