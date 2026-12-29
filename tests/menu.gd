extends Node
func _ready() -> void:
	Settings.v[&"fullscreen"] = false; var m = load("res://core/main.tscn").instantiate(); add_child(m); for i in 60: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("/tmp/menu_a.jpg", .92); m.menu._show(&"play"); for i in 20: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("/tmp/menu_b.jpg", .92); m.menu._show(&"settings"); m.menu._settings.show_page(3); for i in 20: await get_tree().process_frame
	get_tree().root.get_texture().get_image().save_jpg("/tmp/menu_c.jpg", .92); get_tree().quit()
