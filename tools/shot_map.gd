extends Node3D
## Renders the map from given cameras. xvfb-run -a godot --path . --rendering-method gl_compatibility --windowed --resolution 960x540 res://tools/shot_map.tscn -- OUTDIR quality name=x,y,z,tx,ty,tz,fov ...
## y and ty are above ground. "cmd:x,z,dist" gives the command camera, "eye:lane,t" the view along a lane at fraction t.
func _ready() -> void:
	RenderingServer.render_loop_enabled = false   # drawn frames are slow in software; switched on per shot
	var a := OS.get_cmdline_user_args(); Settings.v[&"quality"] = int(a[1])
	var t0 := Time.get_ticks_msec(); var map := GameMap.new(); add_child(map); map.build(); print("build ms ", Time.get_ticks_msec() - t0)
	var cam := Camera3D.new(); cam.far = 900.0; add_child(cam); cam.make_current()
	if "props" in a:      # line up single props in the US base, 6 m apart: props name name ...
		var k := 0
		for id in a.slice(a.find("props") + 1):
			var o: Node3D = (load("res://assets/props/%s.glb" % id) as PackedScene).instantiate(); add_child(o); var x := -210.0 + (k % 7) * 8.0; var z := 172.0 + (k / 7) * 10.0; k += 1
			o.position = Vector3(x, map.height_at(x, z), z); o.rotation.y = 2.5
		a = a.slice(0, a.find("props"))
	for s in a.slice(2):
		var n := s.get_slice("=", 0); var d := s.get_slice("=", 1)
		if d.begins_with("cmd:"):
			var p := d.substr(4).split_floats(","); var t := Vector3(p[0], map.height_at(p[0], p[1]), p[1]); cam.fov = 24.0
			cam.look_at_from_position(t + Vector3(0, sin(deg_to_rad(50)), cos(deg_to_rad(50))) * p[2], t)
		elif d.begins_with("flag:"):     # flag:point,owner(-1 0 1),distance
			var p := d.substr(5).split(","); var cp := CapturePoint.create(int(p[0])); cp.owner_side = int(p[1]); cp.progress = [0.0, -1.0, 1.0][cp.owner_side + 1]; add_child(cp); cp.set_physics_process(false)
			for i in 300: cp._show()
			cam.fov = 55.0; cam.look_at_from_position(cp.position + Vector3(-0.5, 1.7, 1) * Vector3(float(p[2]), 1, float(p[2])), cp.position + Vector3(0, 3.6, 0))
		elif d.begins_with("bld:"):      # bld:name,index,side f b l r i,distance  looks at one building from close by
			var p := d.substr(4).split(","); var arr: PackedFloat32Array = map.data.instances[StringName(p[0])]; var j := int(p[1]) * 5; var o := Vector3(arr[j], arr[j + 1], arr[j + 2]); var bs := Basis(Vector3.UP, arr[j + 3])
			var dir: Vector3 = {"f": Vector3(0.35, 0, -1), "b": Vector3(-0.35, 0, 1), "l": Vector3(-1, 0, -0.35), "r": Vector3(1, 0, 0.35), "i": Vector3(-1, 0, 0.35)}[p[2]]; cam.fov = 70.0; var e := o + bs * dir * float(p[3]); var inside := p[2] == "i"
			cam.look_at_from_position(Vector3(e.x, (o.y if inside else map.height_at(e.x, e.z)) + 1.75, e.z), o + (bs * Vector3(2, 1.2, -0.5) if inside else Vector3(0, 2.6, 0)))
		elif d.begins_with("eye:"):
			var p := d.substr(4).split_floats(","); var l: Array = (Defs.LANES + Defs.CROSS)[int(p[0])]; var i := int(p[1]); var f := p[1] - i; var o: Vector3 = l[i].lerp(l[i + 1], f); var to: Vector3 = o + (l[i + 1] - l[i]).normalized() * 20.0
			var side: Vector3 = (l[i + 1] - l[i]).normalized().cross(Vector3.UP) * -0.6; o += side; cam.fov = 70.0
			cam.look_at_from_position(Vector3(o.x, map.height_at(o.x, o.z) + 1.75, o.z), Vector3(to.x, map.height_at(o.x, o.z) + 1.4, to.z))
		else:
			var p := d.split_floats(","); cam.fov = p[6]; cam.look_at_from_position(Vector3(p[0], map.height_at(p[0], p[2]) + p[1], p[2]), Vector3(p[3], map.height_at(p[3], p[5]) + p[4], p[5]))
		RenderingServer.render_loop_enabled = true
		for i in 2: await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		var im := get_viewport().get_texture().get_image(); im.save_jpg("%s/%s.jpg" % [a[0], n], 0.9)
		print("%s draws %d tris %dk objects %d" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
	get_tree().quit()
