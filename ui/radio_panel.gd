class_name RadioPanel
extends Control
## The Lt. on the radio: typewriter text, and yes or no questions with a countdown.
const ANSWER_TIME := 12.0
const CPS := 46.0
var last_text := "All quiet, sir."
var question := -1             ## id of the open question, -1 if none
var _queue: Array = []         ## [id or -1, text, yes, no]
var _cur: Array = []
var _shown := 0.0
var _hold := 0.0
var _left := 0.0
var _slide := 0.0
var _text: Label
var _yes: Button
var _no: Button
var _row: HBoxContainer
var _chirp := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(470, 112); size = custom_minimum_size; mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_text = UiKit.label("", 21); _text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _text.position = Vector2(104, 38); _text.size = Vector2(346, 62)
	_text.add_theme_constant_override(&"line_spacing", -4); _text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING; add_child(_text)
	_row = HBoxContainer.new(); _row.position = Vector2(104, 98); _row.size = Vector2(346, 42); add_child(_row)
	_yes = UiKit.button("", &"", answer.bind(true)); _no = UiKit.button("", &"", answer.bind(false))
	for b: Button in [_yes, _no]: b.size_flags_horizontal = SIZE_EXPAND_FILL; b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size.y = 42; b.clip_text = true; _row.add_child(b)
	Events.radio.connect(func(t: String) -> void: say(t))
	Events.radio_question.connect(ask); Events.radio_closed.connect(close)
	visible = false

func say(t: String) -> void:
	if _queue.size() > 3: _queue.pop_front()
	_queue.append([-1, t, "", ""])

func ask(id: int, t: String, yes: String, no: String) -> void: _queue.push_front([id, t, yes, no]); if question < 0: _cur = []

func close(id: int) -> void:
	_queue = _queue.filter(func(q: Array) -> bool: return q[0] != id)
	if question == id: question = -1; _cur = []; _row.visible = false

func answer(yes: bool) -> void:
	if question < 0: return
	var id := question
	question = -1; _row.visible = false; _hold = 0.5
	UiKit.sfx(&"radio_yes" if yes else &"radio_no")
	Match.issue(Match.player_side, &"radio_answer", {"id": id, "yes": yes})

func _input(e: InputEvent) -> void:
	if question < 0 or not is_visible_in_tree() or e.is_echo(): return
	if e.is_action_pressed(&"radio_yes"): answer(true); get_viewport().set_input_as_handled()
	elif e.is_action_pressed(&"radio_no"): answer(false); get_viewport().set_input_as_handled()

func clear() -> void: _queue.clear(); _cur = []; question = -1; _slide = 0.0; visible = false

func _next() -> void:
	_cur = _queue.pop_front(); _shown = 0.0; last_text = _cur[1]; _text.text = _cur[1]; _text.visible_characters = 0
	question = _cur[0]; _hold = 3.0 + _cur[1].length() * 0.03; _left = ANSWER_TIME
	_row.visible = question >= 0
	if question >= 0:
		_yes.text = "%s  %s" % [Settings.bind_text(&"radio_yes"), _cur[2]]; _no.text = "%s  %s" % [Settings.bind_text(&"radio_no"), _cur[3]]
	UiKit.sfx(&"radio")

func _process(dt: float) -> void:
	if _cur.is_empty():
		if not _queue.is_empty(): _next()
		else:
			_slide = move_toward(_slide, 0.0, dt * 5.0); modulate.a = _slide; visible = _slide > 0.0
			return
	visible = true; _slide = move_toward(_slide, 1.0, dt * 6.0); modulate.a = _slide
	var h := 162.0 if question >= 0 else 112.0
	if size.y != h: size.y = h
	if _shown < _cur[1].length(): _shown += dt * CPS; _text.visible_characters = int(_shown)
	elif question >= 0:
		_left -= dt
		if _left <= 0.0: answer(false)
	else:
		_hold -= dt
		if _hold <= 0.0 or (_hold < 2.0 and not _queue.is_empty()): _cur = []
	_chirp += dt
	queue_redraw()

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	UiKit.metal(self, r, true, false); draw_style_box(UiKit.box("frame_thin", 16), r)
	var scr := Rect2(14, 14, 78, 84); UiKit.inset(self, scr)
	var talk: bool = not _cur.is_empty() and _shown < _cur[1].length()
	UiKit.draw_icon(self, &"men", Vector2(53, 44), 44, UiKit.CREAM)
	for i in 9:
		var a := 3.0 + (absf(sin(_chirp * 17.0 + i * 1.9)) * 13.0 if talk else 0.0)
		draw_rect(Rect2(20 + i * 7.4, 82 - a * 0.5, 4, a), UiKit.AMBER)
	UiKit.text(self, "Lt. Commander", 104, 25, 19, UiKit.AMBER, 0, true); UiKit.lamp(self, Vector2(r.size.x - 26, 25), "green" if talk else "off", 15)
	if question >= 0:
		draw_rect(Rect2(104, 149, 346, 3), Color(0, 0, 0, 0.5)); draw_rect(Rect2(104, 149, 346 * clampf(_left / ANSWER_TIME, 0, 1), 3), UiKit.AMBER)
		UiKit.text(self, str(ceili(_left)), r.size.x - 48, 25, 20, UiKit.AMBER if _left > 5 else UiKit.BAD, 2, true)
