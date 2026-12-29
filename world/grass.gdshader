shader_type spatial;
// One shared 16 m tile of tufts; height and density come from maps, so all tiles use the same MultiMesh.
render_mode cull_disabled, specular_disabled, shadows_disabled;
stencil_mode write, 1;   // the ink pass skips grass
uniform sampler2D blades : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D splat : filter_linear, repeat_disable;
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform int channel = 2;
uniform vec2 size = vec2(0.80, 0.42);
uniform vec4 tint : source_color = vec4(1.0);
uniform float reach = 60.0;
varying vec3 shade;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec2 uv = (o.xz + 250.0) / 500.0;
	float d = texture(splat, uv)[channel]; float rnd = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float far = distance(o.xz, CAMERA_POSITION_WORLD.xz);
	vec4 pn = texture(noise, o.xz / 23.0);
	float k = step(rnd * 0.55 + 0.05, d) * mix(0.42, 1.0, smoothstep(0.2, 0.95, d)) * mix(0.55, 1.3, smoothstep(0.35, 0.65, pn.r)) * smoothstep(reach, reach * 0.75, far) * mix(0.55, 1.3, fract(rnd * 7.3));
	vec3 v = VERTEX * vec3(size.x, size.y, size.x) * k;
	vec4 n = texture(noise, o.xz / 53.0), n2 = texture(noise, o.xz / 11.0);
	vec2 sway = vec2(sin(TIME * 1.7 + o.x * 0.5 + o.z * 0.3), cos(TIME * 1.4 + o.z * 0.45)) * 0.10 * VERTEX.y * VERTEX.y * size.y;
	vec3 w = (MODEL_MATRIX * vec4(v, 1.0)).xyz; w.xz += sway;
	w.y += texture(heights, (o.xz + 250.5) / 501.0).r - 0.03;
	if (k < 0.05) w = vec3(o.x, -50.0, o.z);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	shade = mix(vec3(0.80, 0.86, 0.84), vec3(1.08, 1.00, 0.92), smoothstep(0.25, 0.75, n.b * 0.7 + n2.r * 0.3)) * tint.rgb * mix(vec3(1.0), vec3(1.10, 1.00, 0.86), step(0.86, fract(rnd * 17.7)) * float(channel == 2));
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
}
void fragment() {
	vec4 c = texture(blades, UV); ALBEDO = c.rgb * shade; ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = 0.4; ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
