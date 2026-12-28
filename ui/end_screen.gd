class_name EndScreen
extends Control
## Result and numbers after a match.
signal again_pressed
signal menu_pressed
var _title: Label
var _why: Label
var _grid: Control
var _again: Button
var _winner := -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_STOP
	var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(c)
	var box := MetalPanel.make(&"metal", 56, 44); c.add_child(box)
	var v := VBoxContainer.new(); v.add_theme_constant_override(&"separation", 14); box.add_child(v)
	_title = UiKit.label("", 64); _title.add_theme_font_override(&"font", UiKit.title_font()); _title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(_title)
	_why = UiKit.label("", 26, UiKit.CREAM); _why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(_why)
	_grid = Control.new(); _grid.custom_minimum_size = Vector2(720, 300); _grid.draw.connect(_draw_grid); v.add_child(_grid)
	var h := HBoxContainer.new(); h.add_theme_constant_override(&"separation", 14); v.add_child(h)
	_again = UiKit.button("Play again", &"auto", func() -> void: again_pressed.emit()); var m := UiKit.button("Main menu", &"home", func() -> void: menu_pressed.emit())
	for b: Button in [_again, m]: b.custom_minimum_size.y = 62; b.size_flags_horizontal = SIZE_EXPAND_FILL; b.add_theme_font_size_override(&"font_size", 26); h.add_child(b)
	visible = false

func show_result(winner: int, reason: String) -> void:
	_winner = winner
	_title.text = "Draw" if winner < 0 else ("Victory" if winner == Match.player_side else "Defeat")
	_title.add_theme_color_override(&"font_color", UiKit.CREAM if winner < 0 else (UiKit.AMBER if winner == Match.player_side else UiKit.BAD))
	_why.text = reason; visible = true; _grid.queue_redraw(); _again.grab_focus()

func _draw_grid() -> void:
	if Match.sides.size() < 2: return
	var me := Match.player_side; var a: Match.SideState = Match.sides[me]; var b: Match.SideState = Match.sides[1 - me]; var w := _grid.size.x
	UiKit.inset(_grid, Rect2(Vector2.ZERO, _grid.size))
	for i in 2:
		var s := me if i == 0 else 1 - me; var x := w * (0.6 if i == 0 else 0.84)
		UiKit.text(_grid, ["US", "Germany"][s], x, 32, 26, UiKit.side_color(s), 1, true)
	var rows := [["Enemies killed", a.kills, b.kills], ["Men lost", a.losses, b.losses], ["Points held", Match.points_held(me), Match.points_held(1 - me)], ["Upgrades", a.upgrades.size(), b.upgrades.size()]]
	for i in rows.size():
		var y := 80.0 + i * 44
		_grid.draw_rect(Rect2(14, y - 22, w - 28, 42), Color(1, 1, 1, 0.045 if i % 2 == 0 else 0.0))
		UiKit.text(_grid, rows[i][0], 32, y, 24, UiKit.CREAM); UiKit.text(_grid, str(rows[i][1]), w * 0.6, y, 28, UiKit.AMBER, 1, true); UiKit.text(_grid, str(rows[i][2]), w * 0.84, y, 28, UiKit.DIM, 1, true)
	UiKit.text(_grid, "Match time", 32, 262, 24, UiKit.CREAM); UiKit.text(_grid, UiKit.clock(Defs.MATCH_TIME - Match.time_left), w * 0.6, 262, 28, UiKit.AMBER, 1, true)

func _draw() -> void: draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.015, 0.62))
