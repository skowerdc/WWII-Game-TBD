shader_type spatial;
// Rising smoke column: each instance is one puff on a looping path.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
varying float life; varying float heat;
void vertex() {
	float id = INSTANCE_CUSTOM.x; life = fract(id + TIME * 0.035);
	float h = life * 34.0; vec3 o = MODEL_MATRIX[3].xyz + vec3(h * 0.30 + sin(id * 40.0 + TIME * 0.3) * (0.3 + life * 2.0), h, h * -0.10 + cos(id * 23.0) * (0.3 + life * 1.5));
	float s = mix(1.3, 7.5, sqrt(life)); float a = id * 40.0 + TIME * 0.06 * (id - 0.5);
	vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy * s;
	vec3 w = o + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; heat = smoothstep(0.10, 0.0, life);
}
void fragment() {
	vec4 c = texture(tex, UV);
	ALBEDO = mix(vec3(0.055, 0.055, 0.06), vec3(0.42, 0.41, 0.38), life) * (0.5 + c.r) + vec3(0.9, 0.35, 0.08) * heat * c.a;
	ALPHA = c.a * smoothstep(0.0, 0.06, life) * pow(1.0 - life, 1.3) * 0.62;
}
