class_name Briefing
extends Control
## The commander's table: map with arrows, goals as pictures, controls as keys. Opens when a match has loaded, and any time with F1. The fight waits.
signal closed
var _body: HBoxContainer
var _go: UiButton
var _note: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_STOP
	var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(c)
	var g := GlassPanel.make(&"deep", 36, 28); c.add_child(g)
	var v := VBoxContainer.new(); v.add_theme_constant_override(&"separation", 16); g.add_child(v)
	_body = HBoxContainer.new(); _body.add_theme_constant_override(&"separation", 34); v.add_child(_body)
	var row := HBoxContainer.new(); v.add_child(row)
	_note = UiKit.label("", 18, UiKit.DIM); _note.size_flags_horizontal = SIZE_EXPAND_FILL; _note.size_flags_vertical = SIZE_SHRINK_CENTER; row.add_child(_note)
	_go = UiButton.make("To the front", func() -> void: closed.emit(), &"box"); _go.custom_minimum_size = Vector2(240, 52); row.add_child(_go)
	visibility_changed.connect(func() -> void: if visible: _fill(); _go.grab_focus(); UiKit.fade_in(self))
	visible = false

func _draw() -> void: draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.015, 0.62))

func _fill() -> void:
	for c in _body.get_children(): _body.remove_child(c); c.queue_free()
	var side := Match.player_side; var foe := 1 - side; var k := func(a: StringName) -> String: return UiKit.key(a)
	_note.text = "Press %s to see this again." % k.call(&"help")
	# left: the plan
	var l := VBoxContainer.new(); l.add_theme_constant_override(&"separation", 12); _body.add_child(l); l.add_child(UiKit.title("Your orders", 42))
	var frame := Control.new(); frame.custom_minimum_size = Vector2(500, 500); l.add_child(frame); frame.draw.connect(func() -> void: frame.draw_rect(Rect2(0, 0, 500, 500), Color("e2d6b4")))
	var m := Minimap.new(); m.paper = true; m.position = Vector2(9, 9); m.size = Vector2(482, 482); m.mouse_filter = Control.MOUSE_FILTER_IGNORE; frame.add_child(m)
	# middle: how to win
	var w := VBoxContainer.new(); w.custom_minimum_size.x = 400; w.add_theme_constant_override(&"separation", 14); _body.add_child(w); w.add_child(SectionHead.make("Win the battle", 30))
	_goal(w, &"flag", null, "Take their flag", "Hold it for 12 seconds"); _goal(w, &"", UiKit.portrait(foe, &"rifleman"), "Or kill their commander", "He hides in the HQ")
	_goal(w, &"", UiKit.building(side, &"trucks"), "Hold the five points", "Trucks bring supply for men and buildings"); _goal(w, &"warning", null, "Shoot the red fuel tanks", "A few hits blow up an enemy truck")
	_goal(w, &"control", null, "Drop into any soldier", "Your Lt. holds the line while you fight"); _goal(w, &"smoke", null, "Use fog, smoke and night", "They hide both sides. Firing gives you away")
	# right: the keys
	var r := VBoxContainer.new(); r.custom_minimum_size.x = 420; r.add_theme_constant_override(&"separation", 6); _body.add_child(r)
	r.add_child(SectionHead.make("As commander", 30))
	_keys(r, ["Drag"], "Select men"); _keys(r, ["RMB"], "Push here, or move the selected"); _keys(r, ["Wheel"], "Zoom"); _keys(r, [k.call(&"drop_in")], "Become that soldier"); _keys(r, [k.call(&"hq_menu")], "HQ: lanes, men, upgrades"); _keys(r, [k.call(&"radio_yes"), k.call(&"radio_no")], "Answer the Lt.")
	r.add_child(SectionHead.make("As soldier", 38))
	_keys(r, [k.call(&"move_forward"), k.call(&"move_left"), k.call(&"move_back"), k.call(&"move_right")], "Move"); _keys(r, [Settings.bind_text(&"ads"), Settings.bind_text(&"fire")], "Aim, fire"); _keys(r, [k.call(&"sprint"), k.call(&"crouch"), k.call(&"jump")], "Sprint, crouch, climb")
	_keys(r, [k.call(&"reload"), k.call(&"primary"), k.call(&"sidearm")], "Reload, rifle, pistol"); _keys(r, [k.call(&"skill_1"), k.call(&"skill_2")], "Class gear, class power"); _keys(r, [k.call(&"drop_in")], "Back to command")

func _goal(p: Control, icon: StringName, pic: Texture2D, head: String, sub: String) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override(&"separation", 16); p.add_child(h)
	var b := Control.new(); b.custom_minimum_size = Vector2(76, 76); h.add_child(b)
	b.draw.connect(func() -> void:
		b.draw_rect(Rect2(0, 0, 76, 76), Color(.10, .105, .08)); UiKit.frame(b, Rect2(0, 0, 76, 76), UiKit.LINE_HI)
		if pic: UiKit.picture_fit(b, pic, Rect2(4, 4, 68, 68), Color(1.1, 1.1, 1.05))
		else: UiKit.draw_icon(b, icon, Vector2(38, 38), 46, UiKit.BRASS))
	var v := VBoxContainer.new(); v.size_flags_vertical = SIZE_SHRINK_CENTER; v.add_theme_constant_override(&"separation", -4); h.add_child(v); v.add_child(UiKit.label(head, 24, UiKit.CREAM, 600)); v.add_child(UiKit.label(sub, 18, UiKit.DIM))

func _keys(p: Control, keys: Array, what: String) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override(&"separation", 14); p.add_child(h)
	var a := HBoxContainer.new(); a.custom_minimum_size = Vector2(178, 38); a.add_theme_constant_override(&"separation", 5); a.alignment = BoxContainer.ALIGNMENT_END; h.add_child(a)
	for s: String in keys: a.add_child(KeyCap.make(s))
	h.add_child(UiKit.label(what, 20))
