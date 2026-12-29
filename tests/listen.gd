extends Node
## Records what a player hears: 20 s of quiet march, then a fight around him. Run with --write-movie /tmp/listen.avi
func _ready() -> void:
	Settings.v[&"fullscreen"] = false; Settings.v[&"quality"] = 0; Settings.v[&"vol_music"] = .6; Settings.v[&"resolution"] = .4
	var m = load("res://core/main.tscn").instantiate(); add_child(m); for i in 90: await get_tree().process_frame
	await m.start(0, 1); var d = Match.director[0]; var me = Match.living(0)[0]
	for s in Match.living(0): if s.role == &"rifleman": me = s
	Match.issue(0, &"possess", {"unit": me}); for i in 240: await get_tree().physics_frame
	var c := Vector3(-60, 0, 60); var map = Match.world.get_node("Map"); me.hp = 9999; me.max_hp = 9999; me.global_position = Vector3(c.x, map.height_at(c.x, c.z) + .1, c.z)
	for k in 14: var s := Soldier.create(k % 2, [&"rifleman", &"lmg", &"rifleman", &"grenadier", &"medic", &"rifleman", &"lmg"][k / 2]); var p := c + Vector3(-12 + k * 2, 0, 6 if k % 2 == 0 else -48); p.y = map.height_at(p.x, p.z) + .1; s.position = p; Match.world.add_child(s); s.brain.goal = c + Vector3(0, 0, -20); s.brain.pushing = true
	for i in 60 * 34: await get_tree().physics_frame
	print("heat ", Sfx.heat, " fight ", Sfx._fight); get_tree().quit()
