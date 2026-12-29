extends Node
## Starts matches and switches between command view and soldier view.
const SWOOP := 0.5
var world: Node3D
var pc: PlayerControl
var command: CommandView
var hud: Node
var menu: Node
var mode: StringName = &"menu"
var _swoop := 1.0
var _from := Transform3D.IDENTITY
var _from_fov := 40.0
var _dead_wait := 0.0
var _switched := 0.0
var _last_pos := Vector3.ZERO
var _loading: Label
func _ready() -> void:
	process_priority = 60
	Events.possessed.connect(_on_possessed)
	Events.released.connect(_on_released)
	Events.match_over.connect(func(_w, _r): _to_command(true))
	if "--auto" in OS.get_cmdline_user_args(): start.call_deferred(0, 1); return
	if get_tree().current_scene == self: var intro := Intro.new(); add_child(intro); intro.done.connect(show_menu); return
	show_menu()
func show_menu() -> void:
	mode = &"menu"; Events.view_changed.emit(mode); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menu = (load("res://ui/main_menu.tscn") as PackedScene).instantiate()
	menu.connect(&"start", func(side: int, difficulty: int) -> void: await start(side, difficulty); hud.show_brief(true)); add_child(menu)
func start(side: int, difficulty: int) -> void:
	_say("Loading the front...")
	await get_tree().process_frame; await get_tree().process_frame
	if is_instance_valid(menu): menu.queue_free(); menu = null
	stop_match()
	Match.reset(side); Match.difficulty = difficulty
	AiField.reset()
	world = Node3D.new(); world.name = "World"; add_child(world); Match.world = world
	var map := GameMap.new(); map.name = "Map"; world.add_child(map); map.build()
	await get_tree().physics_frame; await get_tree().physics_frame
	for s in 2:
		var b := Base.create(s); world.add_child(b); var w := BaseWorks.new(); w.name = "Works"; w.side = s; b.add_child(w)
	for p in Defs.POINTS: world.add_child(CapturePoint.create(p.id))
	pc = PlayerControl.new(); pc.name = "PlayerControl"; add_child(pc)
	command = CommandView.new(); command.name = "CommandView"; add_child(command)
	hud = load("res://ui/hud.gd").new(); hud.name = "Hud"
	if &"command" in hud: hud.set(&"command", command)
	if &"command_view" in hud: hud.set(&"command_view", command)
	add_child(hud)
	if hud.has_signal(&"quit_to_menu"): hud.connect(&"quit_to_menu", func(): stop_match(); show_menu())
	if hud.has_signal(&"restart"): hud.connect(&"restart", func(): start(side, difficulty))
	for s in 2:
		var d := SideDirector.new(); world.add_child(d); d.setup(s)
		if Match.sides[s].is_ai or "--auto" in OS.get_cmdline_user_args(): EnemyCommander.attach(d)
	Match.running = true; Events.match_started.emit(); Sfx.ambience(true)
	_to_command(true); command.focus_on(Defs.BASE_POS[side] * .97, true)
	var air = map.atmosphere; air.warm(true); var cc: Transform3D = command.camera_transform(); Fx.warm(cc.origin - cc.basis.z * 20.0)
	for i in 4: await get_tree().process_frame
	air.warm(false); Fx.clear()
	_say("")
func stop_match() -> void:
	Match.running = false; Sfx.ambience(false); Fx.clear(); get_tree().paused = false
	for n in [hud, command, pc, world]: if is_instance_valid(n): n.queue_free()
	hud = null; command = null; pc = null; world = null; Match.player_soldier = null
func _say(t: String) -> void:
	if t == "": if is_instance_valid(_loading): _loading.get_parent().queue_free(); return
	var l := CanvasLayer.new(); l.layer = 100; add_child(l)
	var b := TextureRect.new(); Intro.picture(b, Intro.poster()); l.add_child(b)
	_loading = Label.new(); _loading.text = t; _loading.add_theme_font_size_override(&"font_size", 34); _loading.add_theme_font_override(&"font", UiKit.font(600)); _loading.add_theme_color_override(&"font_color", Color("f3e6bf")); _loading.add_theme_constant_override(&"outline_size", 12); _loading.add_theme_color_override(&"font_outline_color", Color("150c0a")); _loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _loading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; l.add_child(_loading); _loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 36)

func _on_possessed(s: Soldier) -> void:
	if pc == null: return
	_from = _active_cam().global_transform; _from_fov = _active_cam().fov
	pc.take(s); pc.cam.global_transform = _from; pc.cam.fov = _from_fov; pc.cam.make_current()
	command.set_active(false); mode = &"soldier"; _swoop = 0.0; _switched = 0.0; _dead_wait = 0.0
	pc.cam.make_current(); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if hud: hud.call(&"show_mode", mode)
	Events.view_changed.emit(mode); Sfx.ui(&"ui_tab")
func _on_released(s) -> void:
	if pc == null: return
	_last_pos = s.global_position if is_instance_valid(s) else _last_pos
	var dead: bool = not is_instance_valid(s) or not s.alive
	_from = pc.cam.global_transform; _from_fov = pc.cam.fov
	pc.release()
	if dead: _dead_wait = 1.6; _switched = 0.0
	else: _to_command(false)
func _active_cam() -> Camera3D:
	var c := get_viewport().get_camera_3d()
	return c if c else pc.cam
func _to_command(instant: bool) -> void:
	if command == null: return
	_dead_wait = 0.0; mode = &"command"
	if pc.active: _last_pos = pc.soldier.global_position; pc.release()
	command.set_active(true)
	if not instant: command.focus_on(_last_pos, true); _swoop = 0.0; pc.cam.make_current()
	else: _swoop = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; _switched = 0.0
	if hud: hud.call(&"show_mode", mode)
	Events.view_changed.emit(mode)
func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"drop_in") and mode == &"soldier" and _switched > .3 and _dead_wait <= 0.0 and not pc.blocked: Match.issue(Match.player_side, &"release"); get_viewport().set_input_as_handled()
var _spot_t := 0.0
var _spot_until := {}
## Fog of war: enemies show in command view only while one of your men can see or hear them.
func _physics_process(dt: float) -> void:
	if not Match.running: return
	_spot_t -= dt
	if _spot_t > 0.0: return
	_spot_t = .25
	var mine := Match.living(Match.player_side); var t := Ballistics.now()
	for s in Match.soldiers:
		if s.side == Match.player_side: s.spotted = true; continue
		var id: int = s.get_instance_id(); var reach := 78.0 * (1.3 if Match.has_upgrade(Match.player_side, &"optics") else 1.0) * (.7 if s.crouched else 1.0) * Weather.night_reach(s.global_position)
		for f in mine:
			var d: float = f.global_position.distance_to(s.global_position)
			if (s.since_shot < 1.5 and d < 130.0 and not Weather.hides(f.eye_pos(), s.chest_pos(), true)) or (d < reach and (d < 12.0 or f.can_see(s.chest_pos()))): _spot_until[id] = t + 2.5; break
		s.spotted = _spot_until.get(id, 0.0) > t
		if s.rig: s.rig.visible = s.spotted or mode != &"command" or "--auto" in OS.get_cmdline_user_args()
func _process(dt: float) -> void:
	if pc == null or command == null: return
	_switched += dt
	if _dead_wait > 0.0:
		_dead_wait -= dt
		pc.cam.global_position += Vector3.UP * dt * .5 + pc.cam.global_basis.z * dt * .4
		if _dead_wait <= 0.0: _to_command(false)
		return
	if _swoop < 1.0:
		_swoop = minf(1.0, _swoop + dt / SWOOP); var k := smoothstep(0.0, 1.0, _swoop)
		var to := pc.cam.global_transform if mode == &"soldier" else command.camera_transform()
		var to_fov: float = pc.fov if mode == &"soldier" else command.camera.fov
		var a := _from.basis.get_euler(); var b := to.basis.get_euler()   # turn without rolling the horizon
		pc.cam.global_transform = Transform3D(Basis.from_euler(Vector3(lerpf(a.x, b.x, k), lerp_angle(a.y, b.y, k), 0)), _from.origin.lerp(to.origin, 1.0 - pow(1.0 - k, 1.6)))
		pc.cam.fov = lerpf(_from_fov, to_fov, k)
		if _swoop >= 1.0 and mode == &"command": command.camera.make_current()
