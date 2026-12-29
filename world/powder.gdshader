shader_type spatial;
// Gun smoke hanging over a fight. One soft card per patch; Atmosphere feeds position and thickness from Weather.powder.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D tex : filter_linear_mipmap; uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable; uniform int level = 2;
global uniform vec3 sky_light; global uniform vec3 sun_light;
varying float thick; varying vec2 cell; varying float near;
void vertex() {
	float id = INSTANCE_CUSTOM.x; thick = INSTANCE_CUSTOM.y; vec3 o = MODEL_MATRIX[3].xyz + vec3(sin(TIME * 0.13 + id * 40.0), 0.25 * sin(TIME * 0.2 + id * 9.0), cos(TIME * 0.11 + id * 23.0)) * 0.9;
	float s = mix(4.2, 7.0, clamp(thick, 0.0, 1.0)); float a = id * 6.28 + TIME * 0.025 * (id - 0.5); vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * vec2(s * 1.25, s * 0.85);
	vec3 w = o + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y; near = distance(CAMERA_POSITION_WORLD, o); VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; cell = floor(vec2(fract(id * 3.1) * 2.0, fract(id * 5.3) * 2.0));
}
void fragment() {
	vec4 c = texture(tex, (clamp(UV, 0.01, 0.99) + cell) * 0.5, 1.5); float a = c.a * c.a * smoothstep(0.5, 0.18, length(UV - 0.5)) * (1.0 - exp(-thick * 3.2)) * 0.80 * smoothstep(0.8, 3.5, near);
	if (level > 0) { float d = texture(depth_tex, SCREEN_UV).r; vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0); a *= smoothstep(0.0, 1.6, VERTEX.z - v.z / v.w); }
	vec3 L = 0.60 * (sky_light * 0.95 + sun_light * (0.16 + 0.42 * c.r * c.r)); ALBEDO = mix(vec3(dot(L, vec3(0.3, 0.59, 0.11))), L, 0.30); ALPHA = a * (near > 45.0 ? 0.62 : 1.0);
}
