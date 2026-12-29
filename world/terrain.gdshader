shader_type spatial;
// Splat blended ground. splat0: r road distance / 8 m, g mud, b plough. splat1: r cobble, g wheat field, b grass density.
render_mode specular_schlick_ggx;
uniform sampler2DArray alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nrm : filter_linear_mipmap, repeat_enable;
uniform sampler2D splat0 : filter_linear, repeat_disable;
uniform sampler2D splat1 : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
global uniform float wet;
uniform int detail = 2;       // 0: no normal maps
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; }
void put(inout vec4 col, inout vec4 nr, float layer, vec2 uv, vec2 gx, vec2 gy, float w, int dt) {
	if (w < 0.004) return;
	vec4 c = textureGrad(alb, vec3(uv, layer), gx, gy);
	if (layer < 2.5) c = mix(c, textureGrad(alb, vec3(vec2(-uv.y, uv.x) * 0.37 + 0.4, layer), gx.yx * 0.37, gy.yx * 0.37), layer > 1.5 ? 0.5 : 0.3);   // second scale hides the tiling
	float t = clamp((w - 0.5) * 3.2 + (c.a - col.a) * 1.1 + 0.5, 0.0, 1.0) * smoothstep(0.0, 0.06, w);
	t = max(t, smoothstep(0.93, 1.0, w));
	col = mix(col, c, t);
	if (dt > 0) nr = mix(nr, textureGrad(nrm, vec3(uv, layer), gx, gy), t);
}
void fragment() {
	vec2 p = wp.xz;
	vec4 n1 = texture(noise, p / 53.0), n2 = texture(noise, p / 11.0);
	vec2 suv = (p + 250.0 + (n2.rg - 0.5) * 1.1) / 500.0;
	vec4 s0 = texture(splat0, suv), s1 = texture(splat1, suv);
	float rd = s0.r * 8.0 + (n2.g - 0.5) * 0.8;
	vec2 uv = p / 2.8, gx = dFdx(uv), gy = dFdy(uv);
	vec4 col = textureGrad(alb, vec3(uv, 0.0), gx, gy);
	if (detail > 1) col = mix(col, texture(alb, vec3(vec2(uv.y, -uv.x) * 0.31, 0.0)), 0.35);
	vec4 nr = vec4(0.95, 0.5, 0.95, 0.5);
	if (detail > 0) nr = textureGrad(nrm, vec3(uv, 0.0), gx, gy);
	col.rgb *= mix(vec3(0.80, 0.86, 0.84), vec3(1.08, 1.00, 0.92), smoothstep(0.25, 0.75, n1.b * 0.7 + n2.r * 0.3));
	float steep = smoothstep(0.86, 0.74, wn.y);
	float road = smoothstep(2.75, 2.25, rd);
	put(col, nr, 4.0, uv, gx, gy, s1.g, detail);
	if (s1.g > 0.1) col.rgb *= mix(vec3(1.0), mix(vec3(0.70, 0.62, 0.42), vec3(1.02, 0.95, 0.74), smoothstep(-0.5, 0.6, sin((p.x + p.y) * 4.4 + n2.r * 2.0))) * mix(0.86, 1.08, n2.g), smoothstep(0.3, 0.8, s1.g));   // drilled rows
	mat2 r = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071));
	put(col, nr, 3.0, r * uv, r * gx, r * gy, s0.b, detail);
	put(col, nr, 1.0, uv, gx, gy, max(road, steep * 0.75), detail);
	put(col, nr, 2.0, uv, gx, gy, s0.g, detail);
	put(col, nr, 5.0, uv * 1.35, gx * 1.35, gy * 1.35, s1.r, detail);
	col.rgb *= mix(1.0, 0.80, 0.55 * road * (1.0 - s1.r));   // keep dry roads below white in full sun
	// wheel ruts, worn centre strip and crisp road edges, so roads read from the command camera
	float dirt = road * (1.0 - s1.r) * (1.0 - s0.g * 0.6) * smoothstep(0.0, 0.05, s0.r);
	float rut = exp(-pow((s0.r * 8.0 - 0.95 + (n2.b - 0.5) * 0.25) / 0.24, 2.0)) * dirt;
	float lip = exp(-pow((rd - 2.05) / 0.22, 2.0)) * (1.0 - s1.r);
	float verge = smoothstep(2.35, 2.6, rd) * smoothstep(3.5, 2.7, rd) * (1.0 - s1.r);
	float a = mix(1.0, 0.74, rut) * (1.0 + 0.16 * lip) * (1.0 - 0.30 * verge);
	col.rgb *= a * mix(0.93, 1.07, n1.g);
	float pud = wet * smoothstep(0.50, 0.74, n2.b * 0.6 + n1.g * 0.4 + rut * 0.18 + s0.g * 0.12) * smoothstep(0.97, 0.995, wn.y) * (1.0 - s1.g);
	ALBEDO = col.rgb * mix(1.0, 0.62, wet) * mix(1.0, 0.62, pud);
	ROUGHNESS = mix(mix(nr.r, 0.75, rut * 0.5), mix(0.42, 0.05, pud), wet); SPECULAR = mix(0.3, 0.5, wet); nr.ag = mix(nr.ag, vec2(0.5), pud);
	vec3 N = normalize(wn);
	if (detail > 0) { vec2 t = (nr.ag * 2.0 - 1.0); N = normalize(N + vec3(t.x, 0.0, -t.y) * 0.9); }
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
}
