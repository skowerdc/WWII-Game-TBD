class_name Atmosphere extends Node3D
## Draws what Weather decides: sun and moon, sky, fog, ink, rain, lightning, burning wrecks. Follows Settings quality 0..4 live.
const SHADOW_DIST := [34.0, 50.0, 75.0, 100.0, 120.0]
const SHADOW_SIZE := [1024, 2048, 2048, 4096, 4096]
const SCALE := [0.75, 0.85, 1.0, 1.0, 1.0]
const MSAA := [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X]
const PUFFS := [9, 12, 16, 22, 28]
const PATCHES := [36, 60, 90, 130, 180]
const DROPS := [700, 1200, 2200, 3400, 4500]
const FIRE_LIGHTS := [0, 3, 5, 8, 12]
## height of the sun: light colour, its strength, shade colour, its strength, horizon, top of the sky, glow around the sun, lit cloud, shaded cloud
const PALETTE := [
	[-14.0, Color(.66, .76, .95), 1.25, Color(.30, .38, .54), 1.30, Color(.060, .090, .165), Color(.014, .026, .070), Color(.0, .0, .0), Color(.120, .150, .240), Color(.022, .034, .070)],
	[-5.0, Color(.55, .66, .95), .45, Color(.33, .41, .62), 1.30, Color(.34, .21, .24), Color(.045, .065, .150), Color(.55, .17, .06), Color(.44, .25, .27), Color(.075, .080, .140)],
	[1.5, Color(1.0, .47, .20), 1.05, Color(.36, .43, .62), 1.22, Color(.88, .47, .27), Color(.13, .20, .36), Color(1.0, .38, .10), Color(.92, .52, .38), Color(.22, .22, .32)],
	[12.0, Color(1.0, .66, .33), 2.05, Color(.40, .46, .58), .92, Color(.95, .66, .36), Color(.20, .33, .44), Color(1.0, .52, .18), Color(1.0, .80, .56), Color(.38, .36, .39)],
	[30.0, Color(1.0, .80, .53), 2.05, Color(.45, .53, .62), 1.06, Color(.90, .78, .56), Color(.22, .42, .56), Color(.7, .45, .2), Color(1.0, .93, .78), Color(.50, .51, .52)],
	[54.0, Color(1.0, .90, .72), 2.15, Color(.47, .56, .66), 1.10, Color(.80, .82, .74), Color(.22, .45, .63), Color(.4, .3, .15), Color(1.0, .97, .88), Color(.56, .58, .60)]]
var sun := DirectionalLight3D.new()
var env := Environment.new()
var _smoke: Array[MultiMeshInstance3D] = []
signal high_changed(high: bool)
var _high := false
var _sky := ShaderMaterial.new()
var _ink := ShaderMaterial.new()
var _mist := ShaderMaterial.new()
var _ink_quad := MeshInstance3D.new()
var _mist_quad := MeshInstance3D.new()
var _rain := MultiMeshInstance3D.new()
var _rain_mat := ShaderMaterial.new()
var _powder := MultiMeshInstance3D.new()
var _powder_mat := ShaderMaterial.new()
var _shown := {}                 ## cell -> thickness on screen, eased
var _fires: Array = []           ## [position, light, phase]
var _flash := 0.0
var _seen_strikes := 0
var _thunder: Array = []         ## seconds until each clap
var _k := 1.0                    ## 0 at eye level, 1 high above
var _slow := 0.0
var _eye := Vector3.ZERO

func _ready() -> void:
	name = "Atmosphere"; Weather.reset(); process_priority = 90
	sun.name = "Sun"; sun.shadow_enabled = true; sun.shadow_bias = 0.04; sun.shadow_normal_bias = 0.8; sun.shadow_opacity = 1.0; sun.shadow_blur = 0.55; sun.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(sun)
	var noise := load("res://assets/textures/noise.png")
	_sky.shader = load("res://world/sky.gdshader"); _sky.set_shader_parameter(&"noise", noise)
	var sky := Sky.new(); sky.sky_material = _sky; sky.radiance_size = Sky.RADIANCE_SIZE_64; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_EXPONENTIAL; env.fog_sky_affect = 0.0; env.fog_sun_scatter = 0.10
	env.adjustment_enabled = true
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var q := QuadMesh.new(); q.size = Vector2.ONE; _ink.shader = load("res://world/ink.gdshader"); _ink.render_priority = -101; _mist.shader = load("res://world/mist.gdshader"); _mist.render_priority = -100
	_ink.set_shader_parameter(&"noise", noise); _mist.set_shader_parameter(&"noise", noise); _mist.set_shader_parameter(&"banks", ImageTexture.create_from_image(Weather.bank_image())); _mist.set_shader_parameter(&"tile", Weather.TILE)
	_ink_quad.mesh = q; _ink_quad.material_override = _ink; _ink_quad.custom_aabb = AABB(Vector3(-900, -900, -900), Vector3(1800, 1800, 1800)); _ink_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_ink_quad)
	_mist_quad.mesh = q; _mist_quad.material_override = _mist; _mist_quad.custom_aabb = _ink_quad.custom_aabb; _mist_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_mist_quad)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = DROPS[4]; var rng := RandomNumberGenerator.new(); rng.seed = 7
	for i in DROPS[4]: mm.set_instance_transform(i, Transform3D.IDENTITY); mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_rain_mat.shader = load("res://world/rain.gdshader"); _rain_mat.render_priority = 20; _rain.multimesh = mm; _rain.material_override = _rain_mat; _rain.custom_aabb = _ink_quad.custom_aabb; _rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _rain.visible = false; add_child(_rain)
	var pm := MultiMesh.new(); pm.transform_format = MultiMesh.TRANSFORM_3D; pm.use_custom_data = true; pm.mesh = q; pm.instance_count = PATCHES[4]; pm.visible_instance_count = 0
	_powder_mat.shader = load("res://world/powder.gdshader"); _powder_mat.set_shader_parameter(&"tex", load("res://assets/textures/puffs.png")); _powder_mat.render_priority = 2; _powder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; _powder.multimesh = pm; _powder.material_override = _powder_mat; _powder.custom_aabb = _ink_quad.custom_aabb; _powder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_powder)
	_sky.set_shader_parameter(&"night", load("res://assets/textures/night_sky.png"))
	Settings.changed.connect(func(k: StringName) -> void:
		if k == &"quality" or k == &"ink" or k == &"resolution": apply()
		elif k == &"weather" or k == &"daytime": Weather.use_settings())
	apply(); _paint(0.0)

var _warm := false
func warm(on: bool) -> void: _warm = on; _paint(0.0)
func add_smoke(at: Vector3, size := 1.0) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
	var q := QuadMesh.new(); q.size = Vector2(1.6, 1.6); mm.mesh = q; mm.instance_count = PUFFS[4]
	for i in PUFFS[4]: mm.set_instance_transform(i, Transform3D.IDENTITY); mm.set_instance_custom_data(i, Color(fmod(i * 0.61803, 1.0), 0, 0))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.position = at; mi.scale = Vector3.ONE * size; mi.material_override = load("res://world/smoke_mat.tres")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-10, 0, -14), Vector3(44, 46, 28)); add_child(mi); _smoke.append(mi)
	mm.visible_instance_count = PUFFS[Settings.g(&"quality")]
	Weather.fires.append(at)
	var fm := ShaderMaterial.new(); fm.shader = load("res://world/flame.gdshader"); fm.set_shader_parameter(&"noise", load("res://assets/textures/noise.png"))
	var fq := QuadMesh.new(); fq.size = Vector2(1.0, 1.5); fq.center_offset = Vector3(0, .62, 0)
	for i in 3:
		var f := MeshInstance3D.new(); f.mesh = fq; f.material_override = fm; f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; var a := i * 2.1 + at.x
		f.position = at + Vector3(cos(a) * .75, -.35, sin(a) * .75) * size; f.scale = Vector3.ONE * size * [1.7, 1.25, 1.0][i]; f.visibility_range_end = 220.0; add_child(f)
	var l := OmniLight3D.new(); l.position = at + Vector3.UP * 1.3; l.light_color = Color(1, .52, .16); l.omni_range = 15.0; l.omni_attenuation = 1.1; l.light_specular = .4; l.visible = false; add_child(l); _fires.append([at, l, at.x])
	Sfx.fire(self, at)

func apply() -> void:
	var q: int = clampi(Settings.g(&"quality"), 0, 4); var vp := get_viewport()
	vp.scaling_3d_scale = clampf(SCALE[q] * float(Settings.g(&"resolution")), .25, 2.0); vp.msaa_3d = MSAA[q]
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZE[q], true)
	for s in _smoke: s.multimesh.visible_instance_count = PUFFS[q]
	_rain.multimesh.visible_instance_count = DROPS[q]; _ink.set_shader_parameter(&"level", q); _mist.set_shader_parameter(&"level", q); _powder_mat.set_shader_parameter(&"level", q); _ink.set_shader_parameter(&"strength", Settings.g(&"ink")); _ink_quad.visible = Settings.g(&"ink") > .04
	_range(q)

func _range(q: int) -> void:
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if q == 0 or _high and q < 3 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q < 3 or _high else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 170.0 if _high else SHADOW_DIST[q]
	sun.directional_shadow_split_1 = 0.55 if _high else 0.12

func _physics_process(dt: float) -> void: if Match.running: Weather.tick(dt)

static func _mix(h: float) -> Array:
	var i := 0
	while i < PALETTE.size() - 2 and h > PALETTE[i + 1][0]: i += 1
	var a: Array = PALETTE[i]; var b: Array = PALETTE[i + 1]; var k := smoothstep(0.0, 1.0, clampf((h - a[0]) / (b[0] - a[0]), 0, 1)); var o := []
	for n in a.size(): o.append(lerpf(a[n], b[n], k) if a[n] is float else (a[n] as Color).lerp(b[n], k))
	return o
static func _v(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b)

func _paint(dt: float) -> void:
	var w := Weather.now; var h := Weather.sun_height(); var p := _mix(h); var cloud: float = w.cloud
	# clouds take the sun's edge off and grey everything; storms go dark
	var cover := smoothstep(.55, 1.0, cloud); var lum := lerpf(.42, 1.0, smoothstep(-6.0, 12.0, h)); var grey := Color(.62, .67, .72) * lum
	var lc: Color = p[1].lerp(Color(.80, .87, .95), cover * .8 if h > 0.0 else 0.0); var le: float = p[2] * lerpf(1.0, .42, cover) * lerpf(1.0, .7, w.rain)
	var hor: Color = p[5].lerp(grey, cover * .82); var top: Color = p[6].lerp(grey * .62, cover * .85); var dim := lerpf(1.0, .88, w.storm)
	var night := h < -4.0
	var az := deg_to_rad(lerpf(-62.0, 118.0, clampf((Weather.hour - 5.5) / 15.5, 0, 1))) if not night else deg_to_rad(-38.0)
	var el := deg_to_rad(maxf(h, 5.5)) if not night else deg_to_rad(36.0)
	sun.rotation = Vector3(-el, az, 0); le *= smoothstep(0.0, 1.0, absf(h + 4.0) / 3.0)      # dark for a moment while the moon takes over
	_flash = maxf(0.0, _flash - dt * 3.2); var fl := _flash * _flash * (.6 + .4 * sin(_flash * 60.0))
	sun.light_color = lc; sun.light_energy = le * dim + fl * 1.6
	env.ambient_light_color = p[3].lerp(grey * 1.05, cover * .5); env.ambient_light_energy = p[4] * lerpf(1.0, 1.22 + .45 * (1.0 - smoothstep(-6.0, 12.0, h)), cover) * dim + fl * 1.2
	var haze: float = w.haze; var fogc: Color = hor.lerp(p[3], .38) * lerpf(.98, .92, cover) * dim; fogc = fogc.lerp(Color(fogc.v, fogc.v, fogc.v), .25)
	fogc = fogc.lerp(Color(.17, .21, .30), Weather.dark * clampf(float(w.bank) * 7.0, 0, .85))   # moonlit mist is paler than the night behind it
	le *= 1.0 - clampf((float(w.bank) - .06) * 2.0, 0, .2)
	var down := lerpf(1.0, .16, _k)
	env.fog_light_color = fogc; env.fog_light_energy = 1.0; env.fog_density = haze * down
	var ad := sun.global_basis.z
	for a in [[&"top", top * dim], [&"horizon", hor * dim], [&"glow", p[7] * (1.0 - cover * .8)], [&"cloud_lit", p[8].lerp(grey * 1.15, cover * .8) * dim], [&"cloud_dark", p[9].lerp(grey * .48, cover * .8) * dim], [&"fog", fogc],
		[&"sun_dir", ad if not night else Vector3(0, -1, 0)], [&"moon_dir", ad], [&"cloud", cloud], [&"stars", Weather.dark * (1.0 - cover)], [&"murk", clampf(haze * 16.0 + Weather.density(Vector3(_eye.x, 2.0, _eye.z)) * 5.0 * (1.0 - _k) - .10, 0, .96)], [&"flash", fl], [&"drift", _clouds]]: _sky.set_shader_parameter(a[0], a[1])
	_mist_quad.visible = w.bank > .002 or _warm; _mist.set_shader_parameter(&"drift", Weather.drift); _mist.set_shader_parameter(&"bank", w.bank * lerpf(1.0, .95, _k)); _ink.set_shader_parameter(&"haze", haze * down); _mist.set_shader_parameter(&"fog_col", fogc)
	_mist.set_shader_parameter(&"sun_col", lc * (.5 if h > -2.0 else .12) * (1.0 - cover * .8)); _mist.set_shader_parameter(&"sun_dir", ad); _ink.set_shader_parameter(&"high", _k)
	_ink.set_shader_parameter(&"shade", lerpf(.085, .030, Weather.dark)); _ink.set_shader_parameter(&"ink_col", Color(.030, .024, .022).lerp(Color(.010, .014, .024), Weather.dark))
	var low := 1.0 - smoothstep(-2.0, 12.0, h)     # the commander needs to read the field at night
	env.tonemap_exposure = lerpf(.96, lerpf(1.0, 1.42, low), _k); env.adjustment_contrast = lerpf(lerpf(1.20, 1.04, Weather.dark), 1.12, _k); env.adjustment_saturation = lerpf(1.02, 1.05, _k) * lerpf(1.0, .84, cover); env.adjustment_brightness = 1.0
	RenderingServer.global_shader_parameter_set(&"sky_light", _v(env.ambient_light_color.srgb_to_linear() * env.ambient_light_energy)); RenderingServer.global_shader_parameter_set(&"sun_light", _v(lc.srgb_to_linear() * le * dim))
	RenderingServer.global_shader_parameter_set(&"wind_push", w.wind); RenderingServer.global_shader_parameter_set(&"wet", smoothstep(0.0, .6, w.rain))
	_rain.visible = w.rain > .02 or _warm; _rain_mat.set_shader_parameter(&"amount", w.rain); _rain_mat.set_shader_parameter(&"lean", Vector2(.09, .035) * (1.0 + float(w.wind))); _rain_mat.set_shader_parameter(&"col", fogc.lerp(Color(.8, .86, .92), .35) * lerpf(1.0, .8, Weather.dark))

var _clouds := randf()               ## how far the clouds have drifted
func _haze(dt: float, c: Camera3D) -> void:
	for k in Weather.powder: if not _shown.has(k): _shown[k] = [0.0, Weather.powder[k][1]]
	var l := []; var at := c.global_position - c.global_basis.z * lerpf(10.0, 60.0, _k)
	for k in _shown.keys():
		var v: Array = _shown[k]; var to: float = Weather.powder[k][0] if Weather.powder.has(k) else 0.0; v[0] = lerpf(v[0], to, 1.0 - exp(-dt * 1.1))
		if v[0] < .02 and to == 0.0: _shown.erase(k); continue
		var p := Vector3((k.x + .5) * Weather.CELL, v[1] + 1.5, (k.y + .5) * Weather.CELL); l.append([p.distance_squared_to(at), p, v[0], fposmod(k.x * .6180 + k.y * .3247, 1.0)])
	var n: int = mini(l.size(), PATCHES[clampi(Settings.g(&"quality"), 0, 4)]); if l.size() > n: l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	l = l.slice(0, n); var cp := c.global_position; l.sort_custom(func(a: Array, b: Array) -> bool: return a[1].distance_squared_to(cp) > b[1].distance_squared_to(cp))
	var mm := _powder.multimesh; mm.visible_instance_count = n
	for i in n: mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, l[i][1])); mm.set_instance_custom_data(i, Color(l[i][3], l[i][2], 0, 0))

func _lights(c: Camera3D) -> void:
	var q: int = FIRE_LIGHTS[clampi(Settings.g(&"quality"), 0, 4)]; var at := c.global_position - c.global_basis.z * lerpf(8.0, 70.0, _k); at.y = 0.0
	_fires.sort_custom(func(a: Array, b: Array) -> bool: return a[0].distance_squared_to(at) < b[0].distance_squared_to(at))
	for i in _fires.size(): _fires[i][1].visible = i < q and _fires[i][0].distance_squared_to(at) < 14400.0

func _process(dt: float) -> void:
	var c := get_viewport().get_camera_3d()
	if c == null: return
	_eye = c.global_position; _k = smoothstep(6.0, 40.0, _eye.y)
	if _seen_strikes != Weather.strikes: _seen_strikes = Weather.strikes; _flash = 1.0; _thunder.append(randf_range(.4, 3.2))
	for i in range(_thunder.size() - 1, -1, -1):
		_thunder[i] -= dt
		if _thunder[i] <= 0.0: _thunder.remove_at(i); Sfx.thunder()
	_clouds += dt * .00028 * (.5 + float(Weather.now.wind)); _haze(dt, c); _paint(dt); Sfx.weather(Weather.now.rain, Weather.now.wind)
	var t := Time.get_ticks_msec() * .001; var e := lerpf(.7, 2.3, Weather.dark)
	for f in _fires: if f[1].visible: f[1].light_energy = e * (.78 + .16 * sin(t * 11.0 + f[2]) + .12 * sin(t * 23.0 + f[2] * 3.0))
	_slow -= dt
	if _slow <= 0.0: _slow = .4; _lights(c)
	var h := c.global_position.y > 28.0
	if h != _high: _high = h; high_changed.emit(h); _range(clampi(Settings.g(&"quality"), 0, 4))
