extends Node
## Match state. Every player or AI decision goes through issue(), so a network layer can carry it later for 1v1.
class SideState:
	var id := 0
	var is_ai := true
	var supply := Defs.START_SUPPLY
	var priorities := {&"troops": 0.6, &"defense": 0.2, &"tech": 0.2}
	var mix := {&"rifleman": 0.8, &"lmg": 0.4, &"grenadier": 0.35, &"medic": 0.3, &"sniper": 0.15}
	var lanes: Array[float] = [0.33, 0.34, 0.33]
	var stance := 0.55            ## 0 = hold the line, 1 = all-out attack
	var upgrades: Array[StringName] = []
	var upgrade_target: StringName = &""
	var upgrade_progress := 0.0   ## 0..1
	var produce_left := Defs.PRODUCE_TIME
	var next_role: StringName = &"rifleman"
	var tech_pool := 0.0          ## supply saved toward the upgrade
	var defense_level := 0        ## 0..3, sandbags, nests, wire
	var defense_pool := 0.0
	var kills := 0
	var losses := 0
	var commander = null          ## Commander node (has hp, alive)
	var base = null               ## Base node
var sides: Array = []
var soldiers: Array = []          ## living Soldier nodes, both sides
var trucks: Array = []
var points: Array = []            ## CapturePoint nodes: id, owner_side (-1 none), progress (-1 US .. 1 DE)
var world: Node3D = null          ## Node that holds spawned things
var player_side := Defs.US
var player_soldier = null         ## possessed Soldier or null
var director := [null, null]      ## SideDirector per side
var time_left := Defs.MATCH_TIME
var running := false
var winner := -1
var difficulty := 1               ## 0 easy, 1 normal, 2 hard
func reset(side := Defs.US) -> void:
	sides = [SideState.new(), SideState.new()]
	for i in 2: sides[i].id = i; sides[i].is_ai = i != side
	soldiers.clear(); trucks.clear(); points.clear()
	player_side = side; player_soldier = null; director = [null, null]
	time_left = Defs.MATCH_TIME; running = false; winner = -1
func enemy(side: int) -> int: return 1 - side
func living(side: int) -> Array: return soldiers.filter(func(s): return is_instance_valid(s) and s.alive and s.side == side)
func points_held(side: int) -> int:
	var n := 0
	for p in points: if p.owner_side == side: n += 1
	return n
func has_upgrade(side: int, id: StringName) -> bool: return id in sides[side].upgrades
## Commands: set_priority{key,value} set_mix{role,value} set_lane{lane,value} set_stance{value}
## choose_upgrade{id} order{units,kind,pos,target} radio_answer{id,yes} possess{unit} release{}
## push{pos,units}: take a place together. Without units the nearest free men go.
## order kinds: &"move" &"attack_move" &"hold" &"auto" (auto returns the unit to its lane)
func issue(side: int, cmd: StringName, a: Dictionary = {}) -> void:
	if side < 0 or side > 1 or sides.is_empty(): return
	var s: SideState = sides[side]
	match cmd:
		&"set_priority": if s.priorities.has(a.key): s.priorities[a.key] = clampf(a.value, 0, 1)
		&"set_mix": if s.mix.has(a.role): s.mix[a.role] = clampf(a.value, 0, 1)
		&"set_lane": s.lanes[clampi(a.lane, 0, 2)] = clampf(a.value, 0, 1)
		&"set_stance": s.stance = clampf(a.value, 0, 1)
		&"choose_upgrade": if Defs.UPGRADES.has(a.id) and not a.id in s.upgrades: s.upgrade_target = a.id
		&"order":
			for u in a.units:
				if is_instance_valid(u) and u.alive and u.side == side and not u.is_player:
					u.order = {"kind": a.kind, "pos": a.get("pos", Vector3.ZERO), "target": a.get("target", null)}
		&"push": if director[side]: director[side].push(a.pos, a.get("units", []), a.get("want", 7))
		&"radio_answer": if director[side]: director[side].radio_answer(a.id, a.yes)
		&"possess":
			var u = a.unit
			if is_instance_valid(u) and u.alive and u.side == side:
				if player_soldier and is_instance_valid(player_soldier): player_soldier.set_player(false)
				player_soldier = u; u.set_player(true); Events.possessed.emit(u)
		&"release":
			var u = player_soldier; player_soldier = null
			if is_instance_valid(u) and u.alive: u.set_player(false)
			Events.released.emit(u)
func finish(win: int, reason: String) -> void:
	if not running: return
	running = false; winner = win; Events.match_over.emit(win, reason)
func _physics_process(dt: float) -> void:
	if not running: return
	time_left -= dt
	if time_left <= 0.0:
		var a := points_held(0); var b := points_held(1)
		if a == b: a = sides[0].kills; b = sides[1].kills
		finish(-1 if a == b else (0 if a > b else 1), "Time ran out")
