shader_type sky;
// Лише для відбиттів і розсіяного світла; змінюється рідко
uniform vec3 c_top; uniform vec3 c_hor; uniform vec3 c_gnd; uniform vec3 sun_col; uniform vec3 sdir = vec3(0.0,1.0,0.0);
void sky() {
	float y = EYEDIR.y;
	vec3 c = mix(c_hor, c_top, smoothstep(0.0, 0.6, y));
	c = mix(c, c_gnd, smoothstep(0.0, -0.25, y));
	float s = max(dot(EYEDIR, sdir), 0.0);
	COLOR = c + sun_col*(pow(s, 12.0)*0.4 + pow(s, 90.0)*1.2);
}
