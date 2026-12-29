class_name SoldierRig
extends Node3D
## Draws a soldier. All motion is procedural: joint positions are computed, then bones are pointed at them,
## so hands stay on the weapon, feet do not slide and every transition blends.
const J := {  # rest joints in Godot space, right side; left mirrors X
	"Hips": Vector3(0,.95,0), "Spine": Vector3(0,1.08,0), "Chest": Vector3(0,1.25,0), "Neck": Vector3(0,1.5,0), "Head": Vector3(0,1.58,0), "Top": Vector3(0,1.8,0),
	"UpperArm": Vector3(.19,1.44,0), "LowerArm": Vector3(.34,1.21,0), "Hand": Vector3(.49,.99,0), "Tip": Vector3(.55,.90,0),
	"UpperLeg": Vector3(.1,.92,0), "LowerLeg": Vector3(.11,.5,-.01), "Foot": Vector3(.11,.09,.02), "Toe": Vector3(.11,.03,-.15)}
const BONES := ["Hips","Spine","Chest","Neck","Head","UpperArm.L","LowerArm.L","Hand.L","UpperArm.R","LowerArm.R","Hand.R","UpperLeg.L","LowerLeg.L","Foot.L","UpperLeg.R","LowerLeg.R","Foot.R"]
const NEXT := {"Hips":"Spine","Spine":"Chest","Chest":"Neck","Neck":"Head","Head":"Top","UpperArm":"LowerArm","LowerArm":"Hand","Hand":"Tip","UpperLeg":"LowerLeg","LowerLeg":"Foot","Foot":"Toe"}
const CUT := {&"head":["Head"], &"arm_l":["UpperArm.L"], &"arm_r":["UpperArm.R"], &"leg_l":["LowerLeg.L"], &"leg_r":["LowerLeg.R"]}
var soldier: Soldier
var posed := false
var on_show := false             ## drawn without physics (portraits, tests)
var skel: Skeleton3D
var mesh: MeshInstance3D
var gun: Node3D
var gun_mag: Node3D
var gun_bolt: Node3D
var p := {}                      ## current joint positions, local to this node
var cut := {}
var _idx := {}
var _rest := {}                  ## bone -> rest global Basis
var _frame := {}                 ## bone -> rest frame inverse * rest basis
var _parent := {}
var _g_muzzle := Vector3(0,.03,-.75); var _g_left := Vector3(0,0,-.38); var _g_sight := Vector3(0,.07,.05); var _g_mag := Vector3(0,-.06,-.12)
var _gun_x := Transform3D(Basis.IDENTITY, Vector3(.15,1.25,-.3))
var _phase := 0.0; var _move_w := 0.0; var _aim_w := 0.0; var _sprint_w := 0.0; var _lean := Vector2.ZERO
var _vel := Vector3.ZERO; var _kick := 0.0; var _kick_v := 0.0; var _flinch := Vector3.ZERO; var _throw := 0.0; var _bolt := 9.0; var _land := 0.0
var _yaw := 0.0; var _step_side := 1; var _breath := randf() * 9.0; var _drawn := 0.0; var _blood := 0.0; var _mats: Array = []
var _rag := {}; var _rag_old := {}; var _rag_t := -1.0; var _rag_links: Array = []; var _g_butt := .29; var _pistol := false; var _slung: Node3D; var _draw := 0.0; var _ready_done := false; var _overlay: StandardMaterial3D; var _slump := 1.0 if randf() < .5 else -1.0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var path := "res://assets/soldiers/%s_%s.glb" % ["us" if soldier.side == 0 else "de", soldier.role]
	var scene: Node3D = load(path).instantiate() if ResourceLoader.exists(path) else null
	if scene:
		add_child(scene)
		skel = scene.find_children("*", "Skeleton3D", true, false)[0]
		mesh = scene.find_children("*", "MeshInstance3D", true, false)[0]
	else: _make_box_man()
	_index()
	_own_materials()
	_load_gun()
	soldier.switched.connect(_load_gun); _ready_done = true
	soldier.landed.connect(func(): _land = 1.0; _land_k = clampf(soldier.land_speed / 4.4, .25, 1.5); Sfx.play(&"step", soldier.global_position, 0.78, 2.0 + _land_k * 5.0))
	_yaw = soldier.body_yaw
	_pose(0.016); _apply()

func _index() -> void:
	for b in BONES:
		var i := skel.find_bone(b)
		if i < 0: i = skel.find_bone(b.replace(".", "_"))
		_idx[b] = i
		_parent[b] = skel.get_bone_parent(i)
		var a := _jr(b); var d := (_jr(_next(b)) - a).normalized()
		_frame[b] = _basis(d, _rest_hint(b)).inverse() * skel.get_bone_global_rest(i).basis
	skel.reset_bone_poses()
func _next(b: String) -> String:
	var side := b.right(2) if b.contains(".") else ""
	return NEXT[b.trim_suffix(side) if side else b] + (side if side else "")
func _jr(b: String) -> Vector3:
	var side := b.right(2) if b.contains(".") else ""
	var v: Vector3 = J[b.trim_suffix(side) if side else b]
	return Vector3(-v.x, v.y, v.z) if side == ".L" else v
func _rest_hint(b: String) -> Vector3: return Vector3.UP if b.begins_with("Foot") else Vector3.FORWARD
static func _basis(d: Vector3, hint: Vector3) -> Basis:
	var x := d.cross(hint)
	if x.length_squared() < 1e-6: x = d.cross(Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.UP)
	x = x.normalized()
	return Basis(x, d, x.cross(d))

func _own_materials() -> void:
	for i in mesh.mesh.get_surface_count():
		var m: Material = mesh.get_active_material(i)
		if m is StandardMaterial3D: m = m.duplicate(); mesh.set_surface_override_material(i, m); _mats.append(m)
	mesh.custom_aabb = AABB(Vector3(-1.6,-1.2,-1.6), Vector3(3.2,3.6,3.2))
func _load_gun() -> void:
	if is_instance_valid(gun): gun.queue_free(); gun = null; gun_mag = null; gun_bolt = null
	_g_muzzle = Vector3(0,.03,-.75); _g_left = Vector3(0,0,-.38); _g_sight = Vector3(0,.07,.05); _g_mag = Vector3(0,-.06,-.12)
	_pistol = soldier.wpn.model == "pistol"
	var path := "res://assets/weapons/%s.glb" % soldier.weapon
	if ResourceLoader.exists(path):
		gun = load(path).instantiate()
		var get_p := func(n: String, d: Vector3) -> Vector3:
			var q := gun.find_child(n, true, false) as Node3D
			if q == null: return d
			var x := q.transform; var r := q.get_parent()
			while r and r != gun: x = (r as Node3D).transform * x; r = r.get_parent()
			return x.origin
		_g_muzzle = get_p.call("Muzzle", _g_muzzle); _g_left = get_p.call("LeftHand", _g_left); _g_sight = get_p.call("Sight", _g_sight); _g_mag = get_p.call("Mag", _g_mag)
		gun_mag = gun.find_child("MagMesh", true, false); gun_bolt = gun.find_child("BoltMesh", true, false)
	else:
		gun = Node3D.new(); var m := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(.05,.08,.95); m.mesh = b; m.position = Vector3(0,0,-.25)
		var mt := StandardMaterial3D.new(); mt.albedo_color = Color(.2,.12,.06); m.material_override = mt; gun.add_child(m)
	add_child(gun)
	_g_butt = .02
	if not _pistol: for m: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false): _g_butt = maxf(_g_butt, (m.transform * m.get_aabb()).end.z)
	_draw = 1.0 if _ready_done else 0.0
	# the rifle hangs across the back while the pistol is out
	if is_instance_valid(_slung): _slung.queue_free(); _slung = null
	if _pistol:
		var sp := "res://assets/weapons/%s.glb" % soldier.guns[0].id
		if ResourceLoader.exists(sp): _slung = load(sp).instantiate(); add_child(_slung)

func muzzle_pos() -> Vector3: return (global_transform * _gun_x) * _g_muzzle
func gun_xform() -> Transform3D: return global_transform * _gun_x
func eye_local() -> Vector3: return p.get("Head", J.Head) + Vector3(0,.1,-.09)
## [zone, a, b, radius] in world space
func zones() -> Array:
	var g := global_transform; var out := []
	if not cut.has("Head"): out.append([&"head", g * (p.Head + (p.Top - p.Head) * .35), g * (p.Head + (p.Top - p.Head) * .75), .115])
	out.append([&"torso", g * p.Hips, g * (p.Chest.lerp(p.Neck, .7)), .185])
	for s in [".L", ".R"]:
		var z := "l" if s == ".L" else "r"
		out.append([StringName("arm_" + z), g * p["UpperArm" + s], g * p["LowerArm" + s], .065]); out.append([StringName("arm_" + z), g * p["LowerArm" + s], g * p["Hand" + s], .055])
		out.append([StringName("leg_" + z), g * p["UpperLeg" + s], g * p["LowerLeg" + s], .085]); out.append([StringName("leg_" + z), g * p["LowerLeg" + s], g * p["Foot" + s], .07])
	return out

func on_fire() -> void:
	_kick_v += 3.4 * float(soldier.wpn.kick) / 1.5
	if soldier.wpn.has("bolt"): _bolt = 0.0
func on_throw() -> void: _throw = 1.0
func on_hit(_zone: StringName, dir: Vector3, amount: float) -> void:
	_flinch += global_basis.inverse() * dir * clampf(amount / 70.0, .3, 1.3)

func _process(dt: float) -> void:
	if soldier == null: return
	if _rag_t >= 0.0:
		_ragdoll(dt); return
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(global_position) if cam else 0.0
	if cam and cam.fov < 40.0 and cam.global_position.y > 30.0: d *= 0.4
	_drawn += dt
	var skip := 0.0 if soldier.is_player or d < 25.0 else (1.0 / 40.0 if d < 60.0 else (1.0 / 24.0 if d < 130.0 else 1.0 / 10.0))
	if _drawn < skip: return
	if cam and d > 6.0 and not cam.is_position_in_frustum(global_position + Vector3.UP): 
		if d > 20.0: posed = false; _drawn = minf(_drawn, .1); return
	_pose(minf(_drawn, .1)); _apply(); _drawn = 0.0
	_look()

func _look() -> void:
	var want := clampf(1.0 - soldier.hp / soldier.max_hp, 0, 1) if Settings.g(&"gore") else 0.0
	if absf(want - _blood) > .02:
		_blood = want
		for m in _mats: m.albedo_color = Color.WHITE.lerp(Color(.95,.62,.58), _blood * .8)
	var ps = Match.player_soldier
	var show: bool = is_instance_valid(ps) and ps.alive and ps.side != soldier.side and ps.power_on(&"eagle_eye") and ps.global_position.distance_to(global_position) < 140.0
	if show and _overlay == null:
		_overlay = StandardMaterial3D.new(); _overlay.no_depth_test = true; _overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _overlay.albedo_color = Color(1,.45,.15,.38)
	mesh.material_overlay = _overlay if show else null

func _ex(cur: float, to: float, rate: float, dt: float) -> float: return lerpf(cur, to, 1.0 - exp(-rate * dt))

func _pose(dt: float) -> void:
	var s := soldier
	posed = true
	_yaw = lerp_angle(_yaw, s.body_yaw, 1.0 - exp(-24.0 * dt))
	rotation = Vector3(0, _yaw, 0)
	var inv := Basis(Vector3.UP, -_yaw)
	var v := inv * Vector3(s.velocity.x, 0, s.velocity.z)
	_vel = _vel.lerp(v, 1.0 - exp(-14.0 * dt))
	var sp := _vel.length()
	_move_w = _ex(_move_w, smoothstep(.15, 1.1, sp), 14, dt)
	_sprint_w = _ex(_sprint_w, 1.0 if s.sprinting else 0.0, 10, dt)
	var aiming: bool = s.is_player or s.since_shot < 2.0 or s.cmd.ads or s.cmd.fire
	_aim_w = _ex(_aim_w, 0.0 if s.sprinting else (1.0 if aiming else 0.0), 13, dt)
	_lean = _lean.lerp(Vector2(clampf(_vel.x * .022, -.12, .12), clampf(_vel.z * .03, -.16, .1)), 1.0 - exp(-8.0 * dt))
	var left := dt   # small steps keep the recoil spring stable for distant men drawn at a low rate
	while left > 0.0:
		var h := minf(left, .012); left -= h; _kick_v -= (_kick * 420.0 + _kick_v * 30.0) * h; _kick = clampf(_kick + _kick_v * h, -.05, .14)
	_flinch = _flinch.lerp(Vector3.ZERO, 1.0 - exp(-9.0 * dt)); _throw = maxf(0, _throw - dt * 1.7); _land = maxf(0, _land - dt * 2.6); _bolt += dt; _breath += dt
	var c := smoothstep(0, 1, s.crouch_amount); var ground := s.is_on_floor() or on_show
	var vaulting := s.vault_left > 0.0; _climb = _ex(_climb, 1.0 if vaulting else 0.0, 18, dt); _air_w = _ex(_air_w, 0.0 if ground and not vaulting else 1.0, 26 if ground else 20, dt)
	var rise := clampf(s.velocity.y / 3.6, -1.0, 1.0); var lq := 1.0 - _land; var sink := smoothstep(0.0, .22, lq) * (1.0 - smoothstep(.22, 1.0, lq)) * _land_k     # knees take the landing quickly and push up slowly
	# --- feet and hips
	# One cycle is two steps. Each foot is planted for `duty` of it and moves back exactly as fast as the body goes forward, so nothing slides.
	var cad := (.52 + 1.22 * (1.0 - exp(-sp / 3.5))) * lerpf(1.0, 1.18, c); var reach := clampf(.52 + sp * .16, .5, 1.12) * lerpf(1.0, .72, c)
	var duty := clampf(reach * cad / maxf(sp, .1), .24, .66); reach = minf(reach, duty * sp / cad)
	var before := fposmod(_phase, 1.0)
	_phase += cad * dt * smoothstep(.05, .4, sp)
	var after := fposmod(_phase, 1.0)
	if ground and not vaulting and _move_w > .5 and ((before < .5) != (after < .5)): Sfx.play(&"step", global_position, 1.0, (-9.0 if s.crouched else (2.0 if s.sprinting else 0.0)) - (4.0 if s.is_player else 0.0))
	var dir := _vel / sp if sp > .05 else Vector3.FORWARD
	var run_w := smoothstep(2.6, 4.6, sp)
	# hips turn toward the way he walks; walking back they stay facing front
	var way := atan2(-dir.x, -dir.z); if absf(way) > PI * .5: way = wrapf(way + PI, -PI, PI)
	_hip_yaw = lerpf(_hip_yaw, clampf(way, -.85, .85) * _move_w, 1.0 - exp(-10.0 * dt)); var go := -1.0 if dir.z > .2 else 1.0
	var cyc := _phase * TAU; var mid := cyc - duty * PI
	var pelvis := Basis(Vector3.UP, _hip_yaw - cos(cyc) * lerpf(.10, .20, run_w) * _move_w * go)
	var bob := cos(mid * 2.0) * lerpf(.016, -.034, run_w) * _move_w                 # walking he rises over the planted leg, running he sinks into it
	var hip_y := lerpf(.93, .56, c) - lerpf(.022, .062, run_w) * _move_w * (1.0 - c * .6) + bob * (1.0 - c * .5) - sink * .24 * (1.0 - c * .6) + .05 * maxf(rise, 0.0) * _air_w * (1.0 - _climb)
	var hips := Vector3(0, hip_y, lerpf(0, .05, c)) + pelvis * Vector3(-cos(mid) * lerpf(.026, .012, run_w) * _move_w, 0, 0) + dir * .05 * run_w
	hips += _flinch * .03; if _climb > .01: hips.y -= .30 * _climb * sin(clampf((1.0 - s.vault_left / s.vault_time) * 1.1, 0.0, 1.0) * PI)     # low over the wall, legs to the side
	for side in [-1.0, 1.0]:
		var n := ".L" if side < 0 else ".R"
		var stand := Vector3(.115 * side, .09, -.09 if side < 0 else .1)
		var kneel := Vector3(.13 * side, .09 if side < 0 else .1, -.3 if side < 0 else .3)
		var still := stand.lerp(kneel, c)
		var u := fposmod(_phase + (.5 if side > 0 else 0.0), 1.0)
		var step := pelvis * Vector3(lerpf(.085, .055, run_w) * side, 0, 0); step.y = .09; var roll := 0.0    # roll above zero: toes down
		if u < duty:
			var q := u / duty; var off := smoothstep(.58, 1.0, q)
			step += dir * reach * (.46 - q); roll = lerpf(lerpf(-.38, -.10, run_w) * (1.0 - smoothstep(0.0, .22, q)), lerpf(.55, .85, run_w), off)
			step.y += sin(maxf(roll, 0.0)) * .13 + maxf(-roll, 0.0) * .05; step += dir * off * .05
		else:
			var w := (u - duty) / (1.0 - duty); var e := lerpf(w, smoothstep(0.0, 1.0, w), .75)
			step += dir * (reach * lerpf(-.54, .46, e) + sin(w * PI) * lerpf(.02, .06, run_w) + (1.0 - w) * .05)
			var kick := lerpf(.10, .44, run_w) + .12 * _sprint_w                                           # heel comes up behind, then the knee drives through
			step.y += kick * pow(sin(pow(w, .72) * PI), 1.2) + .11 * (1.0 - smoothstep(0.0, .35, w)); roll = lerpf(lerpf(.65, 1.25, run_w), lerpf(-.38, -.10, run_w), smoothstep(.12, .95, w))
		roll *= go
		var ft := still.lerp(step, _move_w); roll *= _move_w
		if _air_w > .01:      # driving knee up and the other leg trailing on the way up, both reaching for the ground on the way down
			var run_j := clampf(sp / 3.5, 0.0, 1.0); var up := maxf(rise, 0.0); var dn := maxf(-rise, 0.0); var tuck := 1.0 - absf(rise); var lead: bool = side < 0
			var fly := Vector3(.12 * side, .12 + (.30 if lead else .05) * up * run_j + (.24 if lead else .20) * tuck, lerpf(-.03, -.27, run_j) if lead else lerpf(.05, .30 * up + .14 * tuck - .02 * dn, run_j)); var fr := (.15 * up - .30 * dn) if lead else (.95 * up * run_j + .4 * tuck)
			if _climb > .01:
				var vq := 1.0 - s.vault_left / s.vault_time; var swing_over := sin(clampf(vq * 1.15, 0.0, 1.0) * PI)
				fly = fly.lerp(Vector3(.12 * side + .30 * swing_over, .14 + (.30 if not lead else .20) * swing_over, (.30 if not lead else .12) - .42 * smoothstep(.35, 1.0, vq)), _climb); fr = lerpf(fr, .35, _climb)
			ft = ft.lerp(fly, _air_w); roll = lerpf(roll, fr, _air_w)
		if _move_w < .4 and c > .5 and side > 0: roll = .9 * c
		var ul := hips + pelvis * Vector3(.1 * side, -.03 - .012 * cos(mid) * side * _move_w, 0)
		var kn := _ik(ul, ft, .42, .41, (pelvis * Vector3(.10 * side, .1, -1)).normalized())
		p["UpperLeg" + n] = ul; p["LowerLeg" + n] = kn[0]; p["Foot" + n] = kn[1]
		p["Toe" + n] = kn[1] + pelvis * Vector3(.03 * side * (1.0 - _move_w), -.06, -.17).rotated(Vector3.RIGHT, -roll)
	# --- torso
	var look: Vector3 = inv * s.aim_dir()
	var pitch := asin(clampf(look.y, -.95, .95)); var twist := clampf(atan2(-look.x, -look.z), -1.1, 1.1)
	var fwd_lean := lerpf(.05, .1, _aim_w) + .26 * _sprint_w + .07 * run_w * _move_w - _lean.y * .8 + .16 * c - pitch * .28 * _aim_w + sink * .22 + _air_w * (.10 * maxf(rise, 0.0) - .05 * maxf(-rise, 0.0)) + _climb * .42
	var swing := cos(cyc) * lerpf(.07, .15, run_w) * _move_w * go * (1.0 - .72 * _aim_w)      # shoulders turn against the hips
	var tb := Basis(Vector3.UP, twist * .55 - .32 * _aim_w + swing + _hip_yaw * .25) * Basis(Vector3.RIGHT, -fwd_lean) * Basis(Vector3.BACK, -_lean.x + -cos(mid) * .025 * _move_w)
	tb = Basis(Vector3(_flinch.z, 0, -_flinch.x) * .25 + Vector3(0, 1e-5, 0), 1.0) * tb if false else tb
	var breathe := sin(_breath * 1.7) * .004
	p.Hips = hips; p.Spine = hips + tb.slerp(pelvis, .6) * Vector3(0,.13,0); p.Chest = p.Spine + tb.slerp(pelvis, .2) * Vector3(0,.17,0)
	p.Neck = p.Chest + tb * Vector3(0,.25 + breathe,0) + _flinch * .05
	var hb := Basis(Vector3.UP, twist * .9) * Basis(Vector3.RIGHT, pitch * .75 - .1 * _aim_w)
	var ads := smoothstep(0, 1, s.ads_amount)
	var cheek := ads * (0.0 if _pistol else 1.0)
	hb = hb * Basis(Vector3.BACK, -.2 * cheek)   # head tips over the stock
	p.Head = p.Neck + tb.slerp(hb, .5) * Vector3(0,.08,0) + _flinch * .04
	p.Top = p.Head + hb * Vector3(0,.22,0)
	# --- weapon
	var ab := Basis.looking_at(look, Vector3.UP) if absf(look.y) < .98 else Basis.IDENTITY
	# Shouldered: the butt sits in the shoulder pocket, the head comes forward and down to the sights,
	# and the stock passes beside the jaw, never through it.
	p.Head += ab * Vector3(.036, -.035, -.085) * cheek; p.Top = p.Head + hb * Vector3(0,.22,0)
	var eye: Vector3 = p.Head + hb * Vector3(.032, .1, -.085)
	var hip_o: Vector3; var sight_o: Vector3
	if _pistol:
		sight_o = eye - ab * _g_sight; hip_o = p.Neck + ab * Vector3(.13, -.16, -.4)
	else:
		var local: Vector3 = ab.inverse() * (eye - p.Neck)
		sight_o = p.Neck + ab * Vector3(.118, local.y - _g_sight.y, -.105 - _g_butt)
		hip_o = p.Neck + ab * Vector3(.165, -.19, -.11 - _g_butt)
	var aim_x := Transform3D(ab, hip_o.lerp(sight_o, ads))
	var sway := Vector3(-cos(mid) * .010, bob * .35 / maxf(_move_w, .01), 0) * _move_w
	var ready := Transform3D(tb * Basis.from_euler(Vector3(-.55, .75, .1)), p.Chest + tb * Vector3(.13, -.06, -.27))
	var run_x := Transform3D(tb * Basis.from_euler(Vector3(.45 + sin(mid * 2.0) * .07, .92 + cos(cyc) * .16, .22)), p.Chest + tb * Vector3(.10 + cos(cyc) * .035, -.05 + bob * .5, -.27 - cos(cyc) * .04))
	if _pistol:
		ready = Transform3D(ab * Basis.from_euler(Vector3(-.7, .15, 0)), p.Chest + tb * Vector3(.1, .02, -.33)); run_x = Transform3D(tb * Basis.from_euler(Vector3(.9 + sin(_phase * TAU) * .2, .2, 0)), p.Chest + tb * Vector3(.2, .05, -.26 + sin(_phase * TAU) * .06))
	var gx := ready.interpolate_with(aim_x, _aim_w).interpolate_with(run_x, _sprint_w)
	gx.origin += ab * (sway * (1.0 - ads * .7) + Vector3(0, 0, _kick * .8)) + _flinch * .05
	gx.basis = gx.basis * Basis(Vector3.RIGHT, _kick * (1.2 - ads * .5))
	_draw = maxf(0.0, _draw - dt / (.3 if _pistol else .45))
	if _draw > 0.0:   # weapon comes up from the holster or off the shoulder
		var dq := smoothstep(0.0, 1.0, _draw); gx.origin += Vector3(.1, -.42, .12) * dq; gx.basis = gx.basis * Basis(Vector3.RIGHT, -1.1 * dq)
	if _slung:   # flat against the pack, muzzle over the left shoulder, away from the aiming view
		var up := Vector3(-.42, .9, 0).normalized(); var zz := -up; var yy := Vector3.BACK
		_slung.transform = Transform3D(tb * Basis(yy.cross(zz), yy, zz), p.Chest + tb * (Vector3(.05, -.16, .3) - up * .1))
	var left_t := _g_left; var right_off := Vector3.ZERO
	if gun_mag: gun_mag.visible = true
	if s.is_reloading():
		var t := 1.0 - s.reload_left / s.reload_total
		var tilt := sin(clampf(t * 1.15, 0, 1) * PI)
		gx.basis = gx.basis * Basis.from_euler(Vector3(.22, .0, .45) * tilt); gx.origin += Vector3(0, -.05, .03) * tilt
		var belt: Vector3 = gx.affine_inverse() * (hips + Vector3(-.2, .02, -.12))
		if t < .2: left_t = _g_left.lerp(_g_mag, smoothstep(0, .2, t))
		elif t < .42: left_t = _g_mag.lerp(belt, smoothstep(.2, .42, t))
		elif t < .68: left_t = belt.lerp(_g_mag, smoothstep(.42, .66, t))
		elif t < .78: left_t = _g_mag
		else: left_t = _g_mag.lerp(_g_left, smoothstep(.78, .95, t))
		if gun_mag: gun_mag.visible = t < .22 or t > .66
	if s.wpn.has("bolt") and _bolt > .12 and _bolt < .85 and not s.is_reloading():
		var bt := (_bolt - .12) / .73; var pull := sin(bt * PI)
		right_off = Vector3(.035, .06, -.03 + pull * .1) * smoothstep(0, .2, minf(bt, 1.0 - bt)); gx.basis = gx.basis * Basis(Vector3.BACK, -.12 * pull)
		if gun_bolt: gun_bolt.position.z = pull * .08
		if _bolt - dt <= .14: Sfx.play(&"bolt", global_position + Vector3.UP * 1.4)
	_gun_x = gx if dt > .05 else Transform3D(_gun_x.basis.slerp(gx.basis.orthonormalized(), 1.0 - exp(-38.0 * dt)), _gun_x.origin.lerp(gx.origin, 1.0 - exp(-42.0 * dt)))
	# --- arms
	var tr: Vector3 = _gun_x * (Vector3(.0, -.02, .02) + right_off); var tl: Vector3 = _gun_x * left_t
	if _throw > 0:
		var q := 1.0 - _throw
		tl = p.Neck + ab * (Vector3(-.35, .28, .25).lerp(Vector3(-.12, .2, -.55), smoothstep(.15, .5, q))).lerp(ab.inverse() * (tl - p.Neck), smoothstep(.6, 1.0, q))
	if _climb > .05: tl = tl.lerp(Vector3(-.30, clampf(s.vault_top - s.global_position.y + .04, .1, 1.3), -.34 + .5 * smoothstep(.3, 1.0, 1.0 - s.vault_left / s.vault_time)), _climb)     # left hand on the wall
	for side in [-1.0, 1.0]:
		var n := ".L" if side < 0 else ".R"; var t: Vector3 = tl if side < 0 else tr
		var sh: Vector3 = p.Chest + tb * Vector3(.19 * side, .19, 0) + ab * (Vector3(.02, 0, -.055) if side < 0 else Vector3(-.005, .06 * cheek, -.055)) * _aim_w
		if side < 0 and not s.is_reloading() and _throw <= 0.0:   # short arms, long rifle: slide the hand back along the stock until it reaches
			var over := (t - sh).length() - .6
			if over > 0.0: t += _gun_x.basis.z * minf(over * 1.15, .14)
		var hd := (_gun_x.basis * (Vector3(-.12, -.35, -1) if side > 0 else (Vector3(.55, .1, -.8) if _pistol else Vector3(.45, .55, -.7)))).normalized()
		var w := t - hd * .075
		var hint := (tb * Vector3(.75 * side, -.8, .12)).normalized()
		var el := _ik(sh, w, .274, .266, hint)
		p["UpperArm" + n] = sh; p["LowerArm" + n] = el[0]; p["Hand" + n] = el[1]; p["Tip" + n] = el[1] + hd * .108
	gun.transform = _gun_x
	gun.visible = not cut.has("LowerArm.R")
	_hints = {"p": pelvis * Vector3.FORWARD, "t": tb * Vector3.FORWARD, "h": hb * Vector3.FORWARD}
var _hip_yaw := 0.0
var _air_w := 0.0; var _climb := 0.0; var _land_k := 1.0
var _hints := {"p": Vector3.FORWARD, "t": Vector3.FORWARD, "h": Vector3.FORWARD}

## Two-bone reach. Returns [middle joint, end joint]; the end is pulled in if out of reach.
static func _ik(a: Vector3, t: Vector3, l1: float, l2: float, hint: Vector3) -> Array:
	var d := t - a; var len := d.length()
	var mx := l1 + l2 - .004
	if len > mx: d *= mx / len; len = mx
	len = maxf(len, absf(l1 - l2) + .02)
	var n := d.normalized(); var x := (l1 * l1 - l2 * l2 + len * len) / (2.0 * len); var h := sqrt(maxf(0, l1 * l1 - x * x))
	var pole := (hint - n * hint.dot(n)).normalized()
	return [a + n * x + pole * h, a + n * len]

func _apply() -> void:
	var gl := []; gl.resize(skel.get_bone_count())
	for b in BONES:
		var i: int = _idx[b]
		var a: Vector3 = p[b]; var d: Vector3 = p[_next(b)] - a
		if d.length_squared() < 1e-7: d = Vector3.UP * .01
		var hint: Vector3 = _hints.t
		if b == "Head" or b == "Neck": hint = _hints.h
		elif b == "Hips": hint = _hints.p
		elif b.begins_with("Foot"): hint = Vector3.UP
		elif b.begins_with("UpperArm") or b.begins_with("LowerArm") or b.begins_with("Hand"):
			var sd: String = b.right(2); hint = (p["LowerArm" + sd] - p["UpperArm" + sd].lerp(p["Hand" + sd], .5)); hint = -hint if hint.length_squared() > 1e-5 else Vector3.FORWARD
		elif b.contains("Leg"):
			var sd: String = b.right(2); hint = (p["LowerLeg" + sd] - p["UpperLeg" + sd].lerp(p["Foot" + sd], .5)); hint = hint if hint.length_squared() > 4e-4 else _hints.p
		var gt := Transform3D((_basis(d.normalized(), hint) * _frame[b]).orthonormalized(), a)
		if cut.has(b): gt.basis = gt.basis.scaled(Vector3.ONE * .001)
		gl[i] = gt
		var pr: int = _parent[b]
		var l := (gl[pr] as Transform3D).affine_inverse() * gt if pr >= 0 and gl[pr] != null else skel_inv(pr) * gt
		skel.set_bone_pose(i, l)
func skel_inv(pr: int) -> Transform3D: return skel.get_bone_global_rest(pr).affine_inverse() if pr >= 0 else Transform3D.IDENTITY

# ---------- death, ragdoll and dismemberment
const LINKS := [["Hips","Spine"],["Spine","Chest"],["Chest","Neck"],["Neck","Head"],["Head","Top"],["Hips","Chest"],["Spine","Neck"],["Chest","Head"],["Neck","Top"],
	["Chest","UpperArm.L"],["Chest","UpperArm.R"],["UpperArm.L","UpperArm.R"],["Neck","UpperArm.L"],["Neck","UpperArm.R"],["Hips","UpperArm.L"],["Hips","UpperArm.R"],
	["UpperArm.L","LowerArm.L"],["LowerArm.L","Hand.L"],["Hand.L","Tip.L"],["LowerArm.L","Tip.L"],["UpperArm.R","LowerArm.R"],["LowerArm.R","Hand.R"],["Hand.R","Tip.R"],["LowerArm.R","Tip.R"],
	["Hips","UpperLeg.L"],["Hips","UpperLeg.R"],["UpperLeg.L","UpperLeg.R"],["Spine","UpperLeg.L"],["Spine","UpperLeg.R"],
	["UpperLeg.L","LowerLeg.L"],["LowerLeg.L","Foot.L"],["Foot.L","Toe.L"],["LowerLeg.L","Toe.L"],["UpperLeg.R","LowerLeg.R"],["LowerLeg.R","Foot.R"],["Foot.R","Toe.R"],["LowerLeg.R","Toe.R"]]
## Joint pairs that may not come closer than this, so bodies fall flat instead of folding up.
const APART := [["Neck","Hips",.5],["Chest","LowerLeg.L",.66],["Chest","LowerLeg.R",.66],["UpperLeg.L","Foot.L",.62],["UpperLeg.R","Foot.R",.62],["Chest","Foot.L",.95],["Chest","Foot.R",.95],
	["UpperArm.L","Hand.L",.38],["UpperArm.R","Hand.R",.38],["LowerLeg.L","LowerLeg.R",.2],["Foot.L","Foot.R",.24],["Hand.L","Hips",.24],["Hand.R","Hips",.24],["LowerArm.L","Spine",.26],["LowerArm.R","Spine",.26],["Top","Chest",.42]]
const RADIUS := {"Hips":.13,"Chest":.13,"Spine":.12,"Head":.1,"Top":.08,"Neck":.08}
func die(zone: StringName, dir: Vector3, blast: bool, amount: float) -> void:
	if not posed: _pose(.016)
	var g := global_transform; var v := soldier.velocity * .8
	var fall := (Vector3(dir.x, 0, dir.z).normalized() + Vector3(randf_range(-.8,.8), 0, randf_range(-.8,.8))).normalized() * randf_range(1.5, 2.6)
	for k in p:
		_rag[k] = g * (p[k] as Vector3)
		var kick := dir * (2.0 if not blast else 5.5) + (Vector3.UP * 3.8 if blast else Vector3.ZERO)
		var near := 1.0
		if not blast: near = {&"head": 1.0 if k in ["Head","Top","Neck"] else .15, &"torso": 1.0 if k in ["Chest","Spine","Neck"] else .35}.get(zone, .4)
		# topple: the higher the joint, the harder it is pushed over
		if not blast: kick += fall * clampf((_rag[k].y - g.origin.y) / 1.5, 0.0, 1.1)
		_rag_old[k] = _rag[k] - (v + kick * near * (randf_range(.9, 1.1))) / 60.0
	for l in LINKS: _rag_links.append([l[0], l[1], (_rag[l[0]] as Vector3).distance_to(_rag[l[1]])])
	if Settings.g(&"gore"):
		if blast:
			for z in CUT: if randf() < clampf(amount / 260.0, .08, .55): sever(z, dir)
		elif zone == &"head": if amount >= 100.0 and randf() < (.75 if amount >= 200.0 else .3): sever(&"head", dir)
		elif zone != &"torso" and amount >= 25.0 and randf() < .5: sever(zone, dir)
	if is_instance_valid(_slung): _slung.queue_free(); _slung = null
	Fx.drop_gun(gun, gun.global_transform, soldier.velocity + dir)
	gun = null
	top_level = true; global_transform = Transform3D(Basis.IDENTITY, _rag.Chest); _rag_t = 0.0; _ragdoll(.001)
	Fx.pool_of_blood.call_deferred(self)

func sever(z: StringName, dir: Vector3) -> void:
	var b: String = CUT[z][0]
	if cut.has(b): return
	var chain := [b]; var at: Vector3 = global_transform * (p[b] as Vector3)
	while NEXT.has(b.get_basename() if b.contains(".") else b):
		b = _next(b)
		if BONES.has(b): chain.append(b)
		else: break
	for c in chain: cut[c] = true
	Fx.gib(soldier.side, z, at, dir * 3.0 + Vector3.UP * randf_range(1.5, 3.5) + soldier.velocity)
	Fx.spurt(self, chain[0], 2.6)

func world_joint(b: String) -> Vector3: return _rag[b] if _rag_t >= 0.0 else global_transform * (p[b] as Vector3)

func _ragdoll(dt: float) -> void:
	if _rag_t > 4.5: set_process(false); return
	_rag_t += dt; dt = minf(dt, .033)
	var ds := Ballistics.space() if Engine.get_process_frames() % 2 == 0 or _rag_t < 1.0 else null
	for k in _rag:
		var a: Vector3 = _rag[k]; var vel: Vector3 = (a - _rag_old[k]) * (1.0 - 1.1 * dt); _rag_old[k] = a
		var b: Vector3 = a + vel + Vector3.DOWN * 9.8 * dt * dt
		if ds:
			var r: float = RADIUS.get(k, .05)
			var mv := b - a
			var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP * .25, b + Vector3.DOWN * r, Defs.L_WORLD)
			var h := ds.intersect_ray(q)
			if h: b = h.position + h.normal * r; _rag_old[k] = b - (mv - h.normal * mv.dot(h.normal)) * .45
		_rag[k] = b
	# a body that ends up sitting slumps over sideways
	if _rag_t > .45 and _rag_t < 2.6 and _rag.Neck.y - minf(_rag["Foot.L"].y, _rag["Foot.R"].y) > .34:
		var sd: Vector3 = (_rag["UpperArm.R"] - _rag["UpperArm.L"]).normalized() * _slump; sd.y = 0
		for k in ["Neck","Head","Top","Chest"]: _rag[k] += (sd * 1.5 + Vector3.DOWN) * dt * 1.6
	if _rag_t > .7 and _rag_t < 2.6 and _rag.Hips.y - minf(_rag["Foot.L"].y, _rag["Foot.R"].y) > .26: _rag.Hips += (Vector3(_rag.Hips.x - _rag.Neck.x, 0, _rag.Hips.z - _rag.Neck.z).normalized() * .8 + Vector3.DOWN) * dt * 1.4
	for it in 5:
		for l in _rag_links:
			var a: Vector3 = _rag[l[0]]; var b: Vector3 = _rag[l[1]]; var d := b - a; var n := d.length()
			if n > 1e-4: d *= (n - l[2]) / n * .5; _rag[l[0]] = a + d; _rag[l[1]] = b - d
		for l in APART:
			var a: Vector3 = _rag[l[0]]; var b: Vector3 = _rag[l[1]]; var d := b - a; var n := d.length()
			if n < l[2] and n > 1e-4: d *= (n - l[2]) / n * .5; _rag[l[0]] = a + d; _rag[l[1]] = b - d
	var o: Vector3 = _rag.Chest
	global_position = o
	for k in p: p[k] = _rag[k] - o
	var f: Vector3 = (p["UpperArm.R"] - p["UpperArm.L"]).cross(p.Neck - p.Hips); f = -f.normalized() if f.length() > .001 else Vector3.FORWARD
	_hints.t = f; _hints.h = f
	_apply()

func _make_box_man() -> void:
	skel = Skeleton3D.new(); add_child(skel)
	for b in BONES:
		var i := skel.add_bone(b); var par := ""
		if b != "Hips": par = {"Spine":"Hips","Chest":"Spine","Neck":"Chest","Head":"Neck"}.get(b, "")
		if par == "": 
			var s: String = b.right(2); var n: String = b.get_basename() if b.contains(".") else b
			par = {"UpperArm":"Chest","LowerArm":"UpperArm"+s,"Hand":"LowerArm"+s,"UpperLeg":"Hips","LowerLeg":"UpperLeg"+s,"Foot":"LowerLeg"+s}.get(n, "")
		var gp := Vector3.ZERO
		if par: skel.set_bone_parent(i, skel.find_bone(par)); gp = _jr(par)
		skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, _jr(b) - gp))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in BONES:
		var a := _jr(b); var c := _jr(_next(b)); var w := .16 if b in ["Hips","Spine","Chest"] else (.1 if b == "Head" else .055)
		var bx := BoxMesh.new(); bx.size = Vector3(w * 2, a.distance_to(c) + .02, w * 1.4)
		var arr := bx.get_mesh_arrays(); var x := Transform3D(_basis((c - a).normalized(), _rest_hint(b)), (a + c) * .5)
		var i := skel.find_bone(b)
		for k in arr[Mesh.ARRAY_INDEX]:
			st.set_bones(PackedInt32Array([i,0,0,0])); st.set_weights(PackedFloat32Array([1,0,0,0])); st.set_normal(x.basis * arr[Mesh.ARRAY_NORMAL][k]); st.add_vertex(x * arr[Mesh.ARRAY_VERTEX][k])
	mesh = MeshInstance3D.new(); mesh.mesh = st.commit(); var m := StandardMaterial3D.new(); m.albedo_color = Color(.33,.34,.2) if soldier.side == 0 else Color(.35,.4,.42); mesh.mesh.surface_set_material(0, m)
	skel.add_child(mesh); mesh.skeleton = NodePath(".."); mesh.skin = skel.create_skin_from_rest_transforms()
