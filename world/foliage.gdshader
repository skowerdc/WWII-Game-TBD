shader_type spatial;
// Trees, bushes and hedges: one atlas, alpha cut, small wind sway, light shining through leaves.
render_mode cull_disabled, specular_disabled, diffuse_lambert_wrap;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wind = 1.0;
varying float leaf;
varying float solid;
varying float tone;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 o = MODEL_MATRIX[3].xyz;
	solid = (UV.x > 0.5 && UV.y > 0.5) ? 1.0 : 0.0; leaf = (solid > 0.5 && UV.x < 0.75) ? 0.0 : 1.0;
	tone = fract(sin(dot(floor(o.xz * 2.0), vec2(12.98, 78.23))) * 4375.85);
	float s = leaf * wind * smoothstep(0.3, 5.0, VERTEX.y);
	VERTEX.xz += vec2(sin(TIME * 1.3 + w.x * 0.35 + w.z * 0.2), cos(TIME * 1.1 + w.z * 0.4)) * 0.09 * s;
	VERTEX.xy += sin(TIME * 4.0 + w.yz * 2.3) * 0.014 * leaf * wind;
}
void fragment() {
	vec4 c = texture(atlas, UV);
	vec3 g = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	c.a *= mix(1.0, smoothstep(0.10, 0.26, abs(dot(g, normalize(VERTEX)))), 1.0 - solid);   // hide cards seen edge-on, they look like stray blades
	ALBEDO = c.rgb * COLOR.rgb * mix(vec3(1.22, 1.30, 1.18), vec3(1.52, 1.40, 1.26), tone);
	float lod = max(length(dFdx(UV)), length(dFdy(UV))) * 1024.0;
	ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = mix(0.5, 0.28, smoothstep(1.0, 8.0, lod));
	ROUGHNESS = 0.9; BACKLIGHT = ALBEDO * 0.35 * leaf;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, 0.25, 0.0, 0.0)).xyz);
}
