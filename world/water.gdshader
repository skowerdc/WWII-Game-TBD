shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 a = texture(noise, UV * vec2(1.4, 0.7) + vec2(0.0, -TIME * 0.05)).rg, b = texture(noise, wp.xz * 0.13 + TIME * 0.012).gr;
	vec2 n = (a + b - 1.0);
	float e = smoothstep(0.0, 0.32, UV.x) * smoothstep(1.0, 0.68, UV.x);
	ALBEDO = mix(vec3(0.17, 0.27, 0.22), vec3(0.07, 0.19, 0.22), e) + vec3(0.07, 0.09, 0.09) * smoothstep(-0.3, 0.5, n.x + n.y * 0.5) + vec3(0.10, 0.10, 0.08) * (1.0 - smoothstep(0.0, 0.10, abs(e - 0.35))) * 0.6;
	ALPHA = mix(0.72, 0.93, e); ROUGHNESS = 0.2; SPECULAR = 0.6;
	NORMAL = normalize((VIEW_MATRIX * vec4(n.x * 0.22, 1.0, n.y * 0.22, 0.0)).xyz);
}
