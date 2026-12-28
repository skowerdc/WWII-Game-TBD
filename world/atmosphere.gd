class_name Atmosphere extends Node3D
## Sun, sky, fog, colour grade and smoke columns. Follows Settings quality 0..4 live.
## Shadows stretch by themselves when the camera is high up (command view).
const SHADOW_DIST := [34.0, 50.0, 75.0, 100.0, 120.0]
const SHADOW_SIZE := [1024, 2048, 2048, 4096, 4096]
const SCALE := [0.75, 0.85, 1.0, 1.0, 1.0]
const MSAA := [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X]
const PUFFS := [9, 12, 16, 22, 28]
var sun := DirectionalLight3D.new()
var env := Environment.new()
var _smoke: Array[MultiMeshInstance3D] = []
signal high_changed(high: bool)
var _high := false
var _grade := -1.0
func _ready() -> void:
	sun.name = "Sun"; sun.rotation_degrees = Vector3(-42, -52, 0); sun.light_color = Color(1.0, 0.93, 0.80); sun.light_energy = 0.92
	sun.shadow_enabled = true; sun.shadow_bias = 0.04; sun.shadow_normal_bias = 0.7; sun.shadow_opacity = 0.93; sun.shadow_blur = 0.8; add_child(sun)
	var sm := ShaderMaterial.new(); sm.shader = load("res://world/sky.gdshader"); sm.set_shader_parameter(&"noise", load("res://assets/textures/noise.png"))
	var sky := Sky.new(); sky.sky_material = sm; sky.radiance_size = Sky.RADIANCE_SIZE_128; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.58, 0.65, 0.69); env.ambient_light_energy = 2.30
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; env.tonemap_exposure = 0.94
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_light_color = Color(0.76, 0.75, 0.65); env.fog_density = 0.72
	env.fog_sky_affect = 0.0; env.fog_sun_scatter = 0.12
	env.adjustment_enabled = true; env.adjustment_contrast = 1.0; env.adjustment_saturation = 0.90; env.adjustment_brightness = 1.0
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	Settings.changed.connect(func(k: StringName) -> void: if k == &"quality": apply())
	apply()

func add_smoke(at: Vector3, size := 1.0) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
	var q := QuadMesh.new(); q.size = Vector2(1.6, 1.6); mm.mesh = q; mm.instance_count = PUFFS[4]
	for i in PUFFS[4]: mm.set_instance_transform(i, Transform3D.IDENTITY); mm.set_instance_custom_data(i, Color(fmod(i * 0.61803, 1.0), 0, 0))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.position = at; mi.scale = Vector3.ONE * size; mi.material_override = load("res://world/smoke_mat.tres")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-8, 0, -10), Vector3(28, 42, 20)); add_child(mi); _smoke.append(mi)
	mm.visible_instance_count = PUFFS[Settings.g(&"quality")]

func apply() -> void:
	var q: int = clampi(Settings.g(&"quality"), 0, 4); var vp := get_viewport()
	vp.scaling_3d_scale = SCALE[q]; vp.msaa_3d = MSAA[q]
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_SIZE[q], true)
	for s in _smoke: s.multimesh.visible_instance_count = PUFFS[q]
	_range(q)

func _range(q: int) -> void:
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if q == 0 or _high and q < 3 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q < 3 or _high else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 170.0 if _high else SHADOW_DIST[q]
	sun.directional_shadow_split_1 = 0.55 if _high else 0.12
	env.fog_depth_begin = 130.0 if _high else 45.0; env.fog_depth_end = 520.0 if _high else [260.0, 300.0, 340.0, 380.0, 420.0][q]

func _process(_dt: float) -> void:
	var c := get_viewport().get_camera_3d()
	if c == null: return
	# clean and sunny from above, darker and grimmer at eye level; blends during the drop into a soldier
	var k := smoothstep(6.0, 40.0, c.global_position.y)
	if absf(k - _grade) > 0.004:
		_grade = k; env.tonemap_exposure = lerpf(0.90, 1.0, k); env.adjustment_saturation = lerpf(0.84, 0.92, k); env.adjustment_contrast = lerpf(1.06, 1.04, k)
		env.fog_light_color = Color(0.62, 0.61, 0.54).lerp(Color(0.76, 0.75, 0.65), k); env.ambient_light_energy = lerpf(1.50, 1.55, k)     # linear light: below about 1.5 shaded walls go black
	var h := c.global_position.y > 28.0
	if h != _high: _high = h; high_changed.emit(h); _range(clampi(Settings.g(&"quality"), 0, 4))
