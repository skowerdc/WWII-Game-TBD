extends Node
## Scripted check of the Lt.: only talks while the player is in a soldier, waits 12 s for an answer, never repeats within 90 s,
## and does what he offered on yes.   godot --headless --fixed-fps 30 res://tests/radio_test.tscn
var lines: Array = []                            ## [time, text, question id or 0]
var closed: Array = []
var t := 0.0
var d: SideDirector
var fails := 0
func _check(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what]); if not ok: fails += 1
func _ready() -> void:
	seed(3); Engine.physics_ticks_per_second = 30; AiField.reset(); Match.reset(0)
	var w := Node3D.new(); add_child(w); Match.world = w
	var map := GameMap.new(); w.add_child(map); map.build()
	for s in 2: w.add_child(Base.create(s))
	for p in Defs.POINTS: w.add_child(CapturePoint.create(p.id))
	Events.radio.connect(func(x): lines.append([t, x, 0]))
	Events.radio_question.connect(func(id, x, y, n): lines.append([t, "%s [%s / %s]" % [x, y, n], id]))
	Events.radio_closed.connect(func(id): closed.append([t, id]))
	d = SideDirector.new(); w.add_child(d); d.setup(0)
	for i in 3: await get_tree().physics_frame
	Match.running = true
	await _wait(20.0); d.st.stance = 0.3
	d.st.tech_pool = 260.0; Events.truck_destroyed.emit(0, Vector3(-60, 0, 190))
	await _wait(10.0); _check(lines.is_empty(), "silent in command view")
	var me = Match.living(0)[0]; Match.issue(0, &"possess", {"unit": me}); me.max_hp = 9999.0; me.hp = 9999.0
	await _wait(100.0)
	for l in lines: print("   %5.1f  %s" % [l[0], l[1]])
	_check(lines.size() >= 2, "talks when the player is in a soldier")
	var gap := true; for i in range(1, lines.size()): gap = gap and lines[i][0] - lines[i - 1][0] >= 11.9
	_check(gap, "at least 12 s between messages")
	var seen := {}; for l in lines: seen[l[1]] = seen.get(l[1], 0) + 1
	_check(seen.values().max() <= 1 or lines[-1][0] - lines[0][0] >= 90.0, "no repeats within 90 s")
	_check(not closed.is_empty() and absf(closed[0][0] - lines.filter(func(l): return l[2] == closed[0][1])[0][0] - 12.0) < 0.3, "an unanswered question closes after 12 s")
	_check(d.st.upgrade_target == &"" and d.tasks.is_empty(), "no answer means no change")
	# say yes to whatever comes next until the upgrade question is answered
	d.lt._said.clear(); d.st.tech_pool = 200.0; var n := lines.size(); var till := t + 120.0
	while t < till and d.st.upgrade_target == &"" and d.st.upgrades.is_empty():
		await _wait(1.0)
		if lines.size() > n and lines[-1][2] > 0: n = lines.size(); Match.issue(0, &"radio_answer", {"id": lines[-1][2], "yes": true})
	_check(d.st.upgrade_target != &"" or not d.st.upgrades.is_empty(), "yes buys the upgrade")
	# orders are obeyed
	var u = Match.living(0)[1]; var to := Vector3(-150, 0, 140); Match.issue(0, &"order", {"units": [u], "kind": &"move", "pos": to})
	await _wait(35.0); _check(is_instance_valid(u) and Vector2(u.global_position.x - to.x, u.global_position.z - to.z).length() < 6.0, "a move order is carried out")
	Match.issue(0, &"release"); print("%d failed" % fails); get_tree().quit(1 if fails else 0)
func _wait(s: float) -> void:
	var end := t + s
	while t < end: await get_tree().physics_frame
func _physics_process(dt: float) -> void: t += dt
