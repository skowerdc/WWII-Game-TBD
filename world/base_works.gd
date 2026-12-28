class_name BaseWorks extends Node3D
## The base builds itself. Each upgrade is a real building that rises out of the ground as tech money comes in,
## so the choices made on the sliders are visible from the command view. Child of Base.
const SITES := {   # prop, local offset, yaw, scale; positions are behind the front of the base, clear of the lanes
	&"drill": {"name": "Barracks", "at": Vector3(-12.5, 0, 26), "size": Vector3(9, 3.2, 7), "parts": [["tent", Vector3(-2.6, 0, 0), 0.0, 1.0], ["tent", Vector3(2.6, 0, 0), 0.0, 1.0], ["sandbag_wall", Vector3(0, 0, -5.2), 0.0, 1.0]]},
	&"vests": {"name": "Quartermaster", "at": Vector3(1.5, 0, 28), "size": Vector3(6, 3.2, 6), "parts": [["tent", Vector3(0, 0, 1), 1.57, 1.15], ["crates", Vector3(-3.4, 0, -3), 0.3, 1.0], ["crates", Vector3(3.0, 0, -3.2), -0.4, 1.0]]},
	&"rifles": {"name": "Armory", "at": Vector3(16, 0, 26.5), "size": Vector3(6, 2.4, 5), "parts": [["bunker", Vector3.ZERO, 0.4, 0.72], ["crates", Vector3(-4.2, 0, -2.6), 0.0, 1.0], ["barrel", Vector3(4.0, 0, -2.2), 0.0, 1.0]]},
	&"trucks": {"name": "Motor pool", "at": Vector3(-26, 0, 11), "size": Vector3(10, 5, 7), "parts": [["barn", Vector3.ZERO, 1.57, 0.7], ["truck", Vector3(6.5, 0, 0.5), 0.2, 1.0], ["fuel_stack", Vector3(4.2, 0, 6.0), 0.5, 1.0]]},
	&"optics": {"name": "Radio station", "at": Vector3(26.5, 0, 13), "size": Vector3(5, 3, 5), "parts": [["radio_mast", Vector3(-2.4, 0, 2.0), 0.0, 1.35], ["tent", Vector3(1.0, 0, -0.5), 0.8, 0.9], ["crate", Vector3(-1.2, 0, -3.0), 0.2, 1.0]]},
	&"fortify": {"name": "Stronghold", "at": Vector3(23, 0, -1.5), "size": Vector3(7, 2.8, 6), "parts": [["bunker", Vector3.ZERO, -0.6, 0.85], ["sandbag_arc", Vector3(-4.6, 0, -3.2), 0.6, 1.0], ["sandbag_arc", Vector3(2.0, 0, -5.0), -0.2, 1.0]]},
}
var side := 0
var _built := {}         ## upgrade id -> {node, parts, done, body, label}
var _t := 0.0
func _ready() -> void:
	Events.view_changed.connect(func(m: StringName): for k in _built: _built[k].label.visible = m == &"command")
func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or Match.sides.is_empty(): return
	_t = 0.1
	var st: Match.SideState = Match.sides[side]
	for id in st.upgrades: _show(id, 1.0)
	if st.upgrade_target != &"" and not st.upgrade_target in st.upgrades and st.upgrade_progress > 0.02: _show(st.upgrade_target, st.upgrade_progress)
func _show(id: StringName, p: float) -> void:
	if not SITES.has(id): return
	var d: Dictionary = SITES[id]
	if not _built.has(id): _begin(id, d)
	var b: Dictionary = _built[id]
	if b.done: return
	var rise := smoothstep(0.0, 1.0, p); b.shown = maxf(b.shown, rise)
	b.lift.position.y = -(1.0 - float(b.shown)) * (float(d.size.y) + 1.2)
	b.frame.visible = p < 1.0
	if randf() < 0.12 and p < 1.0: Fx.burst(&"dust", b.node.global_position + Vector3(randf_range(-3, 3), 0.3, randf_range(-3, 3)), Vector3.UP, 1.4)
	if p >= 1.0:
		b.done = true; b.label.text = d.name
		for i in 5: Fx.burst(&"dust", b.node.global_position + Vector3(randf_range(-4, 4), 0.4, randf_range(-4, 4)), Vector3.UP, 2.4)
		Sfx.play(&"clink", b.node.global_position, 0.6)
	else: b.label.text = "%s %d%%" % [d.name, int(p * 100)]
func _begin(id: StringName, d: Dictionary) -> void:
	var base := get_parent() as Base; var at: Vector3 = d.at; at.y = base._h(at)
	var n := Node3D.new(); n.position = at; add_child(n); var lift := Node3D.new(); n.add_child(lift)
	for part in d.parts:
		var nm: String = part[0]; if nm in ["tent", "truck"]: nm += "_us" if side == 0 else "_de"
		var path := "res://assets/props/%s.glb" % nm
		if not ResourceLoader.exists(path): continue
		var m: Node3D = load(path).instantiate(); m.position = part[1]; m.rotation.y = part[2]; m.scale = Vector3.ONE * float(part[3]); lift.add_child(m)
	# timber frame and spoil while it is being built
	var frame := MeshInstance3D.new(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var s: Vector3 = d.size * 0.5
	for x in [-1, 1]:
		for z in [-1, 1]: _beam(st, Vector3(x * s.x, 0, z * s.z), Vector3(x * s.x, d.size.y, z * s.z))
		_beam(st, Vector3(x * s.x, d.size.y, -s.z), Vector3(x * s.x, d.size.y, s.z)); _beam(st, Vector3(-s.x, d.size.y, x * s.z), Vector3(s.x, d.size.y, x * s.z))
		_beam(st, Vector3(-s.x, 0, x * s.z), Vector3(s.x, d.size.y, x * s.z))
	st.generate_normals(); frame.mesh = st.commit(); var mt := StandardMaterial3D.new(); mt.albedo_color = Color(.42, .31, .18); mt.roughness = .9; frame.material_override = mt; n.add_child(frame)
	var body := StaticBody3D.new(); body.collision_layer = Defs.L_WORLD; body.collision_mask = 0; body.set_meta(&"surface", &"wood"); var c := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = d.size; c.shape = bx; c.position.y = d.size.y * 0.5; body.add_child(c); n.add_child(body)
	var l := Label3D.new(); l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.font_size = 48; l.outline_size = 14; l.pixel_size = 0.013; l.position.y = d.size.y + 2.2; l.modulate = Color(1, .93, .75); n.add_child(l); l.visible = Match.player_soldier == null
	_built[id] = {"node": n, "lift": lift, "frame": frame, "done": false, "label": l, "shown": 0.0}
	AiField.block(n.global_position, maxf(d.size.x, d.size.z) * 0.6)
	for m in Match.soldiers:   # nobody gets walled in
		var o: Vector3 = m.global_position - n.global_position; o.y = 0
		if o.length() < maxf(s.x, s.z) + .8: m.global_position = n.global_position + (o.normalized() if o.length() > .1 else Vector3.FORWARD) * (maxf(s.x, s.z) + 1.6) + Vector3.UP * .3
static func _beam(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var m := BoxMesh.new(); m.size = Vector3(.16, .16, a.distance_to(b)); var dir := (b - a).normalized()
	st.append_from(m, 0, Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < .95 else Vector3.RIGHT), (a + b) * .5))
