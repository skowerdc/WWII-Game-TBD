class_name Soldier
extends CharacterBody3D
## One infantryman. Controllers (player or brain) only write `cmd`; everything else happens here.
class Cmd:
	var move := Vector3.ZERO      ## world direction, length 0..1
	var sprint := false
	var crouch := false
	var ads := false
	var fire := false
	var jump := false
	var reload := false
	var skill1 := false
	var skill2 := false
	var slot := -1                ## 0 main weapon, 1 pistol, -1 no change
	var aim := Vector3.ZERO       ## world point to aim at

const HEIGHT := 1.8
const ACCEL := 30.0
const DECEL := 36.0
const AIR_ACCEL := 6.0
const GRAVITY := 15.0

var side := 0
var role: StringName = &"rifleman"
var hp := Defs.MAX_HP
var max_hp := Defs.MAX_HP
var alive := true
var is_player := false
var spotted := false              ## the player's side can see this soldier (always true for own men)
var lane := 1
var order := {"kind": &"auto", "pos": Vector3.ZERO, "target": null}
var weapon: StringName
var wpn: Dictionary
var guns: Array = []              ## [{id, ammo, reserve}] main weapon and pistol
var slot := 0
var switch_left := 0.0            ## time until the new weapon is up
var ammo: int:
	get: return guns[slot].ammo
	set(n): guns[slot].ammo = n
var reserve: int:
	get: return guns[slot].reserve
	set(n): guns[slot].reserve = n
var crouched := false
var crouch_amount := 0.0
var ads_amount := 0.0
var aim_point := Vector3.ZERO
var suppression := 0.0            ## 0..1
var cmd := Cmd.new()
var bloom := 0.0                  ## degrees added by sustained fire
var reload_left := 0.0
var reload_total := 1.0
var fire_wait := 0.0
var cooldown := [0.0, 0.0]
var active_left := 0.0            ## time left on the key 4 power
var deployed := false             ## bipod down
var since_hit := 99.0
var since_shot := 99.0
var sprinting := false
var vault_left := 0.0
var vault_time := 1.0
var vault_top := 0.0              ## height of the wall's edge in the world
var land_speed := 0.0             ## how hard the last landing was, m/s
var _air := 0.0                   ## time off the ground
var _wants_jump := 0.0
var _settle := 0.0                ## heavy legs after a landing
var _vault_h := 0.0
var _vault_dir := Vector3.ZERO
var body_yaw := 0.0
var last_attacker = null
var bleeding := 0.0
var spawn_time := 0.0
var rig: SoldierRig = null
var brain: Node = null
var _fire_was := false
var _s1_was := false
var _s2_was := false
var _jump_was := false
var _barrage := 0
var _barrage_wait := 0.0
var _was_on_floor := true
var _still := 0
var _shape: CollisionShape3D
var _rng := RandomNumberGenerator.new()

signal fired
signal reloaded
signal landed
signal switched

static func create(p_side: int, p_role: StringName) -> Soldier:
	var s := Soldier.new()
	s.side = p_side; s.role = p_role
	for id: StringName in [Defs.LOADOUT[p_side][p_role], Defs.SIDEARM[p_side]]:
		s.guns.append({"id": id, "ammo": int(Defs.WEAPONS[id].mag), "reserve": int(Defs.WEAPONS[id].reserve)})
	s.weapon = s.guns[0].id; s.wpn = Defs.WEAPONS[s.weapon]
	return s

func _ready() -> void:
	add_to_group(&"soldiers")
	name = "%s_%s_%d" % ["US" if side == 0 else "DE", role, get_index()]
	collision_layer = Defs.L_SOLDIER
	collision_mask = Defs.L_WORLD
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(50)
	safe_margin = 0.02
	_shape = CollisionShape3D.new()
	var c := CapsuleShape3D.new(); c.radius = 0.3; c.height = HEIGHT
	_shape.shape = c; _shape.position.y = HEIGHT * 0.5
	add_child(_shape)
	if not Match.sides.is_empty() and Match.has_upgrade(side, &"vests"): max_hp = Defs.MAX_HP * 1.2; hp = max_hp
	body_yaw = rotation.y; rotation = Vector3.ZERO
	aim_point = global_position + Vector3(-sin(body_yaw), 0.0, -cos(body_yaw)) * 20.0 + Vector3.UP * 1.5
	cmd.aim = aim_point
	if DisplayServer.get_name() != "headless":
		rig = SoldierRig.new(); rig.soldier = self; add_child(rig)
	if ResourceLoader.exists("res://ai/soldier_brain.gd"):
		brain = load("res://ai/soldier_brain.gd").new()
		brain.name = "Brain"; brain.soldier = self; add_child(brain)
	Match.soldiers.append(self)
	Events.soldier_spawned.emit(self)
	reset_physics_interpolation.call_deferred()

func _exit_tree() -> void: Match.soldiers.erase(self)

const STAY := 160.0      ## seconds a man keeps the place you left him in
func set_player(on: bool) -> void:
	is_player = on
	cmd = Cmd.new(); cmd.aim = aim_point
	if not on: order = {"kind": &"hold", "pos": global_position, "target": null, "exact": true, "until": Ballistics.now() + STAY}

func eye_height() -> float: return lerpf(1.62, 1.08, crouch_amount)
func eye_pos() -> Vector3: return global_position + Vector3.UP * eye_height()
func chest_pos() -> Vector3: return global_position + Vector3.UP * (eye_height() - 0.36)
func aim_dir() -> Vector3:
	var d := aim_point - eye_pos()
	return d.normalized() if d.length_squared() > 0.04 else Vector3(-sin(body_yaw), 0, -cos(body_yaw))
func facing() -> Vector3: return Vector3(-sin(body_yaw), 0, -cos(body_yaw))
func is_reloading() -> bool: return reload_left > 0.0
func power_on(id: StringName) -> bool: return active_left > 0.0 and Defs.SKILLS[role][1].id == id
func skill_ready(slot: int) -> bool: return cooldown[slot] <= 0.0
func can_see(point: Vector3) -> bool: return Ballistics.clear_line(eye_pos(), point)

## Cone half-angle in degrees for the next shot.
func current_spread() -> float:
	var s := lerpf(wpn.hip, wpn.ads, smoothstep(0.55, 1.0, ads_amount))
	var sp := Vector2(velocity.x, velocity.z).length()
	s += lerpf(1.0, 0.35, ads_amount) * sp / Defs.RUN * (1.6 if wpn.model == "sniper" else 0.8)
	s += bloom
	if not is_on_floor(): s += 3.0
	if crouched: s *= 0.75
	if deployed: s *= 0.3
	if power_on(&"adrenaline"): s *= 0.6
	s += suppression * lerpf(1.2, 0.5, ads_amount)
	return s

func _physics_process(dt: float) -> void:
	if not alive: return
	_timers(dt)
	_move(dt)
	_aim(dt)
	_weapon(dt)
	_skills(dt)

func _timers(dt: float) -> void:
	since_hit += dt; since_shot += dt; spawn_time += dt
	fire_wait -= dt
	for i in 2: cooldown[i] = maxf(0.0, cooldown[i] - dt)
	active_left = maxf(0.0, active_left - dt)
	suppression = maxf(0.0, suppression - dt * 0.38)
	bloom = maxf(0.0, bloom - dt * lerpf(3.5, 9.0, clampf(since_shot * 4.0, 0, 1)))
	if since_hit > Defs.REGEN_DELAY and hp < max_hp * Defs.REGEN_CAP: hp = minf(max_hp * Defs.REGEN_CAP, hp + Defs.REGEN_RATE * dt)

func _move(dt: float) -> void:
	var wish := Vector3(cmd.move.x, 0, cmd.move.z)
	if wish.length() > 1.0: wish = wish.normalized()
	var flat := Vector3(velocity.x, 0, velocity.z)
	var moving := wish.length() > 0.05
	var fwd := Vector3(aim_dir().x, 0, aim_dir().z).normalized()
	sprinting = cmd.sprint and moving and not cmd.ads and not is_reloading() and (not is_player or wish.normalized().dot(fwd) > 0.35) and since_shot > 0.18
	var want_crouch := cmd.crouch and not sprinting
	if crouched and not want_crouch and _blocked_above(): want_crouch = true
	crouched = want_crouch
	crouch_amount = move_toward(crouch_amount, 1.0 if crouched else 0.0, dt * 5.5)
	var cap := _shape.shape as CapsuleShape3D
	var h := lerpf(HEIGHT, 1.25, crouch_amount)
	if absf(cap.height - h) > 0.01: cap.height = h; _shape.position.y = h * 0.5
	if deployed and moving: deployed = false
	var top := Defs.RUN
	if sprinting: top = Defs.SPRINT
	elif crouched: top = Defs.CROUCH
	elif cmd.ads: top = Defs.ADS_WALK
	if is_reloading() and not crouched: top = minf(top, 3.4)
	if not sprinting and moving and is_player: top *= lerpf(0.82, 1.0, clampf(wish.normalized().dot(fwd) + 0.6, 0, 1))
	if wpn.model == "lmg": top *= 0.9
	if power_on(&"adrenaline"): top *= 1.15
	if hp < max_hp * 0.25: top *= 0.9
	_settle = maxf(0.0, _settle - dt); if _settle > 0.0: top *= .55
	var on := is_on_floor()
	var goal := wish * top
	flat = flat.move_toward(goal, (ACCEL if moving else DECEL) * dt if on else (AIR_ACCEL * dt if moving else dt * 1.5))
	velocity.x = flat.x; velocity.z = flat.z
	if not is_player:   # step aside for the player instead of walking through him
		var ps = Match.player_soldier
		if is_instance_valid(ps) and ps != self:
			var gap: Vector3 = global_position - ps.global_position; gap.y = 0
			if gap.length_squared() < .8: moving = true; var push := (gap.normalized() if gap.length() > .01 else Vector3.RIGHT) * 2.6; velocity.x += push.x; velocity.z += push.z
	if vault_left > 0.0:
		vault_left = maxf(0.0, vault_left - dt); var q := 1.0 - vault_left / vault_time      # up on the hands first, then the legs swing over
		velocity.y = _vault_h * (6.0 * minf(q / .62, 1.0) * (1.0 - minf(q / .62, 1.0))) / (.62 * vault_time) if q < .62 else -.4
		var over := lerpf(.5, 3.4, smoothstep(.3, .75, q)); velocity.x = _vault_dir.x * over; velocity.z = _vault_dir.z * over
	elif on: velocity.y = -0.5
	else: velocity.y -= (12.5 if velocity.y > 0.0 and cmd.jump else (16.5 if velocity.y > 0.0 else 21.0)) * dt
	_air = 0.0 if on or vault_left > 0.0 else _air + dt
	var jump_edge := cmd.jump and not _jump_was; _jump_was = cmd.jump
	_wants_jump = .13 if jump_edge else maxf(0.0, _wants_jump - dt)      # a press just before landing or just after the edge still counts
	if _wants_jump > 0.0 and (on or (_air < .09 and velocity.y <= 0.0)) and vault_left <= 0.0 and _settle <= 0.0:
		var way := wish.normalized() if moving else fwd; var wall := _vault_height(way); _wants_jump = 0.0
		if wall > 0.0:
			vault_time = .34 + wall * .30; vault_left = vault_time; _vault_h = wall + .06; _vault_dir = way; vault_top = global_position.y + wall; body_yaw = atan2(-way.x, -way.z)
		else: velocity.y = Defs.JUMP; _air = 1.0
	# men standing still on firm ground skip the costly collision step
	if not is_player and on and not moving and flat.length_squared() < .0025 and vault_left <= 0.0 and velocity.y <= 0.0 and _still < 20: _still += 1; velocity = Vector3.ZERO; return
	_still = 0
	var fall := -velocity.y
	move_and_slide()
	if is_on_floor() and not _was_on_floor:
		land_speed = maxf(fall, 1.0); if land_speed > 2.2: _settle = clampf((land_speed - 2.0) * .045, .05, .3)
		landed.emit()
	_was_on_floor = is_on_floor()
	if global_position.y < -60.0: take_damage(999, &"torso", global_position, null)

func _blocked_above() -> bool:
	return not Ballistics.ray(global_position + Vector3.UP * 0.9, global_position + Vector3.UP * 1.85, Defs.L_WORLD).is_empty()

## Height of a waist-high obstacle right ahead, else 0.
func _vault_height(dir: Vector3) -> float:
	var p := global_position
	if Ballistics.ray(p + Vector3.UP * 0.5, p + Vector3.UP * 0.5 + dir * 1.0, Defs.L_WORLD).is_empty(): return 0.0
	for h in [0.7, 0.9, 1.1, 1.3]:
		var a: Vector3 = p + Vector3.UP * (h + 0.1)
		if Ballistics.ray(a, a + dir * 1.3, Defs.L_WORLD).is_empty(): return h + .05
	return 0.0

func _aim(dt: float) -> void:
	aim_point = cmd.aim
	var d := aim_dir()
	var yaw := atan2(-d.x, -d.z)
	var rate := 14.0
	if vault_left > 0.0: yaw = body_yaw
	elif sprinting and cmd.move.length() > 0.1: yaw = atan2(-cmd.move.x, -cmd.move.z); rate = 11.0
	body_yaw = lerp_angle(body_yaw, yaw, 1.0 - exp(-rate * dt))
	var can_ads := cmd.ads and switch_left <= 0.0 and not sprinting and vault_left <= 0.0 and not (is_reloading() and wpn.has("scope"))
	ads_amount = move_toward(ads_amount, 1.0 if can_ads else 0.0, dt / float(wpn.ads_time))

func last_seen_enemy_close() -> bool:
	for e in Match.soldiers:
		if e.side != side and e.alive and e.global_position.distance_squared_to(global_position) < 260.0 and can_see(e.chest_pos()): return true
	return false

func reload_speed() -> float: return 1.6 if power_on(&"adrenaline") else 1.0

## Draw the main weapon (0) or the pistol (1).
func switch_to(n: int) -> void:
	if n == slot or n < 0 or n >= guns.size() or vault_left > 0.0: return
	slot = n; weapon = guns[n].id; wpn = Defs.WEAPONS[weapon]
	reload_left = 0.0; ads_amount = 0.0; deployed = false; bloom = 0.0; _queue = 0.0
	switch_left = 0.32 if n == 1 else 0.5
	fire_wait = maxf(fire_wait, switch_left)
	Sfx.play(&"draw", eye_pos()); switched.emit()

func _weapon(dt: float) -> void:
	switch_left = maxf(0.0, switch_left - dt)
	if cmd.slot >= 0: switch_to(cmd.slot)
	if not is_player:   # an empty rifle at close range means pistol, and back again when it is quiet
		if slot == 0 and ammo <= 0 and is_reloading() and reload_left > 0.9 and cmd.aim.distance_squared_to(global_position) < 300.0 and last_seen_enemy_close(): switch_to(1)
		elif slot == 1 and (since_shot > 3.0 and spawn_time > 3.0 and switch_left <= 0.0 or ammo <= 0): switch_to(0); start_reload()
	if reload_left > 0.0:
		reload_left -= dt * reload_speed()
		if reload_left <= 0.0:
			reload_left = 0.0
			var n := mini(int(wpn.mag) - ammo, reserve); ammo += n; reserve -= n; reloaded.emit()
	var edge := cmd.fire and not _fire_was
	_fire_was = cmd.fire
	if cmd.reload: start_reload()
	if ammo <= 0 and cmd.fire and edge and not is_reloading():
		if reserve <= 0: Sfx.play(&"dry", eye_pos())
		start_reload()
	if not cmd.fire or (not wpn.auto and not edge): 
		if not (cmd.fire and not wpn.auto and _queued(dt)): return
	if fire_wait > 0.0:
		_queue = 0.12 if edge else _queue
		return
	if is_reloading() or ammo <= 0 or vault_left > 0.0: return
	if sprinting: return
	_shoot()

var _queue := 0.0
## A click slightly before the weapon is ready still fires. Feels far more responsive.
func _queued(dt: float) -> bool:
	if _queue <= 0.0: return false
	_queue -= dt
	return fire_wait <= 0.0

func start_reload() -> void:
	if is_reloading() or ammo >= int(wpn.mag): return
	if reserve <= 0: reserve = int(wpn.mag) * 2 if not is_player else 0
	if reserve <= 0: return
	reload_total = wpn.reload; reload_left = reload_total
	Sfx.reload(weapon, eye_pos(), reload_total, is_player)

func _shoot() -> void:
	_queue = 0.0
	fire_wait = 60.0 / (float(wpn.rpm) * (1.12 if power_on(&"adrenaline") else 1.0))
	since_shot = 0.0
	if not power_on(&"suppress"): ammo -= 1
	var from := eye_pos()
	var muzzle := rig.muzzle_pos() if rig and rig.posed else from + aim_dir() * 0.7 + Vector3.DOWN * 0.08
	var spread := deg_to_rad(current_spread())
	var dir := aim_dir()
	var a := _rng.randf() * TAU; var r := sqrt(_rng.randf()) * spread
	var b := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	dir = (dir + b.x * cos(a) * tan(r) + b.y * sin(a) * tan(r)).normalized()
	Ballistics.fire(self, from, muzzle, dir)
	var kick: float = wpn.kick * (0.35 if deployed else 1.0)
	bloom = minf(bloom + kick * 0.34, 3.2 if wpn.auto else 1.8)
	fired.emit()
	if ammo == 0 and wpn.has("ping"): Sfx.play(&"ping", eye_pos())
	if rig: rig.on_fire()

func _skills(dt: float) -> void:
	if cmd.skill1 and not _s1_was: use_skill(0)
	if cmd.skill2 and not _s2_was: use_skill(1)
	_s1_was = cmd.skill1; _s2_was = cmd.skill2
	if _barrage > 0:
		_barrage_wait -= dt
		if _barrage_wait <= 0.0:
			_barrage -= 1; _barrage_wait = 0.55
			Grenade.launch_rifle(self, 3.5)
	if power_on(&"rally"):
		for s in Match.soldiers:
			if s.alive and s.side == side and s.global_position.distance_to(global_position) < 10.0: s.heal(12.0 * dt); s.suppression = maxf(0.0, s.suppression - dt * 2.0)

func use_skill(slot: int) -> void:
	if not alive or cooldown[slot] > 0.0 or vault_left > 0.0: return
	var k: Dictionary = Defs.SKILLS[role][slot]
	match k.id:
		&"frag", &"smoke": Grenade.throw_hand(self, k.id)
		&"rifle_grenade": Grenade.launch_rifle(self, 0.6)
		&"barrage": _barrage = 3; _barrage_wait = 0.0
		&"bipod": deployed = not deployed and velocity.length() < 0.6 and _bipod_ok()
		&"bandage":
			var who := _heal_target()
			if who == null: return
			who.heal(60.0); Sfx.play(&"bandage", who.chest_pos())
		_: Sfx.play(&"power", eye_pos())
	cooldown[slot] = k.cd
	if k.has("time"): active_left = k.time

func _bipod_ok() -> bool: return crouched or not Ballistics.ray(global_position + Vector3.UP * 0.9, global_position + Vector3.UP * 0.9 + facing() * 0.9, Defs.L_WORLD).is_empty()

func _heal_target() -> Soldier:
	var best: Soldier = self if hp < max_hp - 1.0 else null
	var score := 0.35 if best else 0.0
	for s in Match.soldiers:
		if s == self or not s.alive or s.side != side or s.hp >= s.max_hp - 1.0: continue
		var to: Vector3 = s.chest_pos() - eye_pos()
		if to.length() < 4.5 and to.normalized().dot(aim_dir()) > score: best = s; score = to.normalized().dot(aim_dir())
	return best

func heal(n: float) -> void:
	if alive: hp = minf(max_hp, hp + n)

func take_damage(amount: float, zone: StringName, from_pos: Vector3, attacker, blast := false) -> void:
	if not alive: return
	if is_instance_valid(attacker) and attacker is Soldier:
		last_attacker = attacker
		if zone != &"head" and not blast and Match.has_upgrade(attacker.side, &"rifles"): amount *= 1.15
	hp -= amount; since_hit = 0.0
	suppression = minf(1.0, suppression + 0.35)
	Events.soldier_hit.emit(self, attacker, zone, amount)
	if rig: rig.on_hit(zone, (chest_pos() - from_pos).normalized(), amount)
	if hp <= 0.0: _die(zone, from_pos, attacker, blast, amount)
	elif randf() < 0.4: Sfx.play(&"pain", eye_pos())

func _die(zone: StringName, from_pos: Vector3, attacker, blast: bool, amount: float) -> void:
	alive = false
	_shape.set_deferred(&"disabled", true); collision_layer = 0
	Match.soldiers.erase(self)
	if not Match.sides.is_empty():
		Match.sides[side].losses += 1
		if is_instance_valid(attacker) and attacker is Soldier and attacker.side != side: Match.sides[attacker.side].kills += 1
	if brain: brain.queue_free(); brain = null
	Events.soldier_died.emit(self, attacker if is_instance_valid(attacker) else null, zone)
	if is_player: Match.issue(side, &"release")
	is_player = false
	if randf() < 0.6 and zone != &"head": Sfx.play(&"death", eye_pos())
	if rig: rig.die(zone, (chest_pos() - from_pos).normalized(), blast, amount)
	get_tree().create_timer(45.0 if rig else 0.5).timeout.connect(queue_free)
