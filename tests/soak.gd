extends Node
## Long match with all visuals active but not drawn. The "player" jumps between soldiers and shoots at what they see.
func _ready() -> void:
	Settings.v[&"fullscreen"] = false; Settings.v[&"quality"] = 1
	var m = load("res://core/main.tscn").instantiate(); add_child(m); await get_tree().process_frame
	await m.start(0, 1); RenderingServer.render_loop_enabled = false
	Match.issue(0, &"choose_upgrade", {"id": &"rifles"}); var t := 0; var kills := 0; var worst := 0.0
	Events.soldier_died.connect(func(_s, k, _z): if k and k == Match.player_soldier: kills += 1)
	var st := {"foe": 0, "hits": 0, "ps": 0, "dead": 0, "shots": 0}
	Events.soldier_hit.connect(func(s, a, _z, _n): if a and a == Match.player_soldier: st.hits += 1)
	Events.soldier_died.connect(func(s, k, _z): if s == Match.player_soldier or s.is_player: st.dead += 1)
	Events.possessed.connect(func(s): st.ps += 1; if not s.fired.is_connected(st.get("cb", func(): pass)): s.fired.connect(func(): if s.is_player: st.shots += 1))
	Events.match_over.connect(func(w, r): print("OVER winner ", w, " ", r))
	while Match.running and t < 60 * 60 * 26:
		var t0 := Time.get_ticks_usec(); await get_tree().physics_frame; t += 1
		if t > 600 and Time.get_ticks_usec() - t0 > 60000: print("HITCH %.0f ms at %.1f s %s" % [(Time.get_ticks_usec() - t0) / 1000.0, t / 60.0, Weather.kind])
		if t > 600: worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
		var me = Match.player_soldier
		if me == null and t % 300 == 0:
			var l := Match.living(0); l.shuffle(); if l: l.sort_custom(func(a, b): return a.global_position.length() < b.global_position.length()); Match.issue(0, &"possess", {"unit": l[0]})
		elif is_instance_valid(me) and me.alive:
			var foe = null; var best := 90.0
			if t % 6 == 0:
				for e in Match.living(1): var d: float = e.global_position.distance_to(me.global_position); if d < best and me.can_see(e.chest_pos()): best = d; foe = e
				Input.action_release(&"fire")
				if foe:
					st.foe += 1
					var d: Vector3 = (foe.chest_pos() - m.pc.cam.global_position).normalized(); m.pc.yaw = atan2(-d.x, -d.z); m.pc.pitch = asin(d.y); Input.action_press(&"ads"); if t % 24 == 0: Input.action_press(&"fire")
				else:
					Input.action_release(&"ads"); var g: Vector3 = Defs.BASE_POS[1] * .4 - me.global_position; m.pc.yaw = atan2(-g.x, -g.z); Input.action_press(&"move_forward")
			if t % 900 == 0: Match.issue(0, &"release")
		if t % (60 * 120) == 0: print("%d min men %d/%d points %d/%d supply %d/%d kills %d/%d player %d upg %s nodes %d orphans %d worst %.1fms" % [t / 3600, Match.living(0).size(), Match.living(1).size(), Match.points_held(0), Match.points_held(1), Match.sides[0].supply, Match.sides[1].supply, Match.sides[0].kills, Match.sides[1].kills, kills, Match.sides[0].upgrades, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), worst]); worst = 0.0; print(st); if Match.sides[0].upgrade_target == &"" or Match.has_upgrade(0, Match.sides[0].upgrade_target): Match.issue(0, &"choose_upgrade", {"id": Defs.UPGRADES.keys().filter(func(u): return not Match.has_upgrade(0, u)).front()})
	get_tree().quit()
