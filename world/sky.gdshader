shader_type sky;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 top : source_color = vec3(0.30, 0.52, 0.70);
uniform vec3 horizon : source_color = vec3(0.98, 0.90, 0.72);
void sky() {
	float y = max(EYEDIR.y, 0.0);
	vec3 c = mix(horizon, top, pow(smoothstep(0.0, 0.75, y), 0.6));
	vec2 p = EYEDIR.xz / (y + 0.18);
	float n = texture(noise, p * 0.045 + TIME * 0.0003).r * 0.72 + texture(noise, p * 0.13 + 0.3).g * 0.28;
	float cl = smoothstep(0.52, 0.80, n) * smoothstep(0.02, 0.22, y);
	c = mix(c, mix(vec3(0.76, 0.76, 0.72), vec3(1.15, 1.08, 0.92), smoothstep(0.80, 0.50, n)), cl * 0.62);
	float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	c += vec3(1.0, 0.82, 0.5) * (pow(s, 400.0) * 1.5 + pow(s, 12.0) * 0.14);
	COLOR = EYEDIR.y < 0.0 ? mix(horizon, vec3(0.35, 0.36, 0.28), smoothstep(0.0, -0.3, EYEDIR.y)) : c;
}
