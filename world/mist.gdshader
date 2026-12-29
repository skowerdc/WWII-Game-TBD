shader_type spatial;
// Drifting fog banks near the ground. Same pattern and numbers as Weather.density(), so what hides here also hides from the AI.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, blend_premul_alpha;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D banks : filter_linear, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec2 drift; uniform float tile = 210.0; uniform float bank = 0.0; uniform vec3 fog_col : source_color = vec3(0.6); uniform vec3 sun_col : source_color = vec3(0.0); uniform vec3 sun_dir;
uniform float strength = 1.0; uniform vec3 ink_col : source_color = vec3(0.03, 0.025, 0.025); uniform float high = 0.0;
uniform float haze = 0.004; uniform float shade = 0.12;
uniform int level = 2;     // 0 potato .. 4 ultra
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	float d0 = texture(depth_tex, SCREEN_UV).r; vec4 v0 = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d0) * 2.0 - 1.0, 1.0); vec3 vp = v0.xyz / v0.w; vp *= min(900.0 / max(-vp.z, 0.001), 1.0);
	vec3 wp = (INV_VIEW_MATRIX * vec4(vp, 1.0)).xyz; vec3 cam = INV_VIEW_MATRIX[3].xyz; vec3 ray = wp - cam; float len = length(ray); ray /= max(len, 0.001);
	// ---- fog banks: only the slab near the ground holds fog
	float od = 0.0;
	if (bank > 0.002) {
		float top = 22.0, t0 = 0.0, t1 = min(len, 420.0);
		if (abs(ray.y) > 0.001) { float ta = (top - cam.y) / ray.y; if (ray.y < 0.0) t0 = max(t0, ta); else t1 = min(t1, cam.y < top ? max(ta, 0.0) : 0.0); }
		if (t1 > t0) {
			int N = level < 1 ? 6 : level < 3 ? 9 : 16; float j = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))); float prev = 0.0;
			for (int i = 0; i < N; i++) {   // steps grow with distance
				float f1 = (float(i) + 1.0) / float(N); f1 *= f1; float s = t0 + (t1 - t0) * mix(prev, f1, j); vec3 p = cam + ray * s;
				float k = smoothstep(0.52, 0.64, texture(banks, (p.xz + drift) / tile).r + (level > 1 ? (texture(noise, p.xz * 0.012 + drift * 0.010 + p.y * 0.03).b - 0.5) * 0.10 : 0.0));
				od += k * exp(-max(p.y - 7.0, 0.0) / 5.0) * (f1 - prev) * (t1 - t0); prev = f1;
			}
			od *= bank;
		}
	}
	float fa = 1.0 - exp(-od);
	ALBEDO = (fog_col + sun_col * pow(max(dot(ray, sun_dir), 0.0), 6.0) * 0.5) * fa; ALPHA = fa;
}
