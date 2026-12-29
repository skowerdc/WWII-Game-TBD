class_name EnemyCommander extends Node
## The other general. Sees points and rough enemy numbers, and turns the same sliders a player has, through Match.issue.
const KINDS := {
	&"aggressor": {"stance": 0.68, "rush": 0.30, "focus": 0.55, "troops": 0.72, "defense": 0.08, "tech": 0.20,
		"mix": {&"rifleman": 0.9, &"lmg": 0.35, &"grenadier": 0.45, &"medic": 0.3, &"sniper": 0.05}, "ups": [&"rifles", &"drill", &"vests", &"trucks", &"optics", &"fortify"]},
	&"defender": {"stance": 0.50, "rush": 0.42, "focus": 0.25, "troops": 0.62, "defense": 0.18, "tech": 0.2,
		"mix": {&"rifleman": 0.7, &"lmg": 0.6, &"grenadier": 0.3, &"medic": 0.35, &"sniper": 0.3}, "ups": [&"trucks", &"vests", &"optics", &"rifles", &"drill", &"fortify"]},
	&"opportunist": {"stance": 0.55, "rush": 0.38, "focus": 0.45, "troops": 0.62, "defense": 0.12, "tech": 0.26,
		"mix": {&"rifleman": 0.8, &"lmg": 0.4, &"grenadier": 0.4, &"medic": 0.35, &"sniper": 0.15}, "ups": [&"trucks", &"rifles", &"vests", &"drill", &"optics", &"fortify"]},
}
var side := 1
var kind: StringName = &"opportunist"
var _left := 1.0
var _focus := 1
var _focus_left := 0.0

## One per director; calling it twice is harmless.
static func attach(director: Node) -> EnemyCommander:
	for c in director.get_children(): if c is EnemyCommander: return c
	var e := EnemyCommander.new(); e.setup(director.side); director.add_child(e)
	return e
func setup(p_side: int) -> void:
	side = p_side; kind = KINDS.keys()[randi() % KINDS.size()]; name = "EnemyCommander"

func _physics_process(dt: float) -> void:
	if not Match.running: return
	_left -= dt; _focus_left -= dt
	if _left <= 0.0: _left = randf_range(9.0, 14.0) * [1.3, 1.0, .6, .4][clampi(Match.difficulty, 0, 3)]; _decide()

func _do(cmd: StringName, a: Dictionary) -> void: Match.issue(side, cmd, a)

func _decide() -> void:
	var k: Dictionary = KINDS[kind]; var me = Match.sides[side]; var foe := 1 - side
	var t := 1.0 - Match.time_left / Defs.MATCH_TIME
	var mine := Match.living(side).size(); var held := Match.points_held(side); var theirs := Match.points_held(foe)
	# how hard to push: temper, clock, and how the fight looks
	var s: float = k.stance + k.rush * t + (held - theirs) * 0.05 + clampf((mine - Match.living(foe).size()) * 0.015, -0.12, 0.15)
	if mine < 5: s -= 0.08
	if side != Match.player_side: s += [-.06, 0.0, .07, .12][clampi(Match.difficulty, 0, 3)]
	if t < 0.13: s = maxf(s, 0.62)                    # everybody races for the flags first
	if t > 0.75 and held < theirs: s = maxf(s, 0.85)
	if t < 0.33 and held >= 4: s = 0.44               # dig in on the won ground; no HQ rush in the first ten minutes
	_do(&"set_stance", {"value": clampf(s, 0.12, 1.0)})
	_lanes(k)
	# priorities
	var home := AiField.count_near(foe, Defs.BASE_POS[side], 80.0)
	_do(&"set_priority", {"key": &"defense", "value": k.defense + (0.25 if home > 0 else 0.0)})
	_do(&"set_priority", {"key": &"troops", "value": k.troops + (0.25 if mine < 6 else 0.0)})
	_do(&"set_priority", {"key": &"tech", "value": k.tech * (0.4 if mine < 6 else 1.0)})
	# mix answers what is seen on the field
	var foe_n := {}
	for r in Defs.ROLES: foe_n[r] = 0
	for e in Match.living(foe): foe_n[e.role] += 1
	for r in Defs.ROLES:
		var v: float = k.mix[r]
		if r == &"grenadier": v += foe_n[&"lmg"] * 0.06
		elif r == &"sniper": v += foe_n[&"sniper"] * 0.04
		elif r == &"lmg" and theirs > held: v -= 0.05
		_do(&"set_mix", {"role": r, "value": v})
	if me.upgrade_target == &"":
		for u in k.ups: if not u in me.upgrades: _do(&"choose_upgrade", {"id": u}); break

func _lanes(k: Dictionary) -> void:
	var foe := 1 - side; var want := [0.0, 0.0, 0.0]
	for p in Defs.POINTS:
		var cp = null
		for q in Match.points: if q.id == p.id: cp = q
		if cp == null: continue
		var there := AiField.count_near(foe, p.pos, 45.0)
		if cp.owner_side != side: want[p.lane] += 0.5 + p.income / 120.0 + (0.0 if there > 3 else 0.25)
		elif there > 0: want[p.lane] += 0.5 + there * 0.1
	if _focus_left <= 0.0:                            # pick the lane to lean on for a while
		_focus_left = randf_range(70.0, 150.0)
		var w := want.map(func(x): return x + randf() * 0.2)      # no built-in liking for lane 0
		_focus = randi() % 3 if randf() < 0.3 else w.find(w.max())
	for l in 3: _do(&"set_lane", {"lane": l, "value": clampf(0.25 + want[l] * 0.3 + (k.focus if l == _focus else 0.0), 0.05, 1.0)})
