class_name PauseMenu
extends Control
## Stops the fight. Resume, settings, main menu, quit.
signal resumed
signal menu_pressed
var settings: SettingsPanel
var _box: MetalPanel
var _first: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_STOP
	var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(c)
	_box = MetalPanel.make(&"metal", 48, 40); c.add_child(_box)
	var v := VBoxContainer.new(); v.add_theme_constant_override(&"separation", 12); _box.add_child(v)
	var t := UiKit.label("Paused", 40); t.add_theme_font_override(&"font", UiKit.title_font()); t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(t)
	_first = _add(v, "Resume", &"flag", func() -> void: resumed.emit())
	_add(v, "Settings", &"tech", func() -> void: _box.visible = false; settings.visible = true)
	_add(v, "Main menu", &"home", func() -> void: menu_pressed.emit())
	_add(v, "Quit game", &"", func() -> void: get_tree().quit())
	settings = SettingsPanel.new(); settings.visible = false; add_child(settings)
	settings.closed.connect(func() -> void: settings.visible = false; _box.visible = true; _first.grab_focus())
	visibility_changed.connect(func() -> void: if visible: settings.visible = false; _box.visible = true; _first.grab_focus())
	visible = false

func _add(p: Control, s: String, ic: StringName, cb: Callable) -> Button:
	var b := UiKit.button(s, ic, cb); b.custom_minimum_size = Vector2(340, 60); b.add_theme_font_size_override(&"font_size", 26); p.add_child(b)
	return b

func _draw() -> void: draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.015, 0.6))
