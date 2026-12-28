extends SceneTree
## Writes the baked map data to /tmp/ui_map.json and /tmp/ui_heights.f32 for ui/art/make_map.py. Run again after the map changes.
func _init() -> void:
	var d: Resource = load("res://world/map_data.res")
	var f := FileAccess.open("/tmp/ui_heights.f32", FileAccess.WRITE); f.store_buffer(d.heights.to_byte_array()); f.close()
	var inst := {}
	for k: StringName in d.instances: inst[k] = Array(d.instances[k])
	var st := []
	for p: Vector2 in d.stream: st.append([p.x, p.y])
	f = FileAccess.open("/tmp/ui_map.json", FileAccess.WRITE); f.store_string(JSON.stringify({"inst": inst, "stream": st, "bridge": d.bridge})); f.close()
	quit()
