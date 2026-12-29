shader_type sky;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 top : source_color = vec3(0.30, 0.52, 0.70);
uniform vec3 horizon : source_color = vec3(0.98, 0.90, 0.72);
uniform vec3 glow : source_color = vec3(1.0, 0.6, 0.3);
uniform vec3 cloud_lit : source_color = vec3(1.0);
uniform vec3 cloud_dark : source_color = vec3(0.5);
uniform vec3 fog : source_color = vec3(0.6);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.0, 1.0, 0.0);
uniform float cloud = 0.4;
uniform float stars = 0.0;
uniform float murk = 0.0;       // how much fog hides the sky
uniform float flash = 0.0;
uniform float wind = 1.0;
void sky() {
	float y = max(EYEDIR.y, 0.0);
	vec3 c = mix(horizon, top, pow(smoothstep(0.0, 0.70, y), 0.55));
	float s = max(dot(EYEDIR, sun_dir), 0.0);
	c += glow * (pow(s, 5.0) * 0.38 + pow(s, 40.0) * 0.35) * (1.0 - cloud * 0.6);
	if (stars > 0.01) {
		vec2 q = EYEDIR.xz / (y + 0.35) * 60.0; vec2 id = floor(q); float r = fract(sin(dot(id, vec2(41.3, 289.1))) * 43758.5);
		c += vec3(0.8, 0.9, 1.0) * step(0.985, r) * smoothstep(0.32, 0.05, length(fract(q) - 0.5)) * stars * smoothstep(0.05, 0.3, y);
		c += vec3(0.85, 0.9, 1.0) * (smoothstep(0.9994, 0.9997, dot(EYEDIR, moon_dir)) * 1.2 + pow(max(dot(EYEDIR, moon_dir), 0.0), 300.0) * 0.25) * stars;
	}
	// two layers of cloud with hard, painted edges
	vec2 p = EYEDIR.xz / (y + 0.16); float t = TIME * 0.0012 * wind;
	float a = texture(noise, p * 0.019 + t).r * 0.74 + texture(noise, p * 0.066 + t * 1.7 + 0.3).g * 0.26;
	float b = texture(noise, (p + sun_dir.xz * 0.45) * 0.019 + t).r * 0.74 + texture(noise, (p + sun_dir.xz * 0.45) * 0.066 + t * 1.7 + 0.3).g * 0.26;
	float lo = mix(0.70, 0.30, cloud); float m = smoothstep(lo, lo + 0.17, a) * smoothstep(0.0, 0.14, y);
	float lit = clamp((a - b) * 3.2 + 0.62 - smoothstep(lo + 0.05, lo + 0.45, a) * 0.35, 0.0, 1.0); lit = mix(lit, floor(lit * 4.0 + 0.5) / 4.0, 0.40);
	vec3 k = mix(cloud_dark, cloud_lit, lit * (1.0 - cloud * 0.45)) + glow * pow(s, 3.0) * 0.30;
	c = mix(c, k, m * 0.85); c += vec3(0.7, 0.75, 0.95) * flash * (0.35 + m);
	c = mix(c, fog, clamp(murk * mix(1.0, 0.35, smoothstep(0.0, 0.6, y)), 0.0, 1.0));
	COLOR = EYEDIR.y < 0.0 ? mix(mix(horizon, fog, murk), fog * 0.6, smoothstep(0.0, -0.3, EYEDIR.y)) : c;
}
