class_name Briefing
extends Control
## Goals and controls on one card. Opens when a match has loaded, and any time with F1. The fight waits while it is up.
signal closed
var _col: HBoxContainer
var _go: UiButton
var _head: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_STOP
	var c := CenterContainer.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(c)
	var g := GlassPanel.make(&"deep", 44, 34); g.custom_minimum_size = Vector2(1240, 0); c.add_child(g)
	var v := VBoxContainer.new(); v.add_theme_constant_override(&"separation", 14); g.add_child(v)
	_head = UiKit.title("Your orders", 44); v.add_child(_head)
	_col = HBoxContainer.new(); _col.add_theme_constant_override(&"separation", 48); v.add_child(_col)
	var gap := Control.new(); gap.custom_minimum_size.y = 6; v.add_child(gap)
	var row := HBoxContainer.new(); v.add_child(row)
	var note := UiKit.label("", 18, UiKit.DIM); note.name = "Note"; note.size_flags_horizontal = SIZE_EXPAND_FILL; note.size_flags_vertical = SIZE_SHRINK_CENTER; row.add_child(note)
	_go = UiButton.make("To the front", func() -> void: closed.emit(), &"box"); _go.custom_minimum_size = Vector2(220, 52); row.add_child(_go)
	visibility_changed.connect(func() -> void: if visible: _fill(); _go.grab_focus(); UiKit.fade_in(self))
	visible = false

func _draw() -> void: draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.025, 0.015, 0.60))

func _fill() -> void:
	for c in _col.get_children(): _col.remove_child(c); c.queue_free()
	var k := func(a: StringName) -> String: return UiKit.key(a)
	var foe := "German" if Match.player_side == 0 else "American"
	(find_child("Note", true, false) as Label).text = "Press %s to see this card again." % k.call(&"help")
	var a := _column("Win the battle", 1.15)
	for s in ["Take the flag in the %s base and hold it for 12 seconds, or kill their commander inside the HQ." % foe, "Hold the five points. Each one sends supply trucks home, and supply pays for men and buildings.",
		"After 30 minutes, the side with more points wins.", "The base and your men run themselves. You set priorities, or drop into any soldier and fight.", "When you are in a soldier, your Lt. holds the line and asks you things by radio.", "Fog and night hide men on both sides. Firing or standing near a fire gives you away."]: _say(a, s)
	var b := _column("From above")
	for r in [["Drag or click", "Select soldiers"], ["Right click", "Move or attack"], [k.call(&"cmd_attack") + ", then click", "Attack move"], [k.call(&"cmd_hold") + " / " + k.call(&"cmd_auto"), "Hold / back to automatic"], ["Screen edge, wheel", "Move and zoom the view"], [k.call(&"drop_in"), "Take control of a soldier"]]: _key(b, r[0], r[1])
	b.add_child(SectionHead.make("Both views", 34)); for r in [[k.call(&"hq_menu"), "Field HQ: lanes, men, upgrades"], [k.call(&"radio_yes") + " / " + k.call(&"radio_no"), "Answer the Lt. yes or no"], [k.call(&"pause"), "Pause and settings"]]: _key(b, r[0], r[1])
	var d := _column("As a soldier")
	for r in [[" ".join([k.call(&"move_forward"), k.call(&"move_left"), k.call(&"move_back"), k.call(&"move_right")]), "Move"], [k.call(&"sprint") + " / " + k.call(&"crouch"), "Sprint / crouch"], [k.call(&"jump"), "Jump or climb over"], [Settings.bind_text(&"ads"), "Aim"], [Settings.bind_text(&"fire"), "Fire"], [k.call(&"reload"), "Reload"], [k.call(&"primary") + " / " + k.call(&"sidearm"), "Rifle / pistol"], [k.call(&"skill_1") + " / " + k.call(&"skill_2"), "Class gear / class power"], [k.call(&"shoulder"), "Swap shoulder"], [k.call(&"drop_in"), "Back to command"]]: _key(d, r[0], r[1])

func _column(title: String, ratio := 1.0) -> VBoxContainer:
	var v := VBoxContainer.new(); v.size_flags_horizontal = SIZE_EXPAND_FILL; v.size_flags_stretch_ratio = ratio; v.add_theme_constant_override(&"separation", 7); v.add_child(SectionHead.make(title, 34)); _col.add_child(v)
	return v
func _say(p: Control, s: String) -> void:
	var l := UiKit.label(s, 20); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 340; p.add_child(l)
func _key(p: Control, key: String, what: String) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override(&"separation", 12); p.add_child(h)
	var a := UiKit.label(key, 20, UiKit.BRASS, 600); a.custom_minimum_size.x = 142; h.add_child(a); h.add_child(UiKit.label(what, 20))
