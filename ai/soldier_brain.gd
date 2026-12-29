class_name SoldierBrain extends Node
## One infantryman. Thinks at 5 Hz, acts each physics tick. Writes only soldier.cmd. The Squad says what the group is doing, this decides how one man does it.
## Basic training: get out of the open, get behind something, shoot, move in short rushes while others shoot, keep apart, reload in cover.
const THINK := 0.2
const STAND_EYE := 1.62
const CROUCH_EYE := 1.08
const REACT := [0.95, 0.55, 0.32, 0.21]          ## seconds, by difficulty
const AIM := [1.55, 1.0, 0.70, 0.52]             ## error multiplier, by difficulty
const SIGHT := {&"rifleman": 85.0, &"lmg": 85.0, &"grenadier": 80.0, &"medic": 60.0, &"sniper": 150.0}
const REACH := {&"rifle": 110.0, &"lmg": 100.0, &"smg": 42.0, &"sniper": 170.0}
var soldier
# orders from the director
var goal := Vector3.INF
var goal_lane := -1
var goal_radius := 8.0
var pushing := false                             ## part of an attacking wave
var hurry := false
# what the squad wants
var squad: Squad = null
var task: StringName = &""                       ## base, flank, assault, withdraw or nothing
var task_pos := Vector3.INF
var half := 0
var rush := Vector3.INF                          ## end of the present rush
var rush_t := -99.0
var rest_t := -99.0
var guard_range := 0.0                           ## defenders hold their fire until the enemy is this close
var nerve := 0.5                                 ## 0 careful, 1 reckless. Differs from man to man
var murk := 0.0                                  ## 0 clear view of the target, 1 barely a shape
var gun_t := 0.0                                 ## how long a machine gun has fired from one spot
var slow := false                                ## ahead of the wave: walk
var face_dir := Vector3.FORWARD                  ## where the enemy is expected
var enemy_goal = null                            ## commander or nest to shoot at when in sight
# what we see
var target = null
var target_seen := false
var needs_stand := false
var crouch_ok := false
var head_only := false
var last_seen_pos := Vector3.INF
var last_seen_t := -99.0
var contact_t := -99.0                           ## last time in any fight
var hit_t := -99.0
var react_left := 0.0
# moving
var dest := Vector3.INF
var path := PackedVector3Array()
var path_i := 0
var path_dest := Vector3.INF
var path_t := -99.0
var sep := Vector3.ZERO
var pace := 1.0
var sprint := false
var crouch := false
var cover := Vector3.INF
var cover_t := -99.0
var cover_from := Vector3.INF
var arrived_cover := false
var retreat_until := -1.0
var retreat_cd := -99.0
var lateral := 0.0
var slot := Vector2.ZERO
# shooting
var err := 0.06
var err_off := Vector2.ZERO
var err_goal := Vector2.ZERO
var err_next := 0.0
var look := Vector3.FORWARD
var burst := 0.0
var fire_wait := 0.0
var may_fire := false
var on_target := 0.0
var peek_up := true
var peek_t := 0.0
var skill_wait := 3.0
var skill1 := false
var skill2 := false
var skill_aim := Vector3.INF
var skill_hold := 0.0
var _think := 0.0
var _hp := 100.0
var _eye := Vector3.ZERO
var _p := Vector3.ZERO
var _t := 0.0
var _model := &"rifle"
var _wpn := {}
var _stuck_p := Vector3.ZERO
var _stuck_t := 0.0
var _stuck_n := 0
var _dodge := Vector3.ZERO
var _dodge_t := 0.0
var _friend_wait := 0.0
var _seed := 0.0
var _q := PhysicsRayQueryParameters3D.new()
var _space: PhysicsDirectSpaceState3D
var _jump := false

func _ready() -> void:
	if soldier == null: soldier = get_parent()
	_think = randf() * THINK; _seed = randf() * 100.0; lateral = randf_range(-5.0, 5.0)
	var a := randf() * TAU; var r := sqrt(randf_range(0.08, 1.0)); slot = Vector2(cos(a), sin(a)) * r
	_q.collision_mask = Defs.L_WORLD
	_hp = soldier.hp; look = -soldier.global_basis.z
	nerve = clampf(randfn({&"rifleman": .54, &"lmg": .46, &"grenadier": .52, &"medic": .30, &"sniper": .26}[soldier.role], .21), .04, .98)

func _physics_process(dt: float) -> void:
	if soldier == null or not soldier.alive or soldier.is_player or not soldier.is_inside_tree(): return
	if not Match.running: _idle(); return
	var t0 := Time.get_ticks_usec() if AiField.profile else 0
	AiField.refresh()
	_t = AiField.now(); _p = soldier.global_position
	_think -= dt
	if _think <= 0.0:
		_think = THINK if _t - contact_t < 8.0 or _enemy_close() else THINK * 1.6
		_do_think()
	_act(dt)
	if AiField.profile: AiField.usec += Time.get_ticks_usec() - t0

func _idle() -> void:
	var c = soldier.cmd
	c.move = Vector3.ZERO; c.fire = false; c.sprint = false; c.skill1 = false; c.skill2 = false; c.reload = false; c.jump = false

func _enemy_close() -> bool: return AiField.count_near(1 - soldier.side, _p, 100.0) > 0

## The director tells us when we are hit, so nobody else has to listen.
func on_hit(attacker) -> void:
	hit_t = _t; contact_t = _t; err = minf(err + 0.02, 0.08); peek_t = 0.0
	if is_instance_valid(attacker) and attacker is Node3D and attacker.get("side") == 1 - soldier.side:
		if not is_instance_valid(target) or not target_seen:
			last_seen_pos = attacker.global_position + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)); last_seen_t = _t
			AiField.spotted[attacker.get_instance_id()] = _t
			look = look.slerp(_flat(attacker.global_position - _p), 0.5).normalized() if look.dot(_flat(attacker.global_position - _p)) > -0.95 else _flat(attacker.global_position - _p)

# ---------------------------------------------------------------- the squad's side
func give(what: StringName, where: Vector3, h: int) -> void:
	if what != task: rush = Vector3.INF; rush_t = -99.0
	task = what; task_pos = where; half = h
func new_task() -> void: rush = Vector3.INF; cover = Vector3.INF; cover_t = -99.0
func leave_squad() -> void: squad = null; task = &""; rush = Vector3.INF
func rushing() -> bool: return rush != Vector3.INF
## Difficulty is about the enemy: the player's own men always shoot like trained soldiers.
func _skill() -> int: return clampi(Match.difficulty, 0, 3) if soldier.side != Match.player_side or Match.sides[soldier.side].is_ai else 1
func temper() -> String: return "Careful" if nerve < .36 else ("Bold" if nerve > .68 else "Steady")
## How shaken he is. Bold men shrug off more.
func _shaken() -> float: return soldier.suppression * lerpf(1.3, .68, nerve)

# ---------------------------------------------------------------- thinking
func _do_think() -> void:
	_space = soldier.get_world_3d().direct_space_state
	_eye = soldier.eye_pos()
	_wpn = Defs.WEAPONS[soldier.weapon]; _model = StringName(_wpn.model)
	if soldier.hp < _hp - 0.5: hit_t = _t; contact_t = _t
	_hp = soldier.hp
	_separate(); _perceive(); _decide(); _skills(); _check_stuck()

func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length_squared() > 0.0001 else Vector3.FORWARD

func _blocked(a: Vector3, b: Vector3) -> bool:
	_q.from = a; _q.to = b
	return not _space.intersect_ray(_q).is_empty()

## Like _blocked, but hitting the thing we look at (truck, nest, commander) counts as seeing it.
func _hidden(a: Vector3, b: Vector3, thing) -> bool:
	_q.from = a; _q.to = b
	var h := _space.intersect_ray(_q)
	if h.is_empty(): return false
	return thing is Soldier or not (h.collider == thing or thing.is_ancestor_of(h.collider))

func _separate() -> void:
	sep = Vector3.ZERO
	var mine: PackedVector3Array = AiField.pos[soldier.side]
	for q in mine:
		var d := _p - q; d.y = 0.0
		var l := d.length_squared()
		if l > 0.0004 and l < 16.0: l = sqrt(l); sep += d / l * (1.0 - l / 4.0) * (1.0 if l < 2.5 else .45)
	var foes: PackedVector3Array = AiField.pos[1 - soldier.side]
	for q in foes:
		var d := _p - q; d.y = 0.0
		var l := d.length_squared()
		if l > 0.0004 and l < 2.0: sep += d.normalized() * 0.5
	sep = sep.limit_length(1.0)

func _aim_height(t) -> float:
	if t is Soldier: return t.eye_height() - 0.36
	return t.get_meta(&"aim_y", 1.2)

func _perceive() -> void:
	var foe: int = 1 - soldier.side
	var range_ := float(SIGHT[soldier.role]) * (1.3 if Match.has_upgrade(soldier.side, &"optics") else 1.0)
	var suppressed: float = soldier.suppression
	var cands := []
	var arr: Array = AiField.men[foe]; var ps: PackedVector3Array = AiField.pos[foe]
	for i in arr.size():
		var d := _p.distance_to(ps[i])
		if d > range_ * 1.5: continue
		var e = arr[i]
		if not is_instance_valid(e) or not e.alive: continue
		var loud: bool = e.cmd.fire
		var known: bool = e == target or (_t - float(AiField.spotted.get(e.get_instance_id(), -99.0)) < 4.0 and ps[i].distance_to(_p) < 70.0)
		var r := range_ * (1.4 if loud else 1.0) * (0.6 if e.crouched and not loud else 1.0) * (1.15 if known else 1.0)
		if not loud: r *= Weather.night_reach(ps[i])
		if not known and not loud and look.dot(_flat(ps[i] - _p)) < 0.35: r = 13.0
		if d > r: continue
		cands.append([d - (14.0 if e == target else 0.0) - (8.0 if e.is_player and loud else 0.0), e, d])
	var extra := []
	var es = Match.sides[foe]
	if es.commander: extra.append([es.commander, 4.0])
	if es.base and is_instance_valid(es.base) and "nests" in es.base: for n in es.base.nests: extra.append([n, -6.0])
	for tr in Match.trucks: if is_instance_valid(tr) and tr.side == foe: extra.append([tr, 22.0])
	for x in extra:
		if not is_instance_valid(x[0]) or not x[0].alive: continue
		var d: float = _p.distance_to(x[0].global_position)
		if d < range_: cands.append([d + x[1] - (14.0 if x[0] == target else 0.0), x[0], d])
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var old = target if is_instance_valid(target) else null
	target_seen = false
	var tries := 0
	for c in cands:
		tries += 1
		if tries > 3: break
		if _look_at_enemy(c[1]) and (c[1] == old or c[2] < 12.0 or randf() > murk * .8):      # in fog and dark a shape is easily overlooked
			target_seen = true
			if c[1] != old:
				var front := look.dot(_flat(c[1].global_position - _p))
				react_left = REACT[_skill()] * randf_range(0.7, 1.3) * (1.0 + c[2] / 90.0) * (1.0 if front > 0.3 else 1.6) * (1.0 + murk * 1.7)
				err = clampf(0.035 + 0.0002 * c[2], 0.03, 0.07) * AIM[_skill()] * (1.0 + murk * 1.5)
				on_target = 0.0; err_next = 0.0
			target = c[1]; last_seen_pos = target.global_position; last_seen_t = _t; contact_t = _t
			AiField.spotted[target.get_instance_id()] = _t; AiField.seen_at[target.get_instance_id()] = last_seen_pos
			break
	if not target_seen and (old == null or not old.alive or _t - last_seen_t > 5.0): target = null
	if suppressed > 0.5: contact_t = _t

## Line of sight from where we are now, or from standing height if we are crouched.
func _look_at_enemy(e) -> bool:
	var ep: Vector3 = e.global_position; var chest := ep + Vector3.UP * _aim_height(e)
	var head := chest + Vector3.UP * 0.4
	if _p.distance_to(ep) > 6.0 and (Ballistics.in_smoke(_eye, chest) or Weather.hides(_eye, chest, e is Soldier and e.cmd.fire)): return false
	murk = Weather.blur(_eye, chest)
	var hi := _p + Vector3.UP * STAND_EYE; var lo := _p + Vector3.UP * CROUCH_EYE
	head_only = false
	var see := not _hidden(hi, chest, e)
	if not see: see = e is Soldier and not _blocked(hi, head); head_only = see
	if not see: return false
	crouch_ok = not _hidden(lo, head if head_only else chest, e)
	needs_stand = not crouch_ok
	return true

func _decide() -> void:
	crouch = false; sprint = false; may_fire = false; pace = 1.0; dest = Vector3.INF
	var order: Dictionary = soldier.order if soldier.order is Dictionary else {}
	if order.has("until") and Ballistics.now() > float(order.until): soldier.order = {"kind": &"auto", "pos": Vector3.ZERO, "target": null}; order = soldier.order
	var kind: StringName = order.get("kind", &"auto")
	var fight := target_seen
	if _grenade_near() or _retreat(): return
	if kind == &"move":
		var o := _goal_pos(kind, order)
		if _far(o, 2.5):
			dest = o; sprint = _p.distance_to(o) > 12.0 and not fight; may_fire = fight; return
	if soldier.role == &"medic" and kind != &"hold" and _tend(): return
	if task != &"" and kind == &"auto" and squad: _tactics(kind, order, fight and react_left <= THINK); return
	if fight and react_left <= THINK: _combat(kind, order); return
	if _t - last_seen_t < 5.0 or soldier.suppression > 0.45: _wary(kind); return
	_advance(kind, order)

func _grenade_near() -> bool:
	for g in get_tree().get_nodes_in_group(&"grenades"):
		if g.contact or g.kind == &"smoke" or g.global_position.distance_squared_to(_p) > 49.0 or g.fuse > 2.8 - _seed * 0.008: continue
		dest = _p + _flat(_p - g.global_position) * 7.0; sprint = true; return true
	return false

func _far(o: Vector3, r: float) -> bool: return Vector2(o.x - _p.x, o.z - _p.z).length_squared() > r * r

func _reach() -> float: return REACH.get(_model, 90.0)

func _combat(kind: StringName, order: Dictionary) -> void:
	var d := _p.distance_to(target.global_position)
	may_fire = d <= _reach() * 1.25
	var reloading: bool = soldier.ammo <= 0
	# a goal that must be stood on beats everything but a close enemy
	var gp := _goal_pos(kind, order)
	var going := gp != Vector3.INF and _far(gp, goal_radius * 0.8 if kind != &"hold" else 4.0)
	if soldier.role == &"sniper" and d < 32.0 and _t - hit_t > 1.0:
		dest = _p - _flat(target.global_position - _p) * 14.0; return
	if not may_fire:                                 # too far for this gun: close in along the goal, else toward him
		dest = gp if going else (last_seen_pos if pushing or kind == &"attack_move" else Vector3.INF)
		if dest != Vector3.INF: dest = _route(dest); return
	# fire and movement: short rushes toward the goal with a few aimed shots in between
	if going and (pushing or kind == &"attack_move" or hurry) and soldier.role != &"sniper" and not reloading and _bound(gp, d): return
	_fire_position(d, gp if not going else Vector3.INF, reloading)

## Behind something, shooting. In the open: small.
func _fire_position(d: float, near: Vector3, reloading: bool) -> void:
	if _model == &"lmg" and cover != Vector3.INF and gun_t > lerpf(9.0, 20.0, nerve): cover = Vector3.INF; cover_t = -99.0; gun_t = 0.0     # a gun that has been seen changes position
	if cover == Vector3.INF or cover_from.distance_squared_to(target.global_position) > 225.0:
		if _t - cover_t > 3.0 and AiField.cover_left > 0: _find_cover(target.global_position, 9.0, near)
	if cover != Vector3.INF:
		if _far(cover, 0.9):
			dest = cover; sprint = d > 14.0 and _far(cover, 4.0); return
		_peek(reloading); return
	# in the open: get low if we can still see him
	if crouch_ok and (d > 14.0 or reloading): crouch = true
	elif reloading or _shaken() > 0.7: crouch = true
	if d < 9.0 and not crouch and not reloading and int(_t * 0.9 + _seed) % 3 == 0:
		var f := _flat(target.global_position - _p)
		dest = _p + Vector3(-f.z, 0, f.x) * (3.0 if int(_seed) % 2 == 0 else -3.0)

# ---------------------------------------------------------------- squad tactics
func _tactics(kind: StringName, order: Dictionary, fight: bool) -> void:
	var from := last_seen_pos if _t - last_seen_t < 6.0 else task_pos; var d := _p.distance_to(from); var reloading: bool = soldier.ammo <= 0
	may_fire = d <= _reach() * 1.25
	match task:
		&"base":                                     # keep their heads down from a place that sees them
			var far := _p.distance_to(task_pos)
			if far > _reach() * .85 and _bound(task_pos, far): return
			if target_seen or _t - last_seen_t < 4.0: _hold_and_fire(d, reloading)
			elif rushing() or _t - rest_t > 3.5: if not _bound(task_pos, far): _hold_and_fire(far, reloading)
			else: _hold_and_fire(far, reloading)
		&"flank":
			if _far(task_pos, 7.0) and not reloading and _bound(task_pos, d): return
			_hold_and_fire(d, reloading)
		&"assault":                                  # grenades went first; now quickly, all together, shooting on the move
			var at := from if fight else task_pos
			if soldier.role in [&"medic", &"sniper"] and d < 30.0: _hold_and_fire(d, reloading); return
			if _far(at, 2.5): dest = at; sprint = d > 17.0 and not (fight and d < 26.0)
			if reloading and d > 9.0 and cover != Vector3.INF: crouch = true; dest = Vector3.INF
		&"withdraw":                                 # half goes, half covers; the gun leaves last
			if (squad.may_rush(self) and (soldier.role != &"lmg" or squad.men.size() < 3)) or _t - squad.since > 7.0 or rushing():
				if not _far(task_pos, 6.0): _wary(kind); return
				dest = _route(task_pos); sprint = true; may_fire = false; rush = dest
				if _t - rush_t > 5.0: rush_t = _t
				elif _t - rush_t > 4.4: rush = Vector3.INF
			else: _hold_and_fire(d, reloading)

func _hold_and_fire(d: float, reloading: bool) -> void:
	if is_instance_valid(target): _fire_position(d, Vector3.INF, reloading); return
	if cover == Vector3.INF and _t - cover_t > 3.0 and AiField.cover_left > 0: _find_cover(task_pos if task_pos != Vector3.INF else last_seen_pos, 9.0, Vector3.INF)
	if cover != Vector3.INF and _far(cover, .9): dest = cover; sprint = _far(cover, 4.0); return
	_peek(reloading) if cover != Vector3.INF else _low()
func _low() -> void: crouch = true

## One rush: up, three to five seconds at a sprint to the next cover on the way, down again. False when it is not his turn.
func _bound(to: Vector3, d: float) -> bool:
	if rush != Vector3.INF:
		if not _far(rush, 1.3) or _t - rush_t > 5.5:
			rush = Vector3.INF; rest_t = _t; peek_up = true; peek_t = _t + randf_range(1.6, 3.0); return false
		dest = rush; sprint = d > 12.0; may_fire = false; return true
	if squad and task != &"":
		if not squad.may_rush(self): return false
		if _t - rest_t < 1.2: return false
	elif _t - rest_t < lerpf(5.0, 2.0, nerve): return false
	if _shaken() > .5 or _t - hit_t < lerpf(3.0, .8, nerve) or AiField.cover_left <= 0 or AiField.nav_left <= 0: return false
	AiField.nav_left -= 1
	var way := AiField.nav_path(soldier.get_world_3d(), _p, to); var left := lerpf(13.0, 21.0, nerve); var c := to
	for i in range(1, way.size()):
		var l := way[i].distance_to(way[i - 1])
		if l >= left: c = way[i - 1].lerp(way[i], left / maxf(l, .01)); break
		left -= l
	var back := cover; var from := last_seen_pos if _t - last_seen_t < 8.0 else (squad.foe if squad and squad.foe != Vector3.INF else to)
	_find_cover(from, 6.5, Vector3.INF, c)
	if cover == Vector3.INF: cover = back; rush = c
	else: rush = cover
	if not _far(rush, 2.0): rush = Vector3.INF; rest_t = _t; return false
	rush_t = _t; dest = rush; sprint = true; may_fire = false; return true

## Behind a low wall: up to shoot, down when shot at or empty.
func _peek(reloading: bool) -> void:
	if crouch_ok and target_seen and not reloading and _shaken() < 0.6: crouch = true; return
	if _t > peek_t:
		peek_up = not peek_up
		peek_t = _t + (randf_range(1.6, 2.6) + nerve * 1.4 if peek_up else randf_range(0.6, 1.3) + _shaken() * 1.5)
	if _t - hit_t < 0.8: peek_up = false; peek_t = maxf(peek_t, _t + 0.9)
	crouch = reloading or not peek_up
	may_fire = may_fire and not crouch

func _wary(kind: StringName) -> void:
	var since := _t - last_seen_t
	if _shaken() > 0.45 or _t - hit_t < 2.0:
		crouch = true
		if cover == Vector3.INF and _t - cover_t > 2.0 and AiField.cover_left > 0 and last_seen_pos != Vector3.INF: _find_cover(last_seen_pos, 9.0, Vector3.INF)
		if cover != Vector3.INF and _far(cover, 0.9): dest = cover; crouch = false; sprint = _far(cover, 3.0)
		return
	if since < 1.4: crouch = cover != Vector3.INF and not _far(cover, 1.2); return
	var order: Dictionary = soldier.order if soldier.order is Dictionary else {}
	_advance(kind, order); sprint = false

func _goal_pos(kind: StringName, order: Dictionary) -> Vector3:
	match kind:
		&"move", &"hold":
			var o: Vector3 = order.get("pos", Vector3.ZERO)
			if order.get("exact", false): return o
			return _p if o == Vector3.ZERO else AiField.clear_of(o + Vector3(slot.x, 0, slot.y) * 3.0)
		&"attack_move":
			var tg = order.get("target", null)
			if is_instance_valid(tg) and tg is Node3D: return tg.global_position
			return AiField.clear_of(order.pos + Vector3(slot.x, 0, slot.y) * 4.0)
	if goal == Vector3.INF: return Vector3.INF
	return AiField.clear_of(goal + Vector3(slot.x, 0, slot.y) * goal_radius)

func _advance(kind: StringName, order: Dictionary) -> void:
	var gp := _goal_pos(kind, order)
	if gp == Vector3.INF: return
	if _far(gp, .8 if order.get("exact", false) else 2.2):
		dest = _route(gp); pace = 0.62 if slow and kind == &"auto" else 1.0
		var free := _t - contact_t > 8.0 and not _enemy_close()
		sprint = free and not slow and _far(gp, 25.0) and (hurry or not pushing)
		if squad and squad.anchor and _far(gp, 5.0): sprint = true      # keep level with the player
		return
	# there: take cover facing the enemy side, get low, watch
	if soldier.ammo < int(_wpn.mag) * 0.5: soldier.cmd.reload = true
	if order.get("exact", false): crouch = int(_t / 9.0 + _seed) % 4 != 0; return
	if cover == Vector3.INF and _t - cover_t > 12.0 and AiField.cover_left > 0: _find_cover(_p + face_dir * 45.0, 6.0, gp)
	if cover != Vector3.INF and _far(cover, 0.9) and cover.distance_to(gp) < 8.0: dest = cover; return
	crouch = int(_t / 7.0 + _seed) % 3 != 0

## Long trips follow the lane, a bit off the middle; short ones go straight through the navmesh.
func _route(gp: Vector3) -> Vector3:
	if goal_lane < 0 or not _far(gp, 48.0): return gp
	var a := AiField.lane_at(goal_lane, _p); var b := AiField.lane_at(goal_lane, gp)
	if absf(b - a) < 30.0: return gp
	# only pick a new step when the old one is nearly used up
	if path_dest != Vector3.INF and _far(path_dest, 12.0) and _t - path_t < 25.0 and signf(AiField.lane_at(goal_lane, path_dest) - a) == signf(b - a) and AiField.lane_point(goal_lane, AiField.lane_at(goal_lane, path_dest)).distance_to(path_dest) < 14.0: return path_dest
	return AiField.lane_point(goal_lane, a + signf(b - a) * minf(absf(b - a), 42.0), lateral)

func _retreat() -> bool:
	if _t < retreat_until:
		if soldier.hp > soldier.max_hp * 0.55 or (soldier.hp >= soldier.max_hp * 0.38 and _t - hit_t > 6.0): retreat_until = -1.0; return false
		if cover != Vector3.INF:
			if _far(cover, 1.0): dest = cover; sprint = true
			else: crouch = true; may_fire = target_seen and _p.distance_to(target.global_position) < 14.0
		else: crouch = true; may_fire = target_seen
		return true
	if soldier.hp > soldier.max_hp * lerpf(.52, .14, nerve) or _t - contact_t > 5.0 or _t - retreat_cd < 25.0: return false
	retreat_until = _t + 14.0; retreat_cd = _t
	var danger := last_seen_pos if last_seen_pos != Vector3.INF else _p + face_dir * 30.0
	cover = Vector3.INF
	var best := 45.0
	for m in AiField.men[soldier.side]:
		if m.role == &"medic" and m != soldier and m.alive:
			var d := _p.distance_to(m.global_position)
			if d < best and m.global_position.distance_to(danger) > _p.distance_to(danger) - 6.0: best = d; _set_cover(m.global_position - _flat(danger - m.global_position) * 1.8, danger)
	if cover == Vector3.INF: _find_cover(danger, 14.0, Vector3.INF)
	if cover == Vector3.INF: _set_cover(_p - _flat(danger - _p) * 16.0, danger)
	return true

## Medic: go to the worst wounded friend nearby.
func _tend() -> bool:
	if target_seen and _p.distance_to(target.global_position) < 22.0: return false
	if not soldier.skill_ready(0): return false
	var best = null; var score := 0.0
	for m in AiField.men[soldier.side]:
		if not is_instance_valid(m) or not m.alive or m == soldier or m.hp > m.max_hp * 0.72: continue
		var d := _p.distance_to(m.global_position)
		if d > 38.0: continue
		var v: float = (1.0 - m.hp / m.max_hp) * 60.0 - d
		if best == null or v > score: best = m; score = v
	if best == null: 
		if soldier.hp < soldier.max_hp * 0.6 and _t - hit_t > 2.0: skill1 = true; skill_aim = _p; crouch = true; return true
		return false
	if _p.distance_to(best.global_position) > 2.0: dest = best.global_position; sprint = _far(dest, 6.0); return true
	skill1 = true; skill_aim = best.global_position + Vector3.UP * 0.9; crouch = best.crouched
	return true

# ---------------------------------------------------------------- cover
func _set_cover(c: Vector3, from: Vector3) -> void:
	cover = c; cover_from = from; cover_t = _t; peek_up = false; peek_t = 0.0
	AiField.claims[soldier.get_instance_id()] = c

func _find_cover(from: Vector3, radius: float, near: Vector3, about := Vector3.INF) -> void:
	AiField.cover_left -= 1; cover = Vector3.INF; cover_t = _t; AiField.claims.erase(soldier.get_instance_id())
	var best := -INF; var pick := Vector3.INF; var foe := from + Vector3.UP * 1.4; var toward := _flat(from - _p)
	var a0 := randf() * TAU
	for i in 11:
		var mid := _p if about == Vector3.INF else about; var c := mid
		if i > 0: var a := a0 + i * 2.4; c = mid + Vector3(cos(a), 0, sin(a)) * radius * sqrt(i / 10.0)
		_q.from = c + Vector3.UP * 2.0; _q.to = c + Vector3.DOWN * 2.5
		var h := _space.intersect_ray(_q)
		if h.is_empty() or absf(h.position.y - _p.y) > 1.6 or h.normal.y < 0.7: continue
		c = h.position
		if near != Vector3.INF and c.distance_to(near) > goal_radius + 5.0: continue
		var low := c + Vector3.UP * 0.6; var dir := (foe - low).normalized()
		if not _blocked(low, low + dir * 2.2): continue
		var open := not _blocked(c + Vector3.UP * STAND_EYE, c + Vector3.UP * STAND_EYE + (foe - c - Vector3.UP * STAND_EYE).normalized() * 9.0)
		var taken := false
		for k in AiField.claims:
			if k != soldier.get_instance_id() and AiField.claims[k].distance_squared_to(c) < 9.0: taken = true; break
		if taken: continue
		if i > 0 and _blocked(mid + Vector3.UP * 1.0, c + Vector3.UP * 1.0): continue
		var v := (3.0 if open else 0.0) - mid.distance_to(c) * 0.35 + toward.dot(_flat(c - _p)) * (0.8 if pushing else -0.4)
		if v > best: best = v; pick = c
	if pick != Vector3.INF: _set_cover(pick, from)

# ---------------------------------------------------------------- skills
func _friends_near(p: Vector3, r: float) -> bool: return AiField.count_near(soldier.side, p, r) > 0

func _skills() -> void:
	if skill1 or skill2: return
	skill_wait -= THINK
	if skill_wait > 0.0: return
	var foe: int = 1 - soldier.side
	var known := last_seen_pos != Vector3.INF and _t - last_seen_t < 8.0
	var at := last_seen_pos
	if not known and squad and squad.foes > 0 and task != &"": known = true; at = squad.foe      # somebody else in the squad sees them
	var d := _p.distance_to(at) if known else INF
	var group := AiField.count_near(foe, at, 7.0) if known else 0
	var hidden: bool = known and (not target_seen or head_only or (is_instance_valid(target) and target is Soldier and (target.crouched or target.velocity.length_squared() < 1.0)))
	var here: int = AiField.count_near(soldier.side, _p, 11.0); var hot := _t - contact_t < 5.0
	var eager := nerve + (.35 if task == &"assault" else (.15 if task == &"flank" else 0.0))
	match soldier.role:
		&"rifleman":
			if known and d > 8.0 and d < 31.0 and (group >= 2 or hidden or task == &"assault") and soldier.skill_ready(0) and not _friends_near(at, 8.0): _use(1, at)
			elif hot and soldier.skill_ready(1) and (soldier.hp < soldier.max_hp * .75 or task == &"assault" or (target_seen and d < 45.0 and eager > .55)): _use(2)
		&"lmg":
			if target_seen and dest == Vector3.INF and d > 14.0 and soldier.skill_ready(0) and not soldier.deployed: _use(1, at)
			elif known and hot and (group >= 2 or hidden or task == &"base") and soldier.ammo > 8 and soldier.skill_ready(1): _use(2, at)
		&"grenadier":
			if known and d > 22.0 and d < 100.0 and (group >= 2 or (task != &"" and squad and squad.foes >= 3)) and soldier.skill_ready(1) and not _friends_near(at, 13.0): _use(2, at)
			elif known and d > 14.0 and d < 85.0 and (hidden or group >= 2 or eager > .6) and soldier.skill_ready(0) and not _friends_near(at, 8.5): _use(1, at)
		&"medic":
			if soldier.skill_ready(1) and here >= 2 and hot and _hurt_near(): _use(2)
		&"sniper":
			var cover_them: bool = known and squad != null and (task == &"withdraw" or squad.state == Squad.ASSAULT) and d > 14.0
			if known and soldier.skill_ready(0) and d > 12.0 and (cover_them or soldier.hp < soldier.max_hp * .7 or soldier.suppression > .5): _use(1, _p.lerp(at, clampf((22.0 if cover_them else 9.0) / d, .1, .6)))
			elif target_seen and d > 32.0 and soldier.skill_ready(1): _use(2)
func _hurt_near() -> bool:
	var n := 0.0
	for m in AiField.men[soldier.side]: if m.global_position.distance_squared_to(_p) < 100.0: n += (1.0 - m.hp / m.max_hp) + m.suppression * .5
	return n > .7

func _use(slot_: int, at := Vector3.INF) -> void:
	skill_wait = randf_range(1.2, 3.0) - nerve; AiField.skills[soldier.side] += 1; skill_aim = at; skill_hold = 0.35 if at != Vector3.INF else 0.0
	if slot_ == 1: skill1 = true
	else: skill2 = true

# ---------------------------------------------------------------- moving
func _check_stuck() -> void:
	if dest == Vector3.INF or not _far(dest, 1.5): _stuck_t = _t; _stuck_p = _p; return
	if _t - _stuck_t < 1.5: return
	if _p.distance_to(_stuck_p) < 0.7:
		_stuck_n += 1; path_dest = Vector3.INF
		_jump = true                                   # low walls are vaulted; if that fails, step aside
		if _stuck_n % 2 == 0: _dodge = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized(); _dodge_t = _t + 0.8
		if _stuck_n > 2: cover = Vector3.INF; lateral = randf_range(-3, 3); var a := randf() * TAU; slot = Vector2(cos(a), sin(a)) * randf_range(0.2, 0.8)
		if _stuck_n == 4: AiField.stuck_events += 1; if AiField.profile: AiField.stuck_at.append([_p, dest, path[mini(path_i, path.size() - 1)] if path else dest])
	else: _stuck_n = 0
	_stuck_t = _t; _stuck_p = _p

func _steer() -> Vector3:
	if _t < _dodge_t: return _dodge
	if dest == Vector3.INF: return sep if sep.length_squared() > 0.12 else Vector3.ZERO
	if path_dest == Vector3.INF or path_dest.distance_squared_to(dest) > 2.0 or (_t - path_t > (25.0 if _far(dest, 90.0) else 6.0) and _far(dest, 3.0)):
		if AiField.nav_left > 0:
			AiField.nav_left -= 1; path = AiField.nav_path(soldier.get_world_3d(), _p, dest); path_i = 1; path_dest = dest; path_t = _t
	if path.is_empty(): return _flat(dest - _p)
	while path_i < path.size() - 1 and not _far(path[path_i], 0.9): path_i += 1
	if path_i >= path.size(): return Vector3.ZERO
	if path_i == path.size() - 1 and not _far(path[path_i], 0.5): return Vector3.ZERO
	return (_flat(path[path_i] - _p) + sep * 0.55).limit_length(1.0)

func _act(dt: float) -> void:
	var c = soldier.cmd
	var mv := _steer() * pace
	c.move = mv; c.sprint = sprint and mv.length_squared() > 0.3; c.crouch = crouch; c.jump = _jump; _jump = false
	_eye = soldier.eye_pos()
	react_left = maxf(react_left - dt, 0.0)
	_aim(dt, mv)
	c.reload = soldier.ammo <= 0 or (c.reload and not target_seen) or (not target_seen and _t - last_seen_t > 2.5 and _t - contact_t < 20.0 and soldier.ammo < int(_wpn.get("mag", 8)) * 0.6)
	c.ads = target_seen and react_left <= 0.0 and not c.sprint and _p.distance_squared_to(last_seen_pos) > 100.0
	c.skill1 = false; c.skill2 = false
	if skill1 or skill2:
		if skill_aim != Vector3.INF:
			look = look.slerp((skill_aim - _eye).normalized(), 0.35) if absf(look.dot((skill_aim - _eye).normalized())) < 0.99 else (skill_aim - _eye).normalized()
			look = look.normalized(); c.aim = skill_aim; c.sprint = false; c.fire = false
		skill_hold -= dt
		if skill_hold <= 0.0: c.skill1 = skill1; c.skill2 = skill2; skill1 = false; skill2 = false; skill_aim = Vector3.INF
		return
	c.fire = _trigger(dt)

func _aim(dt: float, mv: Vector3) -> void:
	var c = soldier.cmd
	var want: Vector3; var dist := 30.0
	if is_instance_valid(target) and target.alive and (target_seen or _t - last_seen_t < 2.0) and react_left <= 0.12:
		var tp: Vector3 = target.global_position if target_seen else last_seen_pos
		tp.y += _aim_height(target) + (0.36 if head_only else 0.0)
		dist = maxf(_eye.distance_to(tp), 0.5); want = (tp - _eye) / dist
		var tv: Vector3 = target.velocity if "velocity" in target else Vector3.ZERO
		var mult: float = AIM[_skill()]
		var floor_: float = 0.0072 * mult * (1.0 + mv.length() * 1.3) * (1.0 + tv.length() * 0.22) * (1.0 + _shaken() * 1.9) * (1.0 + 2.6 * murk * murk + .9 * murk)
		if _model == &"sniper": floor_ *= 0.45
		elif _model == &"smg": floor_ *= 1.5
		if target_seen: on_target += dt; err = maxf(lerpf(err, floor_, 1.0 - exp(-dt / (1.2 + murk * 1.8))), 0.001)
		if _t > err_next: err_next = _t + randf_range(0.3, 0.55); err_goal = Vector2(randfn(0.0, 1.0), randfn(0.0, 0.75)).limit_length(2.4)
		err_off = err_off.lerp(err_goal, 1.0 - exp(-dt * 9.0))
		var right := want.cross(Vector3.UP).normalized()
		want = (want + right * err_off.x * err + Vector3.UP * err_off.y * err).normalized()
	else:
		on_target = 0.0
		if last_seen_pos != Vector3.INF and _t - last_seen_t < 5.0: want = (last_seen_pos + Vector3.UP * 1.3 - _eye).normalized()
		elif mv.length_squared() > 0.05: want = _flat(mv).rotated(Vector3.UP, sin(_t * 0.7 + _seed) * 0.35)
		else: want = _flat(face_dir).rotated(Vector3.UP, sin(_t * 0.35 + _seed) * 0.8)
	var ang := look.angle_to(want)
	if ang > 0.0005:
		var step := minf(1.0, (6.5 * dt) / ang)
		if ang > 3.0: look = look.rotated(Vector3.UP, 6.5 * dt)
		else: look = look.slerp(want, step).normalized()
	c.aim = _eye + look * dist

## Trigger discipline: semi-automatic clicks, short bursts, and never through a friend.
func _trigger(dt: float) -> bool:
	fire_wait -= dt
	if guard_range > 0.0 and target_seen and _hold_fire(): return false
	var suppressing: bool = not target_seen and last_seen_pos != Vector3.INF and not crouch and _t - hit_t > 1.0 and _t - last_seen_t < (6.0 if _model == &"lmg" else 4.0) and (_model == &"lmg" or task == &"base" or (task == &"flank" and rush == Vector3.INF)) and soldier.role not in [&"sniper", &"medic"]
	if _model == &"lmg" and burst > 0.0: gun_t += dt
	if (not may_fire and not suppressing) or react_left > 0.0 or soldier.ammo <= 0 or soldier.cmd.sprint:
		burst = 0.0; return false
	if burst > 0.0:
		burst -= dt
		if Engine.get_physics_frames() % 6 == 0 and _friend_in_line(): burst = 0.0; fire_wait = 0.3; return false
		return true
	if fire_wait > 0.0: return false
	var tp := last_seen_pos + Vector3.UP * 1.1
	var d := _eye.distance_to(tp)
	if look.angle_to(tp - _eye) > 0.05 + 0.8 / maxf(d, 2.0) + err: return false
	if _friend_in_line():
		fire_wait = 0.25; _friend_wait += 0.25
		if _friend_wait > 1.0:                       # step aside for a clear shot
			_friend_wait = 0.0; _dodge = Vector3(-look.z, 0, look.x).normalized() * (1.0 if randf() < 0.5 else -1.0); _dodge_t = _t + 0.7
		return false
	_friend_wait = 0.0
	var far := clampf(d / 60.0, 0.0, 1.3) + (.9 if suppressing and _model != &"lmg" else 0.0)
	match _model:
		&"lmg": burst = randf_range(5, 10) * 60.0 / float(_wpn.rpm); fire_wait = randf_range(0.5, 0.9) + far * 0.35
		&"smg": burst = randf_range(3, 6) * 60.0 / float(_wpn.rpm); fire_wait = randf_range(0.35, 0.6) + far * 0.4
		&"sniper": fire_wait = randf_range(1.6, 2.6)
		_: fire_wait = randf_range(0.42, 0.7) + far * 0.45
	return true

## Defenders let them come, unless they are already in a fight.
func _hold_fire() -> bool:
	if not is_instance_valid(target) or _p.distance_to(target.global_position) < guard_range or _t - hit_t < 10.0 or soldier.suppression > .15 or soldier.since_shot < 8.0: return false
	for m in AiField.men[soldier.side]: if m.since_shot < 4.0 and m.global_position.distance_squared_to(_p) < 1200.0: return false
	return true

func _friend_in_line() -> bool:
	var reach := _eye.distance_to(last_seen_pos) + 12.0 if last_seen_pos != Vector3.INF else 60.0
	for m in AiField.men[soldier.side]:
		if m == soldier or not is_instance_valid(m) or not m.alive: continue
		var v: Vector3 = m.global_position + Vector3.UP * (0.6 if m.crouched else 0.95) - _eye
		var along := v.dot(look)
		if along < 0.2 or along > reach: continue
		var off := v - look * along
		var side_ := Vector2(off.x, off.z).length()
		if side_ < 0.55 + along * 0.018 and absf(off.y) < 1.05 + along * 0.012: return true
	return false
