class_name Squad extends RefCounted
## One attacking group on one lane. Thinks for the group, the brains carry it out. Rules taken from the manuals of the time:
##  FM 7-10 (US rifle company, 1942 and 1944): scouts ahead, men well apart; part of the squad keeps the enemy down while the rest moves by short
##  rushes from cover to cover, then they swap; the automatic rifle supports from the flank and leaves last; grenades just before the assault.
##  "The German Squad in Combat" (1943 translation): everything is built around the machine gun, riflemen save their fire for short range and close in;
##  the gun changes position after it is engaged; lost ground is hit again at once.
enum { MARCH, FIX, ASSAULT, WITHDRAW }
const SEE := 105.0
const TURN := 5.0                    ## longest rush, seconds
var side := 0
var lane := 1
var state := MARCH
var since := 0.0                     ## when this state began
var men: Array = []
var obj := Vector3.INF
var foe := Vector3.INF               ## middle of the enemies we know of
var foes := 0
var flank := 1.0                     ## which side the assault team goes round
var strength := 0
var turn := 0                        ## half of the assault team that may rush now
var turn_t := 0.0
var stats := {"flanks": 0, "assaults": 0, "withdrawals": 0}
static var total := {"flanks": 0, "assaults": 0, "withdrawals": 0}
var _seen_t := -99.0
var anchor = null                    ## the player, when the squad fights alongside him

func _now() -> float: return AiField.now()
func _enter(s: int) -> void:
	if s == state: return
	state = s; since = _now(); turn_t = 0.0
	for m in men: if is_instance_valid(m) and m.brain: m.brain.new_task()
	if s == ASSAULT: total.assaults += 1
	elif s == WITHDRAW: total.withdrawals += 1

## Called once a second with the men who are pushing.
func plan(crew: Array, goal: Vector3, rally: Vector3, boldness: float) -> void:
	for m in men: if is_instance_valid(m) and m.brain and not m in crew: m.brain.leave_squad()
	men = crew.filter(func(m): return is_instance_valid(m) and m.alive and m.brain and not m.is_player and m.order.get("kind", &"auto") == &"auto")
	if not is_instance_valid(anchor) or not anchor.alive: anchor = null
	if men.is_empty() or goal == Vector3.INF: men = []; state = MARCH; strength = 0; return
	if goal != obj: obj = goal; strength = 0
	strength = maxi(strength, men.size()); var t := _now()
	var mid := Vector3.ZERO
	for m in men: mid += m.global_position
	mid /= men.size()
	_look(mid)
	if foes > 0: _seen_t = t
	var lost := t - _seen_t > 9.0
	match state:
		MARCH:
			if foes > 0 and foe.distance_to(mid) < 88.0:
				_pick_flank(mid)
				if anchor: var ax := foe - mid; flank = -signf(Vector3(-ax.z, 0, ax.x).dot(anchor.global_position - mid) + .01)      # he takes one side, we take the other
				_enter(FIX); total.flanks += 1
		FIX:
			var near := 0; var team := 0; var down := _pinned()
			for m in men: if m.brain.task == &"flank": team += 1; near += int(m.global_position.distance_to(foe) < 36.0)
			var odds := men.size() / maxf(1.0, foes)
			if lost: _enter(MARCH)
			elif anchor and t - since > 2.0 and anchor.global_position.distance_to(foe) < 34.0 and (anchor.velocity.length() > 2.5 or anchor.since_shot < 1.5): _enter(ASSAULT)     # he goes in, everybody goes in
			elif men.size() <= maxi(1, int(strength * .5)) and foes > men.size() and boldness < .9 and strength > 2: _enter(WITHDRAW)
			elif team > 0 and near * 2 >= team and t - since > 5.0 and (down > .3 or odds >= 1.2 or t - since > 22.0): _enter(ASSAULT)
			elif odds >= 3.0 and t - since > 6.0: _enter(ASSAULT)
			elif t - since > 45.0: flank = -flank; since = t; for m in men: m.brain.new_task()
		ASSAULT:
			if lost: _enter(MARCH)
			elif t - since > 17.0: _enter(FIX)
		WITHDRAW:
			if t - since > 15.0 or mid.distance_to(rally) < 15.0: _enter(MARCH); strength = men.size()
	_tasks(mid, rally)

func _look(mid: Vector3) -> void:
	var t := _now(); var near := []
	for e in AiField.men[1 - side]:
		var id: int = e.get_instance_id()
		if t - float(AiField.spotted.get(id, -99.0)) > 7.0: continue
		var p: Vector3 = AiField.seen_at.get(id, e.global_position); var d := p.distance_to(mid)
		if d < SEE or p.distance_to(obj) < 30.0: near.append([d, p])
	foes = near.size()
	if foes == 0: return
	near.sort_custom(func(a, b): return a[0] < b[0])
	var c := Vector3.ZERO; var n := 0                 # the closest group, not an average of two different ones
	for x in near: if x[1].distance_to(near[0][1]) < 24.0: c += x[1]; n += 1
	foe = c / n
func _pinned() -> float:
	var s := 0.0; var n := 0
	for e in AiField.men[1 - side]: if e.global_position.distance_to(foe) < 22.0: s += e.suppression; n += 1
	return s / n if n else 1.0

func side_point(mid: Vector3, k: float) -> Vector3:
	var ax := foe - mid; ax.y = 0.0; var a := ax.normalized(); return foe - a * 14.0 + Vector3(-a.z, 0, a.x) * k * 30.0
## The way round that is walkable and has fewer enemies on it.
func _pick_flank(mid: Vector3) -> void:
	var best := INF; var map: RID = men[0].get_world_3d().navigation_map
	for k in [-1.0, 1.0]:
		var p := side_point(mid, k); var q := NavigationServer3D.map_get_closest_point(map, p); var cost := q.distance_to(p) * 2.0 + randf() * 6.0 if NavigationServer3D.map_get_iteration_id(map) else randf()
		cost += AiField.count_near(1 - side, p, 28.0) * 9.0
		if cost < best: best = cost; flank = k

func _tasks(mid: Vector3, rally: Vector3) -> void:
	if state == MARCH: _march(); return
	var way := side_point(mid, flank) if state == FIX else foe
	var order := men.duplicate()                     # who stays with the gun: machine gunner, sniper, then the careful ones
	order.sort_custom(func(a, b): return _steady(a) > _steady(b))
	var n := order.size(); var base := 0 if n < 3 else clampi(roundi(n * (.5 if anchor else (.45 if side == 0 else .34))), 1, n - 1); var f := 0
	for i in n:
		var b: SoldierBrain = order[i].brain; b.squad = self
		if state == WITHDRAW: b.give(&"withdraw", rally, i % 2)
		elif i < base: b.give(&"base", foe, 0)
		else: b.give(&"assault" if state == ASSAULT else &"flank", way, f % 2); f += 1
func _steady(m) -> float: return {&"lmg": 4.0, &"sniper": 3.0, &"medic": 1.2, &"grenadier": 1.0}.get(m.role, 0.0) - m.brain.nerve

## Staggered column: a scout well ahead, the gun near the front, about six metres between men.
func _march() -> void:
	if anchor: _abreast(); return
	var l := men.duplicate(); var dir := -1.0 if side == 1 else 1.0
	var at := {}
	for m in l: at[m] = AiField.lane_at(lane, m.global_position) * dir if lane >= 0 else -m.global_position.distance_to(obj)
	l.sort_custom(func(a, b): return at[a] + (-9.0 if a.role in [&"medic", &"sniper"] else 0.0) + a.brain.nerve * 5.0 > at[b] + (-9.0 if b.role in [&"medic", &"sniper"] else 0.0) + b.brain.nerve * 5.0)
	var lead := 0.0                                   # the column waits for its middle man, so nobody walks into the enemy alone
	if not l.is_empty(): lead = float(at[l[l.size() / 2]]) + l.size() / 2 * 6.0
	for i in l.size():
		var b: SoldierBrain = l[i].brain; b.squad = self; b.task = &""
		b.lateral = (3.4 if i % 2 == 0 else -3.4) + (b.slot.x * 1.2)
		var gap: float = at[l[i]] - (lead + (14.0 if i == 0 and l.size() > 2 else 0.0) - i * 6.0)
		b.slow = l.size() > 1 and gap > 5.0 and l[i].global_position.distance_to(obj) > 30.0; b.hurry = gap < -9.0

## A loose line on both sides of the player, a little ahead of him, each on his own way to the objective.
func _abreast() -> void:
	var p: Vector3 = anchor.global_position; var to := (obj - p) * Vector3(1, 0, 1); var left := to.length(); var f := to.normalized() if left > 1.0 else Vector3.FORWARD; var r := Vector3(-f.z, 0, f.x)
	var l := men.duplicate(); l.sort_custom(func(a, b): return r.dot(a.global_position - p) < r.dot(b.global_position - p))
	for i in l.size():
		var b: SoldierBrain = l[i].brain; b.squad = self; b.task = &""
		var k := i - (l.size() - 1) * .5; k += .5 * signf(k + .01); var ahead := minf(left, 24.0 - absf(k) * 4.0)
		b.goal = p + r * k * 6.5 + f * ahead; b.goal_radius = 1.5; b.goal_lane = -1; b.slow = false; b.hurry = true
		if left < 16.0: b.goal = obj; b.goal_radius = 9.0

## Several times a second: hands the right to rush from one half of the assault team to the other.
func tick() -> void:
	if state == MARCH or men.is_empty(): return
	var t := _now(); var busy := false
	for m in men: if is_instance_valid(m) and m.alive and m.brain and m.brain.half == turn and m.brain.rushing(): busy = true; break
	if t > turn_t or (not busy and t > turn_t - TURN + 1.6): turn = 1 - turn; turn_t = t + TURN
func may_rush(b: SoldierBrain) -> bool: return state == ASSAULT or men.size() < 2 or b.half == turn or (anchor != null and anchor.since_shot < 2.0 and anchor.velocity.length() < 2.6)      # while the player fires, everybody else may move
