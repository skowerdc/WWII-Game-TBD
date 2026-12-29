extends Node
## Settings screen picture: /tmp/set.jpg
func _ready() -> void:
	Settings.v[&"fullscreen"] = false
	var m = load("res://core/main.tscn").instantiate(); add_child(m); for i in 10: await get_tree().process_frame
	m.menu._show(&"settings"); for i in 25: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("/tmp/set.jpg", .92); get_tree().quit()
