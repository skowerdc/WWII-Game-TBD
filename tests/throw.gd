extends Node
## Measures where grenades end up compared with where they were aimed. Headless.
func _ready() -> void:
	Match.reset(0); var w := Node3D.new(); add_child(w); Match.world = w
	var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(300, 1, 300); c.shape = s; b.add_child(c); w.add_child(b); b.position.y = -.5
	for role in [&"rifleman", &"grenadier"]:
		var me := Soldier.create(0, role); w.add_child(me); me.brain.free(); me.brain = null
		for i in 20: await get_tree().physics_frame
		for d in [6.0, 12.0, 20.0, 28.0, 34.0]:
			me.cmd.aim = Vector3(0, 0.1, -d); await get_tree().physics_frame; await get_tree().physics_frame
			me.cooldown[0] = 0; me.use_skill(0); var g: Grenade = get_tree().get_nodes_in_group(&"grenades")[-1]; var last := Vector3.ZERO; var land := Vector3.ZERO
			while is_instance_valid(g):
				last = g.global_position
				if land == Vector3.ZERO and last.y < .15: land = last
				await get_tree().physics_frame
			print(role, " aimed ", d, " first touch ", snappedf(-land.z, .1), " went off at ", snappedf(-last.z, .1))
		me.free()
	get_tree().quit()
