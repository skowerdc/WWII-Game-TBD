extends Node
## Drives the UI with fake input and checks what reaches Match. Prints PASS or FAIL lines, exit code 1 on failure.
class Man extends CharacterBody3D:
	var side := 0
	var role: StringName = &"rifleman"
	var hp := 100.0
	var max_hp := 100.0
	var alive := true
	var is_player := false
	var lane := 1
	var weapon: StringName = &"m1_garand"
	var ammo := 8
	var reserve := 80
	var ads_amount := 0.0
	var order := {"kind": &"auto", "pos": Vector3.ZERO, "target": null}
	var aim_point := Vector3.FORWARD
	func skill_ready(_i: int) -> bool: return true
	func set_player(on: bool) -> void: is_player = on
class Director:
	var got := []
	func radio_answer(id: int, yes: bool) -> void: got.append([id, yes])
var bad := 0
var cv: CommandView
var hud: Hud
var men: Array = []
func check(n: String, ok: bool) -> void:
	print("PASS " if ok else "FAIL ", n)
	if not ok: bad += 1
func frames(n: int) -> void: for i in n: await get_tree().process_frame
func mouse(b: int, at: Vector2, down: bool, extra := {}) -> void:
	var e := InputEventMouseButton.new(); e.button_index = b as MouseButton; e.position = at; e.global_position = at; e.pressed = down
	for k in extra: e.set(k, extra[k])
	get_viewport().push_input(e)
func move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new(); e.position = at; e.global_position = at; get_viewport().push_input(e)
func key(k: int, down := true, ctrl := false) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k as Key; e.keycode = k as Key; e.pressed = down; e.ctrl_pressed = ctrl; get_viewport().push_input(e)
func tap(k: int, ctrl := false) -> void: key(k, true, ctrl); key(k, false, ctrl)
func click(at: Vector2, b := MOUSE_BUTTON_LEFT, extra := {}) -> void: mouse(b, at, true, extra); mouse(b, at, false, extra)
func man(side: int, role: StringName, x: float, z: float) -> Man:
	var m := Man.new(); m.side = side; m.role = role; add_child(m); m.global_position = Vector3(x, 0, z); Match.soldiers.append(m); return m
func _ready() -> void:
	get_window().size = Vector2i(1600, 900)
	Match.reset(0); Match.world = Node3D.new(); add_child(Match.world)
	var floor_body := StaticBody3D.new(); var c := CollisionShape3D.new(); c.shape = WorldBoundaryShape3D.new(); floor_body.add_child(c); add_child(floor_body)
	var dir := Director.new(); Match.director[0] = dir
	hud = Hud.new(); add_child(hud); cv = CommandView.new(); add_child(cv); hud.bind_command(cv)
	men = [man(0, &"rifleman", -6, 4), man(0, &"rifleman", -2, 4), man(0, &"medic", 2, 4)]
	var foe := man(1, &"sniper", 3, -8)
	cv.focus_on(Vector3.ZERO, true); cv.set_active(true); hud.show_mode(&"command"); await frames(5); await get_tree().physics_frame
	var a := cv.screen_pos(men[0]) - Vector2(40, 40); var b := cv.screen_pos(men[2]) + Vector2(40, 40)
	mouse(1, a, true); move(b); mouse(1, b, false); check("box select", cv.selected.size() == 3)
	click(cv.screen_pos(men[0])); check("click select", cv.selected == [men[0]])
	click(cv.screen_pos(men[2]), 1, {"shift_pressed": true}); check("shift add", cv.selected.size() == 2)
	click(cv.screen_pos(men[1]), 1, {"double_click": true}); check("double click role", cv.selected.size() == 2 and not men[2] in cv.selected)
	tap(KEY_1, true); click(Vector2(100, 600)); check("click empty clears", cv.selected.is_empty()); tap(KEY_1); check("group recall", cv.selected.size() == 2)
	var g := cv.camera.unproject_position(Vector3(8, 0, 2)); click(g, 2)
	check("right click moves", men[0].order.kind == &"move" and men[0].order.pos.distance_to(Vector3(8, 0, 2)) < 4.0 and men[0].order.pos != men[1].order.pos)
	click(cv.screen_pos(foe), 2); check("right click enemy attacks", men[0].order.kind == &"attack_move" and men[0].order.target == foe)
	tap(KEY_A); check("tap A arms", cv.armed); click(g); check("attack move", men[1].order.kind == &"attack_move" and men[1].order.target == null and not cv.armed)
	tap(KEY_H); check("hold", men[0].order.kind == &"hold"); tap(KEY_G); check("back to lane", men[0].order.kind == &"auto")
	var mm := hud.sidebar.minimap; var at := mm.get_global_transform_with_canvas() * mm.to_map(Vector3(100, 0, -100)); click(at); await frames(90)
	check("minimap click moves camera", cv._goal.distance_to(Vector3(100, 0, -100)) < 6.0); check("camera arrived", cv._focus.distance_to(cv._goal) < 2.0)
	cv.focus_on(Vector3(999, 0, 999)); check("clamped to map", cv._goal.x < 250.0); cv.focus_on(Vector3.ZERO, true)
	for i in 30: mouse(MOUSE_BUTTON_WHEEL_UP, Vector2(600, 450), true)
	check("zoom limit", is_equal_approx(cv._dist_goal, CommandView.ZOOM_NEAR))
	var sl: FineSlider = hud.sidebar._banks[1]._rows[&"stance"]; var gr := sl._track(); var t := sl.get_global_transform_with_canvas()
	click(t * Vector2(gr.position.x + 1, gr.get_center().y)); check("sidebar stance slider", Match.sides[0].stance < 0.02)
	Events.radio_question.emit(7, "Test?", "Yes", "No"); await frames(5); tap(KEY_Y); check("radio yes", dir.got == [[7, true]])
	Events.radio_question.emit(8, "Test?", "Yes", "No"); await frames(3); tap(KEY_N); check("radio no", dir.got.size() == 2 and dir.got[1] == [8, false])
	tap(KEY_ESCAPE); check("escape clears selection first", cv.selected.is_empty() and not hud.pause.visible)
	var block := []; Events.ui_blocking.connect(func(o: bool) -> void: block.append(o))
	cv.focus_on(Vector3(-6, 0, 4), true); cv.select([men[2]]); tap(KEY_F); check("F takes control", Match.player_soldier == men[2] and men[2].is_player)
	cv.set_active(false); hud.show_mode(&"soldier"); await frames(3); tap(KEY_TAB); check("tab opens HQ", hud.hq.is_open and block == [true]); await frames(20)
	var f := get_viewport().gui_get_focus_owner(); check("HQ has focus", f == hud.hq._presets[1])
	var act := InputEventAction.new(); act.action = &"ui_accept"; act.pressed = true; get_viewport().push_input(act); act = act.duplicate(); act.pressed = false; get_viewport().push_input(act)
	check("preset by pad", is_equal_approx(Match.sides[0].stance, 0.55))
	hud.hq._banks[1]._rows[0].grab_focus(); var l0: float = Match.sides[0].lanes[0]; act = InputEventAction.new(); act.action = &"ui_right"; act.pressed = true; get_viewport().push_input(act)
	check("slider by pad", Match.sides[0].lanes[0] > l0)
	hud.hq._picker._pick(&"optics"); check("upgrade pick", Match.sides[0].upgrade_target == &"optics")
	tap(KEY_TAB); check("tab closes HQ", not hud.hq.is_open and block == [true, false])
	tap(KEY_ESCAPE); check("escape pauses", hud.pause.visible and get_tree().paused); tap(KEY_ESCAPE); check("escape resumes", not hud.pause.visible and not get_tree().paused)
	var sp := hud.pause.settings; hud.set_paused(true); sp.visible = true; sp.show_page(2); sp._start_wait(&"reload"); tap(KEY_Q)
	check("rebind", Settings.binds[&"reload"] == KEY_Q and "both" in sp._warn.text); Settings.reset_binds(); sp._show_keys(); check("reset keys", Settings.binds[&"reload"] == KEY_R and sp._warn.text == ""); hud.set_paused(false)
	men[2].alive = false; Match.running = true; Match.finish(1, "Time ran out"); check("end screen", hud.end.visible and hud.end._title.text == "Defeat")
	print("UI TEST ", "OK" if bad == 0 else "FAILED %d" % bad); get_tree().quit(1 if bad else 0)
