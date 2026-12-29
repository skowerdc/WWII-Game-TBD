shader_type spatial;
// Rising smoke column: each instance is one lit puff on a looping path. Colours follow the time of day.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D tex : filter_linear_mipmap;
global uniform vec3 sky_light; global uniform vec3 sun_light; global uniform float wind_push;
varying float life; varying float heat; varying vec2 cell;
void vertex() {
	float id = INSTANCE_CUSTOM.x; life = fract(id + TIME * 0.030);
	float h = life * 38.0; vec3 o = MODEL_MATRIX[3].xyz + vec3(h * h * 0.011 * wind_push + h * 0.10 + sin(id * 40.0 + TIME * 0.3) * (0.2 + life * 2.4), h, h * -0.10 + cos(id * 23.0) * (0.2 + life * 1.8));
	float s = mix(1.5, 9.0, pow(life, 0.65)); float a = (fract(id * 7.7) - 0.5) * 1.1 + TIME * 0.03 * (id - 0.5); float flip = fract(id * 13.3) > 0.5 ? -1.0 : 1.0;
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * s; q.x *= flip;
	vec3 w = o + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; heat = smoothstep(0.13, 0.0, life); cell = floor(vec2(fract(id * 3.1) * 2.0, fract(id * 5.3) * 2.0));
}
void fragment() {
	vec4 c = texture(tex, (clamp(UV, 0.01, 0.99) + cell) * 0.5);
	float l = mix(c.r, floor(c.r * 4.0 + 0.5) / 4.0, 0.45); float alb = mix(0.10, 0.42, life);
	ALBEDO = alb * (sky_light * (0.45 + 0.55 * l) + sun_light * l * l) + vec3(1.0, 0.24, 0.02) * heat * heat * (1.25 - l);
	ALPHA = c.a * smoothstep(0.0, 0.05, life) * pow(1.0 - life, 1.1) * 0.86;
}
