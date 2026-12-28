class_name PauseMenu
extends Control
## Stops the fight. Resume, settings, main menu, quit.
signal resumed
signal menu_pressed
var settings: SettingsPanel
var _box: Control
var _first: UiButton

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_STOP
	var c := MarginContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); c.add_theme_constant_override(&"margin_left", 120); add_child(c); _box = c
	var v := VBoxContainer.new(); v.size_flags_horizontal = SIZE_SHRINK_BEGIN; v.size_flags_vertical = SIZE_SHRINK_CENTER; v.add_theme_constant_override(&"separation", 0); c.add_child(v)
	v.add_child(UiKit.title("Paused", 56)); var gap := SectionHead.make("", 40); v.add_child(gap)
	_first = _add(v, "Resume", func() -> void: resumed.emit())
	_add(v, "Settings", func() -> void: _box.visible = false; settings.visible = true)
	_add(v, "Main menu", func() -> void: menu_pressed.emit())
	_add(v, "Quit game", func() -> void: get_tree().quit())
	settings = SettingsPanel.new(); settings.visible = false; add_child(settings)
	settings.closed.connect(func() -> void: settings.visible = false; _box.visible = true; _first.grab_focus())
	visibility_changed.connect(func() -> void: if visible: settings.visible = false; _box.visible = true; _first.grab_focus(); UiKit.fade_in(self))
	visible = false

func _add(p: Control, s: String, cb: Callable) -> UiButton:
	var b := UiButton.make(s, cb, &"menu"); b.custom_minimum_size.x = 320; p.add_child(b)
	return b

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.015, 0.55)); UiKit.gradient(self, Rect2(0, 0, size.x * 0.6, size.y), 0.85, SIDE_LEFT)
