shader_type spatial;
// Standing flame card, turns around the upright axis to face the camera.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable; varying float id;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; id = fract(o.x * 0.37 + o.z * 0.71); vec3 f = CAMERA_POSITION_WORLD - o; f.y = 0.0; f = normalize(f + 0.0001); vec3 r = vec3(f.z, 0.0, -f.x); float s = length(MODEL_MATRIX[0].xyz);
	vec3 w = o + (r * VERTEX.x + vec3(0.0, 1.0, 0.0) * VERTEX.y) * s; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}
void fragment() {
	vec2 u = UV; float y = 1.0 - u.y; float t = TIME * 1.15 + id * 20.0;
	float n = texture(noise, vec2(u.x * 0.42 + id, u.y * 0.36 + t * 0.62)).r * 0.62 + texture(noise, vec2(u.x * 1.1 - id, u.y * 0.8 + t * 1.05)).g * 0.38;
	float x = abs(u.x - 0.5 + (n - 0.5) * 0.34 * y) * 2.0; float body = 1.0 - x / mix(0.86, 0.22, pow(y, 0.85)); float h = body * 1.25 + (n - 0.5) * 2.1 - y * 1.05 + 0.12; h *= smoothstep(0.0, 0.10, y + 0.04);
	h = clamp(h, 0.0, 1.0); h = mix(h, floor(h * 4.0 + 0.5) / 4.0, 0.55);
	vec3 c = mix(vec3(0.55, 0.06, 0.0), vec3(1.0, 0.27, 0.0), smoothstep(0.05, 0.35, h)); c = mix(c, vec3(1.0, 0.62, 0.08), smoothstep(0.35, 0.7, h)); c = mix(c, vec3(1.0, 0.93, 0.55), smoothstep(0.75, 1.0, h));
	float a = smoothstep(0.02, 0.16, h); ALBEDO = c * a; ALPHA = a * 0.88;
}
