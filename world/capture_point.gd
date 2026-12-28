class_name CapturePoint extends Node3D
## A flag to hold. progress runs from -1 (US) to 1 (Germany). Held points send supply trucks home.
const FIRST_MAN := 0.075                         ## progress per second with one man
const EXTRA_MAN := 0.03
const TRUCK_LOAD := 40.0
var id := 0
var owner_side := -1
var progress := 0.0
var contested := false
var count := [0, 0]                              ## living men inside, per side
var _truck := 14.0
var _tick := 0.0
var _ring_mat: StandardMaterial3D
var _cloth: Node3D
var _shown := -2

static func create(p_id: int) -> CapturePoint:
	var p := CapturePoint.new(); p.id = p_id; p.name = "Point%d" % p_id; p.position = Defs.POINTS[p_id].pos
	return p

func _ready() -> void:
	add_to_group(&"points")
	if not self in Match.points: Match.points.append(self)
	for n in get_parent().get_children(): if n.has_method(&"height_at"): position.y = n.height_at(position.x, position.z)
	add_child(load("res://assets/props/flagpole.glb").instantiate())
	if DisplayServer.get_name() != "headless": _visuals()

func title() -> String: return Defs.POINTS[id].name
func income() -> float: return Defs.POINTS[id].income

func _physics_process(dt: float) -> void:
	if not Match.running: return
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.2; count = [0, 0]
		for s in Match.soldiers:
			if s.alive and Vector2(s.global_position.x - global_position.x, s.global_position.z - global_position.z).length_squared() < Defs.CAPTURE_RADIUS * Defs.CAPTURE_RADIUS: count[s.side] += 1
	contested = count[0] > 0 and count[1] > 0
	if not contested:
		if count[0] + count[1] == 0:                 # nobody here: drifts back to the owner, or to neutral
			progress = move_toward(progress, [-1.0, 1.0][owner_side] if owner_side >= 0 else 0.0, 0.03 * dt)
		else:
			var side := 0 if count[0] > 0 else 1
			var n := mini(count[side], 5)
			progress = move_toward(progress, 1.0 if side == 1 else -1.0, (FIRST_MAN + EXTRA_MAN * (n - 1)) * dt)
			if owner_side == 1 - side and (progress <= 0.0) == (side == 0): owner_side = -1; _truck = 14.0
			if owner_side != side and absf(progress) >= 0.999 and (progress > 0.0) == (side == 1): _take(side)
	if owner_side >= 0: _supply(dt)
	_show()

func _take(side: int) -> void:
	owner_side = side; _truck = 12.0
	Events.point_captured.emit(id, side)
	Sfx.play(&"capture", global_position + Vector3.UP * 2.0)

func _supply(dt: float) -> void:
	_truck -= dt
	if _truck > 0.0 or contested: return
	_truck = TRUCK_LOAD / income() * 60.0
	Match.world.add_child(SupplyTruck.create(owner_side, Defs.POINTS[id].lane, global_position))

# ---------------------------------------------------------------- looks
func _visuals() -> void:
	var ring := MeshInstance3D.new(); var t := TorusMesh.new()
	t.inner_radius = Defs.CAPTURE_RADIUS - 0.09; t.outer_radius = Defs.CAPTURE_RADIUS; t.rings = 72; t.ring_segments = 4
	ring.mesh = t; ring.position.y = 0.05; ring.scale.y = 0.35; ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_mat = StandardMaterial3D.new(); _ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; ring.material_override = _ring_mat
	add_child(ring)
	_show()

func _show() -> void:
	if _ring_mat == null: return
	var col: Color = Color(0.86, 0.83, 0.72) if absf(progress) < 0.02 else Color(0.86, 0.83, 0.72).lerp(Defs.SIDE_COLOR[1 if progress > 0.0 else 0], clampf(absf(progress) * 1.3, 0, 1))
	_ring_mat.albedo_color = Color(col, (0.7 if contested and Engine.get_physics_frames() % 40 < 20 else 0.4) * _ring_fade())
	if _shown != owner_side:
		_shown = owner_side
		if _cloth: _cloth.queue_free()
		_cloth = null
		if owner_side >= 0: _cloth = flag(owner_side); add_child(_cloth); _cloth.position.y = 1.6     # neutral points fly nothing
	if _cloth:       # hoisted on capture, sinks while the point is being lost
		_cloth.position.y = move_toward(_cloth.position.y, lerpf(2.2, 7.05, clampf(progress * (1.0 if owner_side == 1 else -1.0), 0, 1)), 0.03)

## Clear from the command view, faint at eye level.
func _ring_fade() -> float:
	var c := get_viewport().get_camera_3d()
	return 1.0 if c == null else clampf((c.global_position.y - global_position.y - 2.0) / 25.0, 0.3, 1.0)

const WAVE := "shader_type spatial; render_mode cull_disabled, diffuse_burley; uniform sampler2D tex : source_color, filter_linear_mipmap;
void vertex(){ float k = UV.x; float w = sin(k * 6.0 - TIME * 4.5) * 0.16 * k + sin(k * 11.0 - TIME * 7.0 + UV.y * 2.0) * 0.05 * k; VERTEX.z += w; VERTEX.y -= k * k * 0.18; NORMAL = normalize(vec3(-cos(k * 6.0 - TIME * 4.5) * 0.5 * k, 0.0, 1.0)); }
void fragment(){ ALBEDO = texture(tex, UV).rgb; ROUGHNESS = 0.95; }"
static var _tex := {}
static var _shader: Shader
## A cloth flag whose hoist edge touches the pole at the local origin: white star, plain Balkenkreuz, or plain cream.
static func flag(side: int, size := Vector2(2.6, 1.6)) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var q := PlaneMesh.new(); q.orientation = PlaneMesh.FACE_Z; q.size = size; q.subdivide_width = 14; q.subdivide_depth = 3
	q.center_offset = Vector3(size.x * 0.5 + 0.045, 0, 0); m.mesh = q
	if _shader == null: _shader = Shader.new(); _shader.code = WAVE
	if not _tex.has(side): _tex[side] = _paint(side)
	var mat := ShaderMaterial.new(); mat.shader = _shader; mat.set_shader_parameter(&"tex", _tex[side]); m.material_override = mat
	return m

static func _paint(side: int) -> ImageTexture:
	var w := 208; var h := 128; var im := Image.create(w, h, false, Image.FORMAT_RGB8)
	var base: Color = [Color(0.17, 0.24, 0.34), Color(0.36, 0.36, 0.33), Color(0.72, 0.68, 0.56)][side if side >= 0 else 2]
	for y in h: for x in w:
		var p := Vector2(x - w / 2.0, y - h / 2.0); var c := base
		if side == 0 and _in_star(p, 40.0): c = Color(0.86, 0.84, 0.76)
		elif side == 1:
			var a := absf(p.x); var b := absf(p.y); var arm := maxf(a, b); var off := minf(a, b)
			if arm < 44.0 and off < 9.0: c = Color(0.08, 0.08, 0.08)
			elif arm < 44.0 and off < 15.0: c = Color(0.86, 0.84, 0.76)
		im.set_pixel(x, y, c.darkened(0.10 * fposmod(sin(x * 12.9 + y * 78.2) * 437.5, 1.0)))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)
static func _in_star(p: Vector2, r: float) -> bool:
	var a := fposmod(atan2(p.x, -p.y), TAU / 5.0) - TAU / 10.0
	# edge from outer tip to inner corner of a five-pointed star
	var q := Vector2(cos(absf(a)), sin(absf(a))) * p.length(); var inner := Vector2(r * 0.382, 0.0); var tip := Vector2(cos(TAU / 10.0), sin(TAU / 10.0)) * r
	return (tip - inner).cross(q - inner) > 0.0
