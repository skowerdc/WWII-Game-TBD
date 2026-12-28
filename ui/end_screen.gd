class_name EndScreen
extends Control
## Result and numbers after a match.
signal again_pressed
signal menu_pressed
var _title: Label
var _why: Label
var _grid: Control
var _again: UiButton
var _winner := -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_STOP
	var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(c)
	var box := GlassPanel.make(&"deep", 56, 40); c.add_child(box)
	var v := VBoxContainer.new(); v.add_theme_constant_override(&"separation", 16); box.add_child(v)
	_title = UiKit.title("", 72); v.add_child(_title)
	_why = UiKit.label("", 20, UiKit.DIM); v.add_child(_why)
	_grid = Control.new(); _grid.custom_minimum_size = Vector2(640, 272); _grid.draw.connect(_draw_grid); v.add_child(_grid)
	var h := HBoxContainer.new(); h.add_theme_constant_override(&"separation", 16); v.add_child(h)
	_again = UiButton.make("Play again", func() -> void: again_pressed.emit()); var m := UiButton.make("Main menu", func() -> void: menu_pressed.emit())
	for b: UiButton in [_again, m]: b.custom_minimum_size.y = 48; b.fs = 20; b.size_flags_horizontal = SIZE_EXPAND_FILL; h.add_child(b)
	visible = false

func show_result(winner: int, reason: String) -> void:
	_winner = winner
	_title.text = "Draw" if winner < 0 else ("Victory" if winner == Match.player_side else "Defeat")
	_title.add_theme_color_override(&"font_color", UiKit.BAD if winner == 1 - Match.player_side else UiKit.CREAM)
	_why.text = reason; visible = true; _grid.queue_redraw(); _again.grab_focus(); UiKit.fade_in(self)

func _draw_grid() -> void:
	if Match.sides.size() < 2: return
	var me := Match.player_side; var a: Match.SideState = Match.sides[me]; var b: Match.SideState = Match.sides[1 - me]; var w := _grid.size.x; var xs := [w - 176.0, w - 8.0]
	for i in 2: var s := me if i == 0 else 1 - me; UiKit.caps(_grid, ["United States", "Germany"][s], xs[i], 12, UiKit.side_color(s), 2)
	var rows := [["Enemies killed", a.kills, b.kills], ["Men lost", a.losses, b.losses], ["Points held", Match.points_held(me), Match.points_held(1 - me)], ["Buildings", a.upgrades.size(), b.upgrades.size()]]
	for i in rows.size():
		var y := 56.0 + i * 44; UiKit.hline(_grid, 0, y - 22, w); UiKit.text(_grid, rows[i][0], 0, y, 20, UiKit.CREAM)
		UiKit.number(_grid, str(rows[i][1]), xs[0], y, 24, UiKit.CREAM, 2); UiKit.number(_grid, str(rows[i][2]), xs[1], y, 24, UiKit.DIM, 2)
	UiKit.hline(_grid, 0, 210, w); UiKit.text(_grid, "Match time", 0, 232, 20, UiKit.CREAM); UiKit.number(_grid, UiKit.clock(Defs.MATCH_TIME - Match.time_left), xs[0], 232, 24, UiKit.CREAM, 2); UiKit.hline(_grid, 0, 254, w)

func _draw() -> void: draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.015, 0.55))
