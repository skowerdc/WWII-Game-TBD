class_name PlayerControl
extends Node3D
## Reads input for the possessed soldier and owns the third-person camera.
## Mouse look is applied the instant an event arrives; the body follows at physics rate and is interpolated.
var soldier: Soldier = null
var cam: Camera3D
var yaw := 0.0
var pitch := 0.0
var active := false
var blocked := false               ## HQ menu or pause open
var shoulder := 1.0
var _shoulder := 1.0
var _dist := 1.9
var fov := 70.0                    ## wanted field of view; main.gd may override the camera's during a swoop
var _h := 1.55
var _ads := 0.0
var _recoil := Vector2.ZERO        ## still to be applied
var _back := 0.0                   ## muzzle climb that settles again
var _shake := 0.0
var _crouch := false
var _ads_on := false
var _sprint := false
var _t := 0.0
var _want_slot := -1
var _origin := Vector3.ZERO
const SENS := 0.0022
var _dip_now := 0.0

func _ready() -> void:
	process_physics_priority = -10
	process_priority = 50
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam = Camera3D.new(); cam.near = 0.06; cam.far = 700.0; cam.fov = Settings.g(&"fov"); add_child(cam)
	Events.ui_blocking.connect(func(b): blocked = b)

func take(s: Soldier) -> void:
	release()
	soldier = s; active = true
	yaw = s.body_yaw; var d := s.aim_dir(); pitch = clampf(asin(d.y), -0.5, 0.5)
	_crouch = s.crouched; _ads_on = false; _sprint = false; _h = lerpf(1.55, 1.1, s.crouch_amount); _dist = 1.9; _back = 0.0; fov = Settings.g(&"fov"); _origin = Vector3.INF
	s.fired.connect(_on_fired); s.landed.connect(_on_landed)
	Events.soldier_hit.connect(_on_hit)
func release() -> void:
	if is_instance_valid(soldier) and soldier.fired.is_connected(_on_fired):
		soldier.fired.disconnect(_on_fired); soldier.landed.disconnect(_on_landed)
	if Events.soldier_hit.is_connected(_on_hit): Events.soldier_hit.disconnect(_on_hit)
	if is_instance_valid(soldier) and soldier.rig: soldier.rig.visible = true
	soldier = null; active = false
func shake(a: float) -> void: _shake = minf(1.0, _shake + a * float(Settings.g(&"camera_shake")))

func _on_fired() -> void:
	var k: float = soldier.wpn.kick * (0.35 if soldier.deployed else 1.0) * (0.75 if soldier.crouched else 1.0)
	_recoil += Vector2(randf_range(-.35, .35) * k, k * .62)
	shake(k * .09)
func _on_landed() -> void: _dip = minf(.16, soldier.land_speed * .02); shake(clampf(soldier.land_speed * .016 - .02, 0.0, .3))
var _dip := 0.0                    ## the camera sinks with the knees on landing
func _on_hit(s, _a, _z, amount: float) -> void:
	if s == soldier: shake(clampf(amount / 90.0, .15, .6)); _recoil += Vector2(randf_range(-1, 1), randf_range(-.4, .8))

func _unhandled_input(e: InputEvent) -> void:
	if not active or blocked: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := SENS * _sens()
		yaw = wrapf(yaw - e.screen_relative.x * m, -PI, PI)
		pitch = clampf(pitch - e.screen_relative.y * m * (-1.0 if Settings.g(&"invert_y") else 1.0), -1.3, 1.25)
	elif e.is_action_pressed(&"primary"): _want_slot = 0
	elif e.is_action_pressed(&"sidearm"): _want_slot = 1
	elif e.is_action_pressed(&"next_weapon") or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN): _want_slot = 1 - soldier.slot
	elif e.is_action_pressed(&"shoulder"): shoulder = -shoulder
	elif e.is_action_pressed(&"crouch") and Settings.g(&"crouch_toggle"): _crouch = not _crouch
	elif e.is_action_pressed(&"ads") and Settings.g(&"ads_toggle"): _ads_on = not _ads_on
	elif e.is_action_pressed(&"sprint"):
		if Settings.g(&"sprint_toggle"): _sprint = not _sprint
		_crouch = false
	elif e.is_action_pressed(&"jump"): _crouch = false
func _sens() -> float:
	if _ads < .5: return Settings.g(&"sens_hip")
	return float(Settings.g(&"sens_scope")) * .55 if soldier and soldier.wpn.has("scope") else float(Settings.g(&"sens_ads")) * .8

func _physics_process(dt: float) -> void:
	if not active or not is_instance_valid(soldier) or not soldier.alive: return
	var c := soldier.cmd
	if blocked:
		c.move = Vector3.ZERO; c.sprint = false; c.fire = false; c.ads = false; c.jump = false; c.reload = false; c.skill1 = false; c.skill2 = false
		return
	var i := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var pad := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down") if InputMap.has_action(&"look_left") else Vector2.ZERO
	if pad.length() > .12:
		var r := pad * pad.length() * 3.4 * _sens() * dt
		yaw -= r.x; pitch = clampf(pitch - r.y * .7, -1.3, 1.25)
	c.move = Basis(Vector3.UP, yaw) * Vector3(i.x, 0, i.y)
	if Settings.g(&"sprint_toggle"):
		if i.length() < .1: _sprint = false
	else: _sprint = Input.is_action_pressed(&"sprint")
	c.crouch = _crouch if Settings.g(&"crouch_toggle") else Input.is_action_pressed(&"crouch")
	c.ads = _ads_on if Settings.g(&"ads_toggle") else Input.is_action_pressed(&"ads")
	c.fire = Input.is_action_pressed(&"fire")
	if c.fire or c.ads: _sprint = _sprint and Settings.g(&"sprint_toggle") and false
	c.sprint = _sprint
	c.jump = Input.is_action_pressed(&"jump"); c.reload = Input.is_action_pressed(&"reload")
	c.skill1 = Input.is_action_pressed(&"skill_1"); c.skill2 = Input.is_action_pressed(&"skill_2")
	c.slot = _want_slot; _want_slot = -1
	c.aim = _aim_target()

func _aim_target() -> Vector3:
	var f := -cam.global_basis.z if cam.is_current() else _dir()
	var o := cam.global_position
	# start at the soldier's depth so nothing between camera and soldier is ever the target
	o += f * maxf(0.0, (soldier.eye_pos() - o).dot(f) + .35)
	var reach: float = soldier.wpn.range
	var far := reach
	var h := Ballistics.ray(o, o + f * reach, Defs.L_WORLD)
	if h: far = o.distance_to(h.position)
	for s in Match.soldiers:
		if s == soldier: continue
		var z := Ballistics.hit_soldier(s, o, f, far)
		if z: far = minf(far, z.t)
	return o + f * maxf(far, 1.5)

func _dir() -> Vector3: return Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD

func _process(dt: float) -> void:
	if not active or not is_instance_valid(soldier) or not soldier.alive: return
	_t += dt
	var step := _recoil * (1.0 - exp(-32.0 * dt)); _recoil -= step
	yaw -= deg_to_rad(step.x); pitch = clampf(pitch + deg_to_rad(step.y), -1.3, 1.25); _back += step.y
	if soldier.since_shot > .1:
		var r := _back * (1.0 - exp(-7.0 * dt)); _back -= r; pitch -= deg_to_rad(r * .55)
	cam.global_transform = view(dt)

## Camera transform for this frame. Also used as the target of the drop-in swoop.
func view(dt: float) -> Transform3D:
	var o := soldier.get_global_transform_interpolated().origin
	# absorb steps and rough ground without delaying sideways movement
	if not _origin.is_finite() or _origin.distance_to(o) > 2.0: _origin = o
	_origin = Vector3(o.x, lerpf(_origin.y, o.y, 1.0 - exp(-18.0 * dt)), o.z)
	_ads = soldier.ads_amount
	var a := smoothstep(0.0, 1.0, _ads)
	var scoped: bool = soldier.wpn.has("scope")
	_h = lerpf(_h, lerpf(1.58, 1.12, smoothstep(0, 1, soldier.crouch_amount)), 1.0 - exp(-14.0 * dt))
	_shoulder = lerpf(_shoulder, shoulder, 1.0 - exp(-12.0 * dt))
	var b := Basis.from_euler(Vector3(pitch, yaw, 0))
	_dip_now = lerpf(_dip_now, _dip, 1.0 - exp(-22.0 * dt)); _dip = lerpf(_dip, 0.0, 1.0 - exp(-9.0 * dt))
	var pivot := _origin + Vector3.UP * (_h - _dip_now)
	var side := lerpf(.52, .56, a) * _shoulder
	var back := lerpf(1.85 + (.25 if soldier.sprinting else 0.0), 1.28, a)
	var want_side := pivot + Basis(Vector3.UP, yaw) * Vector3(side, .06, 0)
	var h := Ballistics.ray(pivot, want_side + (want_side - pivot).normalized() * .18, Defs.L_WORLD)
	if h: want_side = pivot + (want_side - pivot).normalized() * maxf(0.0, pivot.distance_to(h.position) - .18)
	var free := _clear(want_side, b.z, back)
	_dist = free if free < _dist else lerpf(_dist, free, 1.0 - exp(-9.0 * dt))
	var pos := want_side + b.z * _dist
	if scoped and a > 0.0:
		pos = pos.lerp(soldier.get_global_transform_interpolated().origin + Vector3.UP * (soldier.eye_height() + .02) - b.z * .25, smoothstep(.55, 1.0, a))
	if soldier.rig: soldier.rig.visible = not (scoped and _ads > .8) and _dist > .42
	_shake = maxf(0.0, _shake - dt * 2.4)
	var q := _shake * _shake * .035
	var rot := b * Basis.from_euler(Vector3(sin(_t * 47.0) * q, sin(_t * 39.0 + 1.0) * q, sin(_t * 31.0 + 2.0) * q * .7))
	if scoped and a > .9:
		var w := .0011 * (.35 if soldier.power_on(&"eagle_eye") else 1.0) * (.5 if soldier.crouched else 1.0)
		rot = rot * Basis.from_euler(Vector3(sin(_t * 1.3) * w, sin(_t * .83) * w * 1.3, 0))
	var base: float = Settings.g(&"fov")
	var goal := lerpf(base + (4.0 if soldier.sprinting else 0.0), float(soldier.wpn.zoom), a)
	fov = lerpf(fov, goal, 1.0 - exp((-26.0 if scoped else -16.0) * dt)); cam.fov = fov
	return Transform3D(rot, pos)

func _clear(from: Vector3, back: Vector3, d: float) -> float:
	var s := SphereShape3D.new(); s.radius = .16
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = s; q.transform = Transform3D(Basis.IDENTITY, from); q.motion = back * d; q.collision_mask = Defs.L_WORLD
	return maxf(.12, d * Ballistics.space().cast_motion(q)[0])
