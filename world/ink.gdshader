shader_type spatial;
// Full-screen, after the solid world and before smoke and fire. Ink outlines and inked shadows; mist.gdshader then lays fog over them.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, blend_premul_alpha;
stencil_mode read, compare_not_equal, 1;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform sampler2D banks : filter_linear, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec2 drift; uniform float tile = 210.0; uniform float bank = 0.0; uniform vec3 fog_col : source_color = vec3(0.6); uniform vec3 sun_col : source_color = vec3(0.0); uniform vec3 sun_dir;
uniform float strength = 1.0; uniform vec3 ink_col : source_color = vec3(0.03, 0.025, 0.025); uniform float high = 0.0;
uniform float haze = 0.004; uniform float shade = 0.12;
uniform int level = 2;     // 0 potato .. 4 ultra
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
float lz(vec2 uv, mat4 ip) { float d = texture(depth_tex, uv).r; vec4 v = ip * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0); return min(-v.z / v.w, 900.0); }
void fragment() {
	mat4 ip = INV_PROJECTION_MATRIX; vec2 px = 1.0 / VIEWPORT_SIZE; float un = VIEWPORT_SIZE.y / 1080.0;
	float d0 = texture(depth_tex, SCREEN_UV).r; vec4 v0 = ip * vec4(vec3(SCREEN_UV, d0) * 2.0 - 1.0, 1.0); vec3 vp = v0.xyz / v0.w; float z = min(-vp.z, 900.0); bool sky = z > 520.0;
	vec3 wp = (INV_VIEW_MATRIX * vec4(vp, 1.0)).xyz; vec3 cam = INV_VIEW_MATRIX[3].xyz; vec3 ray = wp - cam; float len = length(ray); ray /= max(len, 0.001);
	// ---- ink outlines: the nearer surface gets the line, thicker close by, wobbling like a brush
	float ink = 0.0;
	if (strength > 0.01) {
		vec3 n = texture(noise, wp.xz * 0.11 + wp.y * 0.17).rgb;
		float w = clamp(mix(8.5, 62.0, high) / max(z, 1.0), 0.45, mix(1.25, 0.85, high)) * un * mix(0.7, 1.35, n.r) * min(strength, 1.4); vec2 o = px * w;
		float m = 0.0, far = 0.0; vec2 uv = SCREEN_UV;
		float a = lz(uv + vec2(o.x, 0.0), ip), b = lz(uv - vec2(o.x, 0.0), ip), c = lz(uv + vec2(0.0, o.y), ip), e = lz(uv - vec2(0.0, o.y), ip);
		// second difference ignores flat ground seen at a shallow angle
		float s1 = a + b - 2.0 * z, s2 = c + e - 2.0 * z; float th = max(0.16, z * mix(0.028, 0.006, high));
		m = max(max(a, b) - z > th ? smoothstep(th, th * 1.7, abs(s1)) : 0.0, max(c, e) - z > th ? smoothstep(th, th * 1.7, abs(s2)) : 0.0);
		if (level > 1) {
			vec2 q = o * 0.72; float f = lz(uv + q, ip), g = lz(uv - q, ip), h = lz(uv + vec2(q.x, -q.y), ip), i = lz(uv + vec2(-q.x, q.y), ip);
			m = max(m, max(f, g) - z > th ? smoothstep(th, th * 1.7, abs(f + g - 2.0 * z)) : 0.0); m = max(m, max(h, i) - z > th ? smoothstep(th, th * 1.7, abs(h + i - 2.0 * z)) : 0.0);
		}
		ink = m * (sky ? 0.0 : 0.82);
		if (level > 1 && !sky) {   // solid blacks where the picture is truly dark, with a dry-brush edge
			vec3 sc = texture(screen_tex, SCREEN_UV).rgb; float l = dot(sc, vec3(0.3, 0.59, 0.11)); float dry = texture(noise, vec2(wp.x + wp.z, wp.y * 2.0 - wp.x * 0.4 + wp.z * 0.4) * 0.9).g;
			float edge = shade * (0.55 + 0.9 * dry); ink = max(ink, smoothstep(edge, edge * 0.35, l) * 0.55 * (1.0 - smoothstep(40.0, 120.0, z) * (1.0 - high)));
		}
		ink *= clamp(strength, 0.0, 1.0);
	}
	ink *= exp(-haze * len * 0.9) * (1.0 - smoothstep(18.0, 90.0, z) * 0.7 * (1.0 - high));
	ALBEDO = ink_col * ink; ALPHA = ink;
}
