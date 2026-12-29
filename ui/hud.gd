class_name Hud
extends CanvasLayer
## Owns every in-game screen. Set command_view before adding this to the tree, or call bind_command(view) later.
## Then call show_mode(&"command" | &"soldier" | &"menu").
signal restart                 ## end screen: same match again
signal quit_to_menu            ## pause or end screen: back to the main menu
var command_view: CommandView = null
var mode: StringName = &"menu"
var root: Control
var sidebar: Sidebar
var soldier_hud: SoldierHud
var points: PointBar
var units: UnitPanel
var radio: RadioPanel
var hq: HqMenu
var pause: PauseMenu
var end: EndScreen
var _alert: Label
var _alert_left := 0.0
var _hint: Label
var _hint_left := 0.0
var brief: Briefing
var _top := TextureRect.new()  ## soft dark band that keeps the top text readable over a bright sky
var _air: Label                ## clock and weather
var _fps: Label
var _fps_wait := 0.0
var _blocking := false
var _layout_size := Vector2.ZERO

func _ready() -> void:
	layer = 5; process_mode = Node.PROCESS_MODE_ALWAYS
	UiKit.setup_settings()
	root = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.theme = UiKit.theme()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; add_child(root)
	var tg := GradientTexture2D.new(); tg.width = 4; tg.height = 64; tg.fill_from = Vector2(0, 0); tg.fill_to = Vector2(0, 1); tg.gradient = Gradient.new(); tg.gradient.set_color(0, Color(.02, .02, .015, .62)); tg.gradient.set_color(1, Color(.02, .02, .015, 0))
	_top.texture = tg; _top.stretch_mode = TextureRect.STRETCH_SCALE; _top.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _top.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(_top)
	soldier_hud = SoldierHud.new(); root.add_child(soldier_hud)
	sidebar = Sidebar.new(); root.add_child(sidebar)
	points = PointBar.new(); root.add_child(points)
	units = UnitPanel.new(); root.add_child(units)
	_alert = _line(20, UiKit.CREAM); _hint = _line(18, UiKit.CREAM)
	radio = RadioPanel.new(); root.add_child(radio)
	hq = HqMenu.new(); hq.radio = radio; root.add_child(hq); hq.opened.connect(func(_on: bool) -> void: _update_block())
	end = EndScreen.new(); root.add_child(end)
	pause = PauseMenu.new(); root.add_child(pause)
	brief = Briefing.new(); root.add_child(brief); brief.closed.connect(show_brief.bind(false))
	_fps = UiKit.label("", 16, UiKit.DIM); _fps.position = Vector2(8, 4); root.add_child(_fps)
	_air = _line(17, UiKit.DIM); _air.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pause.resumed.connect(set_paused.bind(false)); pause.menu_pressed.connect(_to_menu)
	end.menu_pressed.connect(_to_menu); end.again_pressed.connect(func() -> void: end.visible = false; _update_block(); restart.emit())
	root.move_child(radio, hq.get_index())
	Events.alert.connect(func(t: String, _p: Vector3) -> void: alert(t))
	Events.point_captured.connect(func(id: int, side: int) -> void: alert(("We took the %s" if side == Match.player_side else "Enemy took the %s") % Defs.POINTS[id].name))
	Events.truck_destroyed.connect(func(side: int, _p: Vector3) -> void: if side == Match.player_side: alert("Supply truck lost"))
	Events.upgrade_done.connect(func(side: int, id: StringName) -> void: if side == Match.player_side: alert("%s ready" % Defs.UPGRADES[id].name))
	Events.match_over.connect(_on_over)
	Events.match_started.connect(func() -> void: end.visible = false; radio.clear(); soldier_hud.clear())
	Events.view_changed.connect(show_mode)
	Events.released.connect(func(s: Object) -> void: if is_instance_valid(s) and not s.alive: hint("Killed in action", 1.8))
	root.resized.connect(_layout)
	if command_view: bind_command(command_view)
	_layout(); show_mode(mode)

func _line(fs: int, c: Color) -> Label:
	var l := UiKit.label("", fs, c); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override(&"font", UiKit.font(600)); l.add_theme_constant_override(&"outline_size", 5); l.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.6)); root.add_child(l)
	return l

func _layout() -> void:
	var s := root.size; var cmd := mode == &"command"; var w := s.x - (Sidebar.WIDTH if cmd else 0.0)
	UiKit.fit(root); points.position = Vector2((w - points.size.x) * 0.5, 8)
	radio.position = Vector2(24, 24)
	units.position = Vector2(24, s.y - units.size.y - 24)
	_top.position = Vector2.ZERO; _top.size = Vector2(s.x, 170)
	_air.position = points.position + Vector2(points.size.x + 18, 14)
	_alert.position = Vector2(w * 0.5 - 350, 72 if cmd else 152); _alert.size = Vector2(700, 32)
	_hint.position = Vector2(w * 0.5 - 350, s.y - 176); _hint.size = Vector2(700, 32)

## Connects the command view: minimap, selection panel and the free part of the screen.
func bind_command(cv: CommandView) -> void:
	if units.cv == cv: return
	cv.pushed.connect(func(t: String) -> void: hint(t, 2.6))
	command_view = cv; cv.sidebar_px = Sidebar.WIDTH; cv.minimap = sidebar.minimap
	sidebar.minimap.picked.connect(cv.from_minimap); units.bind(cv)

func show_mode(m: StringName) -> void:
	mode = m
	if m == &"menu": hq.close(); radio.clear(); end.visible = false; pause.visible = false; brief.visible = false; get_tree().paused = false
	sidebar.visible = m == &"command"; units.visible = m == &"command"; soldier_hud.visible = m == &"soldier"
	hq.dim = 0.7 if m == &"command" else 0.45
	points.backing = 0.5 if m == &"command" else 0.0; points.queue_redraw()
	points.visible = m != &"menu"; radio.process_mode = Node.PROCESS_MODE_DISABLED if m == &"menu" else Node.PROCESS_MODE_PAUSABLE
	if m == &"soldier": soldier_hud.clear()
	if m == &"menu": _alert.text = ""; _hint.text = ""
	_layout(); _update_block()
	if m == &"command": UiKit.fade_in(sidebar)
	elif m == &"soldier": UiKit.fade_in(soldier_hud)

func alert(t: String) -> void: _alert.text = t; _alert_left = 3.5; UiKit.sfx(&"radio")
## Short tip near the bottom of the screen, for example "Press Space to climb".
func hint(t: String, time := 2.0) -> void: _hint.text = t; _hint_left = time

func is_blocking() -> bool: return hq.is_open or pause.visible or end.visible or brief.visible

func _update_block() -> void:
	var b := is_blocking()
	soldier_hud.ui_open = b
	if b != _blocking: _blocking = b; Events.ui_blocking.emit(b)
	if DisplayServer.get_name() == "headless": return
	if mode == &"soldier" and not b: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func show_brief(on: bool) -> void:
	if mode == &"menu" or end.visible or pause.visible: return
	brief.visible = on; get_tree().paused = on; _update_block()
func set_paused(on: bool) -> void:
	if mode == &"menu" or end.visible: return
	pause.visible = on; get_tree().paused = on; _update_block()

func _to_menu() -> void:
	get_tree().paused = false; show_mode(&"menu"); quit_to_menu.emit()

func _on_over(winner: int, reason: String) -> void:
	hq.close(); radio.clear(); end.show_result(winner, reason); _update_block()

func _input(e: InputEvent) -> void:
	if mode == &"menu" or pause.visible or end.visible: return
	if e.is_action_pressed(&"help") or brief.visible and e.is_action_pressed(&"pause"): show_brief(not brief.visible); get_viewport().set_input_as_handled()
	elif brief.visible: return
	elif e.is_action_pressed(&"hq_menu"): hq.toggle(); get_viewport().set_input_as_handled()
	elif hq.is_open and (e.is_action_pressed(&"pause") or e.is_action_pressed(&"ui_cancel")): hq.close(); get_viewport().set_input_as_handled()

func _unhandled_input(e: InputEvent) -> void:
	if mode == &"menu" or end.visible or not e.is_action_pressed(&"pause"): return
	# in command view the first Escape clears the selection
	if not pause.visible and mode == &"command" and command_view and (command_view.armed or not command_view.selected.is_empty()): return
	if pause.visible and pause.settings.visible: return
	set_paused(not pause.visible); get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	if _alert_left > 0.0: _alert_left -= dt; _alert.modulate.a = clampf(_alert_left * 2.0, 0, 1); _alert.visible = _alert_left > 0.0
	if _hint_left > 0.0: _hint_left -= dt; _hint.modulate.a = clampf(_hint_left * 4.0, 0, 1); _hint.visible = _hint_left > 0.0
	_air.visible = points.visible and Match.running and not hq.is_open; _top.visible = mode == &"soldier"; _air.text = "%s   %s" % [Weather.clock(), Weather.label()]
	_fps_wait -= dt
	if _fps_wait <= 0.0: _fps_wait = 0.5; _fps.visible = Settings.g(&"show_fps"); _fps.text = "%d fps" % Engine.get_frames_per_second()
