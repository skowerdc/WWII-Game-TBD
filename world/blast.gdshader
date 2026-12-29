shader_type spatial;
// Fireball: 16 pre-rendered frames of a rolling cloud (light, heat, density), coloured here so it glows, then turns to smoke.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D tex : filter_linear_mipmap;
global uniform vec3 sky_light; global uniform vec3 sun_light;
uniform float age = 0.0; uniform float flip = 1.0;
vec4 cell(float f, vec2 uv) { return texture(tex, (clamp(uv, 0.01, 0.99) + vec2(mod(f, 4.0), floor(f / 4.0))) * 0.25); }
void vertex() { vec3 o = MODEL_MATRIX[3].xyz; float s = length(MODEL_MATRIX[0].xyz); vec3 w = o + (INV_VIEW_MATRIX[0].xyz * VERTEX.x * flip + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * s; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; }
void fragment() {
	float f = clamp(age, 0.0, 0.999) * 15.0; vec4 a = mix(cell(floor(f), UV), cell(min(floor(f) + 1.0, 15.0), UV), fract(f));
	float q = clamp(a.g * 0.80 + (a.r - 0.50) * 0.85 * smoothstep(0.0, 0.15, a.g) - 0.10, 0.0, 1.0); q = mix(q, floor(q * 6.0 + 0.5) / 6.0, 0.4);
	vec3 c = mix(vec3(0.0), vec3(0.30, 0.03, 0.0), smoothstep(0.03, 0.22, q)); c = mix(c, vec3(0.95, 0.16, 0.0), smoothstep(0.20, 0.42, q)); c = mix(c, vec3(1.0, 0.36, 0.01), smoothstep(0.42, 0.68, q)); c = mix(c, vec3(1.0, 0.62, 0.10), smoothstep(0.70, 0.90, q)); c = mix(c, vec3(1.0, 0.96, 0.72), smoothstep(0.93, 1.05, q));
	ALBEDO = c * 1.1 + 0.16 * (1.0 - smoothstep(0.1, 0.4, q)) * (sky_light * (0.4 + 0.6 * a.r) + sun_light * a.r * a.r); ALPHA = a.a * (1.0 - smoothstep(0.82, 1.0, age));
}
