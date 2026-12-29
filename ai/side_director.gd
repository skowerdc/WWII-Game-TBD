class_name SideDirector extends Node
## Runs one side by its sliders: money, recruits, lanes, waves, defence, upgrades. For the player it is also the Lt.
const START_SQUAD: Array[StringName] = [&"rifleman", &"rifleman", &"medic", &"rifleman", &"lmg", &"grenadier", &"rifleman", &"rifleman", &"rifleman", &"lmg"]
const EDGE := {"income": [.8, 1.0, 1.4, 1.85], "train": [1.2, 1.0, .78, .6], "start": [0.0, 0.0, 150.0, 350.0]}     ## what the enemy army gets by difficulty
const DEFENSE_COST := [90.0, 140.0, 200.0]
const TECH_CAP := 350.0
const THREAT_R := 45.0
var side := 0
var st                                           ## Match.SideState
var lt := Lieutenant.new()
var men := {}                                    ## soldier -> {lane, state: gather|push|guard, since}
var lane_info := [{}, {}, {}]                    ## per lane: obj, obj_id, rally, rally_id, push_n, wait
var threats := {}                                ## point id (or -1 for the base) -> number of enemies
var squads: Array[Squad] = []                    ## the attacking group on each lane
var calls: Array = []                            ## pushes somebody asked for: {squad, id, pos, men, until, mine}
var tasks: Array = []                            ## {pos, lane, until, men}: extra guards the Lt. was asked for
var income_rate := 0.0                           ## smoothed supply per minute, for the UI
var _tick := 0.0
var _slow := 0.0
var _beat := 0.0
var _started := false
var _short := 0.0

func setup(p_side: int) -> void:
	side = p_side; st = Match.sides[side]; Match.director[side] = self; name = "Director%d" % side
	lt.d = self
	for l in 3: var q := Squad.new(); q.side = side; q.lane = l; squads.append(q)
	Events.soldier_hit.connect(_on_hit); Events.supply_delivered.connect(_on_supply)
	Events.truck_destroyed.connect(func(s: int, p: Vector3): if s == side: lt.truck_lost(p))
	Events.soldier_died.connect(func(s, _k, _z): men.erase(s))
	Events.point_captured.connect(_on_point)
	if st.is_ai: EnemyCommander.attach(self)

func radio_answer(id: int, yes: bool) -> void: lt.answer(id, yes)

func _on_hit(s, attacker, _zone, _amount) -> void:
	if s.side == side and is_instance_valid(s.brain): s.brain.on_hit(attacker)

func _on_point(id: int, s: int) -> void:
	_tick = minf(_tick, 0.05)
	if s != side: lane_info[Defs.POINTS[id].lane].lost_t = AiField.now()

func _physics_process(dt: float) -> void:
	if not Match.running or st == null: return
	if not _started: _started = true; _start_squad(); st.supply += _edge("start") if _foe() else 0.0
	_income(Defs.base_income(side) / 60.0 * dt)
	_production(dt)
	_tick -= dt; _slow -= dt
	_beat -= dt
	if _beat <= 0.0: _beat = .25; for q in squads: q.tick()
	if _beat == .25: for c in calls: c.squad.tick()
	if _tick <= 0.0: _tick = 1.0; _collect(); _scan_threats(); _plan()
	if _slow <= 0.0: _slow = 6.0; _rebalance()
	if side == Match.player_side: lt.step(dt)

# ---------------------------------------------------------------- economy
func _on_supply(s: int, amount: float) -> void: if s == side: _income(amount)

## Splits every bit of supply by the priority sliders. Shares that cannot be used go to the troops.
func _foe() -> bool: return side != Match.player_side and not Match.sides[Match.player_side].is_ai
func _edge(k: String) -> float: return EDGE[k][clampi(Match.difficulty, 0, 3)]
func _income(amount: float) -> void:
	if _foe(): amount *= _edge("income")
	var t: float = maxf(st.priorities[&"troops"], 0.01); var d: float = st.priorities[&"defense"]; var k: float = st.priorities[&"tech"]
	if st.defense_level >= 3: d = 0.0
	if st.upgrades.size() >= Defs.UPGRADES.size() or (st.upgrade_target == &"" and st.tech_pool >= TECH_CAP): k = 0.0
	if living() >= Defs.MEN_CAP and st.supply > 400.0 and d + k > 0.0: t = 0.0
	var sum := t + d + k
	st.supply += amount * t / sum; st.defense_pool += amount * d / sum; st.tech_pool += amount * k / sum
	if st.defense_level < 3 and st.defense_pool >= DEFENSE_COST[st.defense_level]:
		st.defense_pool -= DEFENSE_COST[st.defense_level]; st.defense_level += 1
	if st.upgrade_target != &"":
		var cost := float(Defs.UPGRADES[st.upgrade_target].cost)
		st.upgrade_progress = clampf(st.tech_pool / cost, 0.0, 1.0)
		if st.tech_pool >= cost:
			var id: StringName = st.upgrade_target
			st.tech_pool -= cost; st.upgrades.append(id); st.upgrade_target = &""; st.upgrade_progress = 0.0
			Events.upgrade_done.emit(side, id)
	else: st.upgrade_progress = 0.0

func produce_time() -> float: return (11.0 if Match.has_upgrade(side, &"drill") else Defs.PRODUCE_TIME) * (_edge("train") if _foe() else 1.0)

func _production(dt: float) -> void:
	st.produce_left = maxf(st.produce_left - dt, 0.0)
	st.next_role = _pick_role()
	if st.produce_left > 0.0 or living() >= Defs.MEN_CAP: return
	if st.supply < Defs.ROLE_COST[st.next_role]:
		_short += dt                                   # waited too long for the dear one: take a rifleman
		if _short < 20.0 or st.supply < Defs.ROLE_COST[&"rifleman"] or st.mix[&"rifleman"] < 0.05: return
		st.next_role = &"rifleman"
	_short = 0.0; st.supply -= Defs.ROLE_COST[st.next_role]; st.produce_left = produce_time()
	spawn(st.next_role, _pick_lane())

## Everyone counts toward the 20: field men, the two HQ guards and the player's own soldier.
func living() -> int: return Match.living(side).size()

func _pick_role() -> StringName:
	var have := {}; var total := 0.0; var sum := 0.0
	for r in Defs.ROLES: have[r] = 0; sum += st.mix[r]
	for s in Match.soldiers: if s.side == side and s.alive and not s.has_meta(&"guard"): have[s.role] += 1; total += 1.0
	if sum <= 0.01: return &"rifleman"
	var best := &"rifleman"; var gap := -INF
	for r in Defs.ROLES:
		if st.mix[r] < 0.02: continue
		var g: float = st.mix[r] / sum * (total + 1.0) - have[r]
		if g > gap: gap = g; best = r
	return best

func _lane_share(l: int) -> float:
	var sum: float = st.lanes[0] + st.lanes[1] + st.lanes[2]
	return 1.0 / 3.0 if sum < 0.02 else st.lanes[l] / sum

func _pick_lane() -> int:
	var n := [0, 0, 0]; var total := 0
	for s in men: n[men[s].lane] += 1; total += 1
	var best := 1; var gap := -INF
	for l in 3:
		var g: float = _lane_share(l) * (total + 1) - n[l] + randf() * 0.15    # ties fall at random: lane 0 is short for one side only
		if g > gap: gap = g; best = l
	return best

func spawn(role: StringName, lane: int):
	var s = Soldier.create(side, role); s.lane = lane
	var p: Vector3 = st.base.spawn_point() if st.base and is_instance_valid(st.base) else Defs.BASE_POS[side] + Vector3(randf_range(-5, 5), 0.5, randf_range(-5, 5))
	var f: Vector3 = -Defs.BASE_POS[side].normalized()
	s.rotation.y = atan2(-f.x, -f.z); s.position = p
	Match.world.add_child(s); s.global_position = p
	men[s] = {"lane": lane, "state": &"gather", "since": AiField.now()}
	return s

func _start_squad() -> void: for r in START_SQUAD: spawn(r, _pick_lane())

# ---------------------------------------------------------------- lanes
## Points of a lane in the order this side meets them.
func lane_points(l: int) -> Array:
	var out := Match.points.filter(func(p): return Defs.POINTS[p.id].lane == l)
	out.sort_custom(func(a, b): return (AiField.lane_at(l, a.global_position) < AiField.lane_at(l, b.global_position)) == (side == 0))
	return out

func enemy_base_pos() -> Vector3:
	var b = Match.sides[1 - side].base
	return b.flag_pos() if b and is_instance_valid(b) else Defs.BASE_POS[1 - side]
func own_base_pos() -> Vector3: return st.base.flag_pos() if st.base and is_instance_valid(st.base) else Defs.BASE_POS[side]

func _collect() -> void:
	for s in men.keys(): if not is_instance_valid(s) or not s.alive: men.erase(s)
	for s in Match.soldiers:
		if s.side == side and s.alive and not s.has_meta(&"guard") and not men.has(s): men[s] = {"lane": clampi(s.lane, 0, 2), "state": &"gather", "since": AiField.now()}
	for s in men:
		if s.lane != men[s].lane and men[s].state != &"called": men[s].lane = clampi(s.lane, 0, 2); men[s].state = &"gather"; men[s].since = AiField.now()

func _scan_threats() -> void:
	threats.clear(); var foe := 1 - side
	var n := AiField.count_near(foe, own_base_pos(), 60.0)
	if n > 0: threats[-1] = n
	for p in Match.points:
		if p.owner_side != side: continue
		n = AiField.count_near(foe, p.global_position, THREAT_R)
		if n > 0: threats[p.id] = n

func wave_size() -> int: return clampi(roundi(lerpf(6.0, 4.0, st.stance)), 4, 6)

func _plan() -> void:
	var by_lane := [[], [], []]
	for s in men: if not s.is_player and men[s].state != &"called": by_lane[men[s].lane].append(s)
	var held := Match.points_held(side)
	for l in 3: _plan_lane(l, by_lane[l], held)
	_defend()
	_run_tasks()
	_run_calls()

func _plan_lane(l: int, crew: Array, held: int) -> void:
	var now := AiField.now(); var info: Dictionary = lane_info[l]
	var rally := own_base_pos(); var rally_id := -1; var obj := Vector3.INF; var obj_id := -2
	for p in lane_points(l):
		if p.owner_side == side: 
			if obj_id == -2: rally = p.global_position; rally_id = p.id
		elif obj_id == -2: obj = p.global_position; obj_id = p.id
	# storming the HQ: the bolder the stance, the less ground has to be held first
	if obj_id == -2 and held >= (2 if st.stance >= 0.95 else (3 if st.stance >= 0.8 else (4 if st.stance >= 0.45 else 9))): obj = enemy_base_pos(); obj_id = -1
	if st.stance < 0.2 and obj_id >= 0 and obj_id != lane_points(l)[0].id: obj = Vector3.INF; obj_id = -2
	if info.get("obj_id", -9) != obj_id:             # the front moved: everyone regroups at the new rally
		for s in crew: if men[s].state == &"push": men[s].state = &"gather"; men[s].since = now
	info.obj = obj; info.obj_id = obj_id; info.rally = rally; info.rally_id = rally_id
	var ready_ := []; var push := []
	for s in crew:
		if men[s].state == &"push": push.append(s)
		elif s.global_position.distance_to(rally) < 26.0: ready_.append(s)
	info.waiting = ready_.size(); info.push_n = push.size(); info.crew = crew.size()
	if push.size() == 1 and push[0].global_position.distance_to(obj) > 30.0 and info.get("sent", 1) > 1:   # wave is broken
		men[push[0]].state = &"gather"; men[push[0]].since = now; push.clear()
	# leave a garrison while cautious; none when all-out
	var keep := 0 if rally_id < 0 else roundi(lerpf(2.4, 0.0, st.stance))
	var need := wave_size() + (3 if obj_id == -1 else 0)
	if side == Defs.DE and now - float(info.get("lost_t", -99.0)) < 30.0: need = 3; keep = mini(keep, 1)      # hit back before they have dug in
	var oldest := 0.0
	for s in ready_: oldest = maxf(oldest, now - men[s].since)
	var can := ready_.size() - keep
	var go := obj_id != -2 and not threats.has(rally_id) and (can >= need or (push.size() >= 2 and can >= 1 and oldest > 12.0) or (oldest > lerpf(110.0, 45.0, st.stance) and can >= maxi(1, need - 2)) or (oldest > 160.0 and can >= 1 and obj_id >= 0 and crew.size() <= 2))
	if info.get("force", false) and obj_id != -2 and not ready_.is_empty(): go = true; keep = 0; info.force = false
	if go:
		ready_.sort_custom(func(a, b): return a.global_position.distance_squared_to(obj) < b.global_position.distance_squared_to(obj))
		for i in ready_.size() - keep: men[ready_[i]].state = &"push"; men[ready_[i]].since = now; push.append(ready_[i])
		info.sent = push.size()
	var mean := 0.0
	for s in push: mean += s.global_position.distance_to(obj)
	mean /= maxf(push.size(), 1.0)
	for s in crew:
		var b: SoldierBrain = s.brain
		if b == null: continue
		var pushing: bool = men[s].state == &"push"
		b.goal_lane = l; b.pushing = pushing
		b.goal = obj if pushing else rally
		b.goal_radius = (7.0 if obj_id >= 0 else 9.0) if pushing else (Defs.CAPTURE_RADIUS - 3.0)
		if not pushing: b.slow = false
		b.hurry = not pushing; b.guard_range = 0.0
		var ahead := AiField.lane_point(l, AiField.lane_at(l, b.goal) + (40.0 if side == 0 else -40.0))
		b.face_dir = b._flat(ahead - b.goal) if ahead.distance_to(b.goal) > 2.0 else b._flat(enemy_base_pos() - b.goal)
	squads[l].plan(push, obj, rally, st.stance)
	_post(crew.filter(func(s): return men[s].state != &"push" and s.brain and s.global_position.distance_to(rally) < 24.0))

## Men holding a place spread over an arc toward the enemy, five yards or more apart, each with his own sector, one watching the back.
func _post(guards: Array) -> void:
	guards.sort_custom(func(a, b): return a.get_instance_id() < b.get_instance_id())
	var n := guards.size()
	for i in n:
		var b: SoldierBrain = guards[i].brain; var a := (float(i) / maxf(1.0, n - 1) - .5) * 2.4 if n > 1 else 0.0
		if n > 3 and i == n - 1: a = PI
		var f := b.face_dir.rotated(Vector3.UP, a); b.slot = Vector2(f.x, f.z) * (.55 + .4 * (i % 2)); b.face_dir = f
		b.guard_range = {&"lmg": 85.0, &"sniper": 0.0}.get(guards[i].role, 72.0 if side == Defs.US else 58.0)

## Pull the nearest waiting men to points under attack; the base comes first and may call anyone.
func _defend() -> void:
	var keys := threats.keys(); keys.sort()
	var used := {}
	for id in keys:
		var pos: Vector3 = own_base_pos() if id == -1 else _point(id).global_position
		var want: int = threats[id] + 1; var pool := []
		for s in men:
			if s.is_player or used.has(s) or s.brain == null: continue
			var d: float = s.global_position.distance_to(pos)
			var limit := 260.0 if id == -1 else lerpf(190.0, 90.0, st.stance)
			if men[s].state == &"called" and (id != -1 or threats[-1] < 3): continue
			if men[s].state == &"push" and (d > 70.0 and (id != -1 or threats[-1] < 3 or st.stance > 0.75)): continue
			if threats.has(lane_info[men[s].lane].get("rally_id", -9)) and lane_info[men[s].lane].rally_id != id and id != -1: continue
			if d < limit: pool.append([d, s])
		pool.sort_custom(func(a, b): return a[0] < b[0])
		for i in mini(want, pool.size()): var s = pool[i][1]; used[s] = true; _send(s, pos, 9.0)

func _send(s, pos: Vector3, r: float) -> void:
	var b: SoldierBrain = s.brain
	b.goal = pos; b.goal_radius = r; b.pushing = false; b.guard_range = 0.0; b.leave_squad(); b.hurry = true; b.slow = false
	b.goal_lane = men[s].lane if AiField.lane_point(b.goal_lane, AiField.lane_at(b.goal_lane, pos)).distance_to(pos) < 25.0 else -1
	b.face_dir = b._flat(enemy_base_pos() - pos)

func _run_tasks() -> void:
	var now := AiField.now()
	tasks = tasks.filter(func(t): return t.until > now)
	for t in tasks:
		t.men = t.men.filter(func(s): return is_instance_valid(s) and s.alive and not s.is_player)
		if t.men.size() < 2:
			var best = null; var bd := 260.0
			for s in men:
				if s.is_player or men[s].state != &"gather" or s in t.men: continue
				var d: float = s.global_position.distance_to(t.pos)
				if d < bd: bd = d; best = s
			if best: t.men.append(best)
		for s in t.men: if s.brain: _send(s, t.pos, 6.0)

# ---------------------------------------------------------------- pushes on demand: a right click, the Lt., or the player going forward
## Point near a spot on the map: its id, -1 for the enemy HQ, -9 for open ground.
func objective_at(p: Vector3) -> int:
	if p.distance_to(enemy_base_pos()) < 38.0: return -1
	for o in Defs.POINTS: if o.pos.distance_to(p) < 30.0: return o.id
	return -9
func objective_pos(id: int) -> Vector3: return enemy_base_pos() if id == -1 else _point(id).global_position
func objective_name(id: int) -> String: return "their HQ" if id == -1 else ("open ground" if id == -9 else lt._the(id))
## Sends the given men, or else the nearest free ones, to take a place together. Returns the call.
func push(at: Vector3, units: Array = [], want := 6, mine := false) -> Dictionary:
	var id := objective_at(at); if id != -9: at = objective_pos(id)
	var c := {}
	for o in calls: if o.mine == mine and (mine or o.pos.distance_to(at) < 12.0): c = o
	if c.is_empty():
		var q := Squad.new(); q.side = side; q.lane = -1; c = {"squad": q, "men": [], "mine": mine}; calls.append(c)
	c.id = id; c.pos = at; c.until = AiField.now() + 170.0
	var pool := []
	if units.is_empty():
		var from: Vector3 = Match.player_soldier.global_position if mine and is_instance_valid(Match.player_soldier) else at
		for s in men:
			if s.is_player or s.brain == null or men[s].state == &"called" or s.order.get("kind", &"auto") != &"auto": continue
			pool.append([s.global_position.distance_to(from) + (45.0 if men[s].state == &"push" else 0.0), s])
		pool.sort_custom(func(a, b): return a[0] < b[0])
		pool = pool.filter(func(x): return x[0] < (120.0 if pool.size() > 3 and pool[2][0] < 120.0 else 280.0)).slice(0, maxi(0, want - c.men.size()))
	else: pool = units.filter(func(u): return is_instance_valid(u) and men.has(u) and not u.is_player).map(func(u): return [0.0, u])
	for x in pool: _enlist(c, x[1])
	return c
func _enlist(c: Dictionary, s) -> void:
	for o in calls: o.men.erase(s)
	s.order = {"kind": &"auto", "pos": Vector3.ZERO, "target": null}; men[s].state = &"called"; men[s].since = AiField.now(); c.men.append(s)
func _dismiss(c: Dictionary) -> void:
	for s in c.men:
		if is_instance_valid(s) and men.has(s):
			men[s].state = &"gather"; men[s].since = AiField.now(); if s.brain: s.brain.leave_squad()
			if c.id >= 0: s.lane = Defs.POINTS[c.id].lane; men[s].lane = s.lane
	calls.erase(c)
func _run_calls() -> void:
	var now := AiField.now(); if side == Match.player_side: _with_player()
	for c in calls.duplicate():
		c.men = c.men.filter(func(s): return is_instance_valid(s) and s.alive and men.has(s) and not s.is_player and s.order.get("kind", &"auto") == &"auto")
		var ours: bool = c.id >= 0 and _point(c.id).owner_side == side and not threats.has(c.id)
		if ours: c.done = c.get("done", now)
		else: c.erase("done")
		if c.men.is_empty() and not c.mine or now > c.until or (ours and now - c.done > 14.0): _dismiss(c); continue
		for s in c.men:
			var b: SoldierBrain = s.brain
			if b == null: continue
			b.goal = c.pos; b.goal_radius = 8.0; b.pushing = true; b.hurry = true; b.guard_range = 0.0; b.lateral = b.slot.x * 5.0
			b.goal_lane = Defs.POINTS[c.id].lane if c.id >= 0 and s.global_position.distance_to(c.pos) > 90.0 else -1
			if b.goal_lane >= 0 and AiField.lane_point(b.goal_lane, AiField.lane_at(b.goal_lane, s.global_position)).distance_to(s.global_position) > 60.0: b.goal_lane = -1
			b.face_dir = b._flat(enemy_base_pos() - c.pos)
		c.squad.plan(c.men, c.pos, own_base_pos(), .8)

## The men around the player fight with him: beside him while he goes forward, covering him while he moves, going round the enemy while he shoots.
var _trail: Array = []
var _forward_t := -99.0
func forward() -> bool: return AiField.now() - _forward_t < 16.0
func _with_player() -> void:
	var ps = Match.player_soldier; var c := {}
	for o in calls: if o.mine: c = o
	if not is_instance_valid(ps) or not ps.alive:
		_trail.clear(); if not c.is_empty(): c.squad.anchor = null; c.mine = false
		return
	var p: Vector3 = ps.global_position; _trail.append(p); if _trail.size() > 7: _trail.pop_front()
	var way: Vector3 = p - _trail[0]; way.y = 0.0; var toward := _choose(p, way)
	var goal := objective_pos(toward)
	if way.length() > 9.0 and way.normalized().dot((goal - p).normalized()) > .45 or (ps.since_shot < 4.0 and p.distance_to(goal) < 110.0): _forward_t = AiField.now()
	if not forward():
		if not c.is_empty(): c.squad.anchor = null
		return
	if c.is_empty(): c = push(goal, [], 5, true); lt.joined(toward, c.men.size())
	elif c.id != toward and way.length() > 14.0 and p.distance_to(c.pos) > p.distance_to(goal): c = push(goal, [], 5, true); lt.goal = toward; lt.joined(toward, c.men.size())
	c.until = AiField.now() + 60.0; c.squad.anchor = ps
	for s in men:                                     # whoever is near comes along, up to a squad
		if c.men.size() >= 7: break
		if s.is_player or s in c.men or s.brain == null or s.order.get("kind", &"auto") != &"auto" or men[s].state == &"called" or s.global_position.distance_to(p) > 50.0: continue
		if men[s].state == &"gather" and threats.has(lane_info[men[s].lane].get("rally_id", -9)): continue
		_enlist(c, s)
	for s in c.men.duplicate(): if s.global_position.distance_to(p) > 170.0 and c.men.size() > 3: c.men.erase(s); men[s].state = &"gather"
## Where the player seems to be heading; without a clear direction, what the Lt. ordered.
func _choose(p: Vector3, way: Vector3) -> int:
	var best := -1; var low := INF
	for id in [0, 1, 2, 3, 4, -1]:
		if id >= 0 and _point(id).owner_side == side and not threats.has(id): continue
		var to := objective_pos(id) - p; to.y = 0.0; var cost := to.length() * (1.5 - (way.normalized().dot(to.normalized()) if way.length() > 5.0 else 0.0)) - (45.0 if id == lt.goal else 0.0) + (90.0 if id == -1 and Match.points_held(side) < 3 else 0.0)
		if cost < low: low = cost; best = id
	return best

func _point(id: int): 
	for p in Match.points: if p.id == id: return p
	return null

## Follow the lane sliders with men who are already out, one at a time.
func _rebalance() -> void:
	var n := [0, 0, 0]; var total := 0
	for s in men: n[men[s].lane] += 1; total += 1
	if total < 3: return
	var over := -1; var under := -1; var hi := 1.2; var lo := -0.8
	for l in 3:
		var g: float = n[l] - _lane_share(l) * total
		if g > hi: hi = g; over = l
		if g < lo: lo = g; under = l
	if over < 0 or under < 0: return
	var best = null; var bd := INF
	for s in men:
		if s.is_player or men[s].lane != over or men[s].state != &"gather" or s.order.get("kind", &"auto") != &"auto": continue
		var d: float = s.global_position.distance_to(lane_info[under].get("rally", own_base_pos()))
		if d < bd: bd = d; best = s
	if best: move_to_lane(best, under)

func move_to_lane(s, l: int) -> void:
	s.lane = l; men[s].lane = l; men[s].state = &"gather"; men[s].since = AiField.now()
