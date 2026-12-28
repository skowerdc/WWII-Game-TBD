class_name SideDirector extends Node
## Runs one side by its sliders: money, recruits, lanes, waves, defence, upgrades. For the player it is also the Lt.
const START_SQUAD: Array[StringName] = [&"rifleman", &"rifleman", &"medic", &"rifleman", &"lmg", &"grenadier", &"rifleman", &"rifleman"]
const DEFENSE_COST := [90.0, 140.0, 200.0]
const TECH_CAP := 350.0
const THREAT_R := 45.0
var side := 0
var st                                           ## Match.SideState
var lt := Lieutenant.new()
var men := {}                                    ## soldier -> {lane, state: gather|push|guard, since}
var lane_info := [{}, {}, {}]                    ## per lane: obj, obj_id, rally, rally_id, push_n, wait
var threats := {}                                ## point id (or -1 for the base) -> number of enemies
var tasks: Array = []                            ## {pos, lane, until, men}: extra guards the Lt. was asked for
var income_rate := 0.0                           ## smoothed supply per minute, for the UI
var _tick := 0.0
var _slow := 0.0
var _started := false
var _short := 0.0

func setup(p_side: int) -> void:
	side = p_side; st = Match.sides[side]; Match.director[side] = self; name = "Director%d" % side
	lt.d = self
	Events.soldier_hit.connect(_on_hit); Events.supply_delivered.connect(_on_supply)
	Events.truck_destroyed.connect(func(s: int, p: Vector3): if s == side: lt.truck_lost(p))
	Events.soldier_died.connect(func(s, _k, _z): men.erase(s))
	Events.point_captured.connect(_on_point)
	if st.is_ai: EnemyCommander.attach(self)

func radio_answer(id: int, yes: bool) -> void: lt.answer(id, yes)

func _on_hit(s, attacker, _zone, _amount) -> void:
	if s.side == side and is_instance_valid(s.brain): s.brain.on_hit(attacker)

func _on_point(_id: int, _s: int) -> void: _tick = minf(_tick, 0.05)

func _physics_process(dt: float) -> void:
	if not Match.running or st == null: return
	if not _started: _started = true; _start_squad()
	_income(Defs.base_income(side) / 60.0 * dt)
	_production(dt)
	_tick -= dt; _slow -= dt
	if _tick <= 0.0: _tick = 1.0; _collect(); _scan_threats(); _plan()
	if _slow <= 0.0: _slow = 6.0; _rebalance()
	if side == Match.player_side: lt.step(dt)

# ---------------------------------------------------------------- economy
func _on_supply(s: int, amount: float) -> void: if s == side: _income(amount)

## Splits every bit of supply by the priority sliders. Shares that cannot be used go to the troops.
func _income(amount: float) -> void:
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

func produce_time() -> float: return 22.0 if Match.has_upgrade(side, &"drill") else Defs.PRODUCE_TIME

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
		if s.lane != men[s].lane: men[s].lane = clampi(s.lane, 0, 2); men[s].state = &"gather"; men[s].since = AiField.now()

func _scan_threats() -> void:
	threats.clear(); var foe := 1 - side
	var n := AiField.count_near(foe, own_base_pos(), 60.0)
	if n > 0: threats[-1] = n
	for p in Match.points:
		if p.owner_side != side: continue
		n = AiField.count_near(foe, p.global_position, THREAT_R)
		if n > 0: threats[p.id] = n

func wave_size() -> int: return clampi(roundi(lerpf(5.0, 3.0, st.stance)), 3, 5)

func _plan() -> void:
	var by_lane := [[], [], []]
	for s in men: if not s.is_player: by_lane[men[s].lane].append(s)
	var held := Match.points_held(side)
	for l in 3: _plan_lane(l, by_lane[l], held)
	_defend()
	_run_tasks()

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
		b.slow = pushing and push.size() > 1 and s.global_position.distance_to(obj) < mean - 9.0 and s.global_position.distance_to(obj) > 45.0
		b.hurry = not pushing
		var ahead := AiField.lane_point(l, AiField.lane_at(l, b.goal) + (40.0 if side == 0 else -40.0))
		b.face_dir = b._flat(ahead - b.goal) if ahead.distance_to(b.goal) > 2.0 else b._flat(enemy_base_pos() - b.goal)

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
			if men[s].state == &"push" and (d > 70.0 and (id != -1 or threats[-1] < 3 or st.stance > 0.75)): continue
			if threats.has(lane_info[men[s].lane].get("rally_id", -9)) and lane_info[men[s].lane].rally_id != id and id != -1: continue
			if d < limit: pool.append([d, s])
		pool.sort_custom(func(a, b): return a[0] < b[0])
		for i in mini(want, pool.size()): var s = pool[i][1]; used[s] = true; _send(s, pos, 9.0)

func _send(s, pos: Vector3, r: float) -> void:
	var b: SoldierBrain = s.brain
	b.goal = pos; b.goal_radius = r; b.pushing = false; b.hurry = true; b.slow = false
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
				if s.is_player or men[s].state == &"push" or s in t.men: continue
				var d: float = s.global_position.distance_to(t.pos)
				if d < bd: bd = d; best = s
			if best: t.men.append(best)
		for s in t.men: if s.brain: _send(s, t.pos, 6.0)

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
		if s.is_player or men[s].lane != over or men[s].state == &"push" or s.order.get("kind", &"auto") != &"auto": continue
		var d: float = s.global_position.distance_to(lane_info[under].get("rally", own_base_pos()))
		if d < bd: bd = d; best = s
	if best: move_to_lane(best, under)

func move_to_lane(s, l: int) -> void:
	s.lane = l; men[s].lane = l; men[s].state = &"gather"; men[s].since = AiField.now()
