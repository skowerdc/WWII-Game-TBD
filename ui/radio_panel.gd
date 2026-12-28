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
var _yes: UiButton
var _no: UiButton
var _row: HBoxContainer
var _chirp := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(416, 88); size = custom_minimum_size; mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_text = UiKit.label("", 19); _text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _text.position = Vector2(88, 30); _text.size = Vector2(312, 52)
	_text.add_theme_constant_override(&"line_spacing", -4); _text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING; add_child(_text)
	_row = HBoxContainer.new(); _row.position = Vector2(88, 92); _row.size = Vector2(312, 36); add_child(_row)
	_yes = UiButton.make("", answer.bind(true)); _no = UiButton.make("", answer.bind(false))
	for b: UiButton in [_yes, _no]: b.size_flags_horizontal = SIZE_EXPAND_FILL; b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size.y = 36; _row.add_child(b)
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
		_yes.hint = UiKit.key(&"radio_yes"); _no.hint = UiKit.key(&"radio_no"); _yes.say(_cur[2]); _no.say(_cur[3]); _yes.queue_redraw(); _no.queue_redraw()
	UiKit.sfx(&"radio")

func _process(dt: float) -> void:
	if _cur.is_empty():
		if not _queue.is_empty(): _next()
		else:
			_slide = move_toward(_slide, 0.0, dt / UiKit.FADE); modulate.a = _slide; visible = _slide > 0.0
			return
	visible = true; _slide = move_toward(_slide, 1.0, dt / UiKit.FADE); modulate.a = _slide
	var h := 144.0 if question >= 0 else 88.0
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
	UiKit.panel(self, Rect2(Vector2.ZERO, size))
	var pic := Rect2(12, 12, 64, 64); draw_rect(pic, Color(UiKit.CREAM, 0.06)); UiKit.picture(self, UiKit.portrait(Match.player_side, &"rifleman"), pic); UiKit.frame(self, pic)
	var talk: bool = not _cur.is_empty() and _shown < _cur[1].length()
	var w := UiKit.caps(self, "Lt. Commander", 88, 18, UiKit.BRASS)
	for i in 14:                                      # voice level
		var a := 1.0 + (absf(sin(_chirp * 17.0 + i * 1.9)) * 9.0 if talk else 0.0); draw_rect(Rect2(88 + w + 14 + i * 4, 18 - a * 0.5, 1.5, a), Color(UiKit.CREAM, 0.7 if talk else 0.25))
	if question >= 0:
		UiKit.number(self, str(ceili(_left)), size.x - 16, 18, 18, UiKit.CREAM if _left > 4 else UiKit.BAD, 2)
		draw_rect(Rect2(0, size.y - 2, size.x * clampf(_left / ANSWER_TIME, 0, 1), 2), UiKit.BRASS)
