extends Node
## Health comes back slowly to 40 percent and no further. Headless.
func _ready() -> void:
	Match.reset(0); var w := Node3D.new(); add_child(w); Match.world = w
	var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(50, 1, 50); c.shape = s; b.add_child(c); w.add_child(b); b.position.y = -.5
	var me := Soldier.create(0, &"rifleman"); w.add_child(me); me.brain.free(); me.brain = null; me.take_damage(80, &"torso", Vector3.ZERO, null)
	for t in 5:
		for i in 60 * 4: await get_tree().physics_frame
		print("after ", (t + 1) * 4, " s: ", snappedf(me.hp, .1))
	get_tree().quit()
