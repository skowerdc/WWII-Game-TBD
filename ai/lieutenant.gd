class_name Lieutenant extends RefCounted
## The Lt. on the radio. Speaks only for the player's side and only while the player is in a soldier.
## Silence always means no change. He never starts an attack the sliders did not ask for.
const GAP := 12.0
const REPEAT := 90.0
const ANSWER := 12.0
var d                                            ## SideDirector
var open := {}                                   ## {id, left, yes: Callable}
var _said := {}
var _last := -99.0
var _id := 0
var _check := 0.0
var _trucks: Array = []                          ## positions of trucks lost lately
var _alerts := {}
var goal := -9                                   ## what the player was told to take or hold: point id, -1 enemy HQ, -9 nothing yet
var _goal_t := -99.0
var _hold := false
var _offered := {}                              ## upgrade -> times suggested

func truck_lost(p: Vector3) -> void: _trucks.append([AiField.now(), p])

func answer(id: int, yes: bool) -> void:
	if open.is_empty() or open.id != id: return
	var f: Callable = open.yes; open = {}
	Events.radio_closed.emit(id)
	if yes: f.call()

func _say(key: String, text: String) -> bool:
	if not _free(key): return false
	Events.radio.emit(_cap(text)); return true
func _ask(key: String, text: String, yes: String, no: String, f: Callable) -> bool:
	if not open.is_empty() or not _free(key): return false
	_id += 1; open = {"id": _id, "left": ANSWER, "yes": f}
	Events.radio_question.emit(_id, _cap(text), yes, no); return true
func _free(key: String) -> bool:
	var t := AiField.now()
	if t - _last < GAP or t - float(_said.get(key, -999.0)) < REPEAT: return false
	_last = t; _said[key] = t; return true
func _the(id: int) -> String: return Defs.POINTS[id].name if id == 0 else "the " + String(Defs.POINTS[id].name).to_lower()
func _cap(t: String) -> String: return t.left(1).to_upper() + t.substr(1)
func _pick(a: Array) -> String: return a[randi() % a.size()]

func step(dt: float) -> void:
	_check -= dt
	if not open.is_empty():
		open.left -= dt
		if open.left <= 0.0 or not is_instance_valid(Match.player_soldier):
			var id: int = open.id; open = {}; Events.radio_closed.emit(id)
	if _check > 0.0: return
	_check = 1.5
	_alert()
	_command()
	if is_instance_valid(Match.player_soldier) and AiField.now() - _last >= GAP: _report()

## The Lt. passes on orders: one clear objective for the player, and men sent to do it with him.
func _command() -> void:
	var ps = Match.player_soldier; var now := AiField.now()
	if not is_instance_valid(ps) or not ps.alive: goal = -9; return
	var p: Vector3 = ps.global_position
	for id in d.threats:                              # something of ours nearby is about to fall
		if id < 0 or id == goal or d.threats[id] < 2 or Defs.POINTS[id].pos.distance_to(p) > 130.0 or now - _goal_t < 25.0: continue
		if AiField.count_near(d.side, Defs.POINTS[id].pos, 40.0) >= d.threats[id]: continue
		_order(id, true, _pick(["New orders. They're hitting %s. Get back there and hold it.", "Change of plan. %s is about to fall, cover it now."]) % _the(id)); return
	if goal >= 0 and d._point(goal).owner_side == d.side and not d.threats.has(goal):
		var done := goal; goal = -9; _goal_t = now
		Events.radio.emit(_cap(_pick(["%s is ours. Good work. Stand by for orders.", "%s is secured. Catch your breath, more to come."]) % _the(done))); return
	if goal != -9 and now - _goal_t < 200.0: return
	if now - _goal_t < 9.0: return
	var id: int = d._choose(p, Vector3.ZERO); if id == goal: _goal_t = now; return
	_order(id, false, _pick(["Orders from HQ: take %s. I'm sending men with you.", "You're moving on %s. A squad goes with you, stay low.", "Next one is %s. Lead on, they'll cover you."]) % ("their HQ" if id == -1 else _the(id)))
func _order(id: int, hold: bool, text: String) -> void:
	goal = id; _hold = hold; _goal_t = AiField.now(); _last = _goal_t; Events.radio.emit(_cap(text)); d.push(d.objective_pos(id), [], 5, true)
func joined(id: int, n: int) -> void:
	if n > 1 and id != goal: goal = id; _goal_t = AiField.now(); _say("with%d" % id, _pick(["%d men with you. Moving on %s.", "%d rifles on your flanks. We go for %s."]) % [n, d.objective_name(id)])

## Map pings for both views.
func _alert() -> void:
	for id in d.threats:
		if AiField.now() - float(_alerts.get(id, -99.0)) < 45.0: continue
		if id == -1 or d.threats[id] >= 2:
			_alerts[id] = AiField.now()
			Events.alert.emit("HQ under attack" if id == -1 else "%s under attack" % Defs.POINTS[id].name, d.own_base_pos() if id == -1 else Defs.POINTS[id].pos)

func _report() -> void:
	var st = d.st; var t: Dictionary = d.threats; var now := AiField.now()
	if t.has(-1):
		if t[-1] >= 3 and _ask("hq", _pick(["They're in our yard, a whole squad. Pull everyone back?", "HQ is taking fire and we're thin here. Call the lanes back?"]), "Pull back", "Hold the lanes", _all_home): return
		if _say("hq_near", _pick(["Enemy near HQ. I'm sending who I have.", "They found the HQ. I've got men on it."])): return
	# a lane under pressure, with help available elsewhere
	for id in t:
		if id < 0 or t[id] < 3: continue
		var l: int = Defs.POINTS[id].lane; var ours := AiField.count_near(d.side, Defs.POINTS[id].pos, 40.0)
		if ours >= t[id]: continue
		var from := _spare_lane(l)
		if from >= 0 and _ask("press%d" % id, _pick(["%s is getting hit hard. Shift two men over from the %s?", "They're leaning on %s. Take two from the %s?"]) % [_the(id), Defs.LANE_NAME[from]], "Shift them", "Stay put", _shift.bind(from, l)): return
		if _say("weak%d" % id, _pick(["%s won't hold long like this.", "We're outnumbered at %s."]) % _the(id)): return
	_trucks = _trucks.filter(func(x): return now - x[0] < 40.0)
	if not _trucks.is_empty():
		var p: Vector3 = _trucks[-1][1]
		if _ask("truck", "Lost a supply truck near %s. Put two men on that road?" % _place(p), "Guard it", "Leave it", _guard.bind(p)): _trucks.clear(); return
	var medics := 0
	for s in d.men: if s.role == &"medic": medics += 1
	if medics == 0 and d.men.size() >= 5 and st.mix[&"medic"] < 0.6 and _ask("medic", _pick(["We've got no medic left. Train more of them?", "Nobody's patching up the wounded. More medics?"]), "More medics", "No", func(): Match.issue(d.side, &"set_mix", {"role": &"medic", "value": st.mix[&"medic"] + 0.25})): return
	if st.upgrade_target == &"" and now - float(_said.get("upgrade", -999.0)) > 180.0:
		var can := Defs.UPGRADES.keys().filter(func(u): return not u in st.upgrades and st.tech_pool >= Defs.UPGRADES[u].cost)
		can.sort_custom(func(x, y): return _offered.get(x, 0) < _offered.get(y, 0))
		if not can.is_empty():
			var u: StringName = can[0]
			if _ask("upgrade", "We can pay for %s now. Go ahead?" % String(Defs.UPGRADES[u].name).to_lower(), "Buy it", "Not yet", func(): Match.issue(d.side, &"choose_upgrade", {"id": u})): _offered[u] = _offered.get(u, 0) + 1; return
	for l in 3:
		var i: Dictionary = d.lane_info[l]
		if i.get("waiting", 0) >= 4 and i.get("push_n", 0) == 0 and i.get("obj_id", -2) >= 0 and st.stance < 0.6:
			if _ask("wait%d" % l, _pick(["I've got %d men waiting on the %s road. Move on %s?", "%d men sitting idle, %s side. Send them to %s?"]) % [i.waiting, Defs.LANE_NAME[l], _the(i.obj_id)], "Send them", "Hold", func(): d.lane_info[l].force = true): return

func _spare_lane(l: int) -> int:
	var best := -1; var most := 2
	for o in 3:
		if o == l or d.threats.has(d.lane_info[o].get("rally_id", -9)): continue
		if d.lane_info[o].get("crew", 0) > most: most = d.lane_info[o].crew; best = o
	return best
func _shift(from: int, to: int) -> void:
	var part: float = minf(0.12, d.st.lanes[from])
	Match.issue(d.side, &"set_lane", {"lane": from, "value": d.st.lanes[from] - part}); Match.issue(d.side, &"set_lane", {"lane": to, "value": d.st.lanes[to] + part})
	var n := 0
	for s in d.men.keys():
		if n < 2 and not s.is_player and d.men[s].lane == from and d.men[s].state == &"gather": d.move_to_lane(s, to); n += 1
func _guard(p: Vector3) -> void: d.tasks.append({"pos": p, "until": AiField.now() + 150.0, "men": []})
func _all_home() -> void:
	for s in d.men: d.men[s].state = &"gather"; d.men[s].since = AiField.now()
	d.tasks.append({"pos": d.own_base_pos(), "until": AiField.now() + 60.0, "men": d.men.keys()})
func _place(p: Vector3) -> String:
	var best := "HQ"; var bd := p.distance_to(d.own_base_pos())
	for q in Defs.POINTS: if p.distance_to(q.pos) < bd: bd = p.distance_to(q.pos); best = _the(q.id)
	return best
