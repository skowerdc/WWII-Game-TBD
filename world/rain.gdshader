shader_type spatial;
// Streaks in a box that follows the camera; everything moves on the graphics card.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix, fog_disabled, skip_vertex_transform;
uniform float amount = 0.0; uniform vec2 lean = vec2(0.12, 0.05); uniform vec3 col : source_color = vec3(0.7); varying float fade;
void vertex() {
	vec3 r = INSTANCE_CUSTOM.xyz; vec3 box = vec3(26.0, 16.0, 26.0); vec3 cam = CAMERA_POSITION_WORLD;
	vec3 fall = vec3(lean.x, -1.0, lean.y) * (17.0 + INSTANCE_CUSTOM.w * 7.0); vec3 p = r * box + fall * TIME;
	p = mod(p - cam, box) - box * 0.5; float d = length(p); vec3 dir = normalize(fall); vec3 side = normalize(cross(dir, normalize(p + 0.001)));
	p += dir * VERTEX.y * mix(0.35, 0.75, INSTANCE_CUSTOM.w) + side * VERTEX.x * 0.008 * (1.0 + d * 0.10);
	fade = smoothstep(0.6, 2.5, d) * smoothstep(14.0, 8.0, d); VERTEX = (VIEW_MATRIX * vec4(cam + p, 1.0)).xyz;
}
void fragment() { ALBEDO = col; ALPHA = amount * fade * 0.70 * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.6, UV.y); }
