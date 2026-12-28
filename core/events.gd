extends Node
## Global signal bus. Presentation listens; simulation emits.
signal soldier_spawned(s)
signal soldier_died(s, killer, zone: StringName)
signal soldier_hit(s, attacker, zone: StringName, amount: float)
signal possessed(s)                 ## player took control
signal released(s)                  ## player left (s may be dead)
signal point_captured(point_id: int, side: int)
signal supply_delivered(side: int, amount: float)
signal truck_destroyed(side: int, pos: Vector3)
signal upgrade_done(side: int, id: StringName)
signal radio(text: String)                       ## Lt. says something, no answer needed
signal radio_question(id: int, text: String, yes: String, no: String)   ## Lt. asks; answer with Match.issue(side, "radio_answer")
signal radio_closed(id: int)
signal alert(text: String, pos: Vector3)
signal match_started
signal match_over(winner: int, reason: String)
signal view_changed(mode: StringName)            ## &"command", &"soldier", &"menu"
signal ui_blocking(open: bool)                   ## HQ menu or pause is open: soldier input is off, the fight goes on
