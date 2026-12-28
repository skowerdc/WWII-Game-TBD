class_name SoldierHud
extends Control
## Everything on screen while you are a soldier. Each part redraws only as often as it must.
const HIT_SHOW := 1.6
const SHORT := {&"rifle_grenade": "Grenade", &"suppress": "Suppress", &"eagle_eye": "Eagle eye"}
var ui_open := false
var _sights: Control          ## crosshair, scope, hits: every frame
var _info: Control            ## health, ammo, skills: 20 Hz
var _compass: Control
var _vignette: TextureRect
var _scope: TextureRect
var _wait := 0.0
var _hurt: Array = []         ## [from position, time left]
var _hit_time := 0.0
var _hit_head := false
var _hp_shown := 100.0
var _flash := 0.0
var _feed: Array = []         ## [text, colour, time left], only if the setting is on
var _grenade := Vector3.INF

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_vignette = TextureRect.new(); _vignette.texture = UiKit.tex("vignette"); _vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE; _vignette.modulate = Color(0, 0, 0, 0); add_child(_vignette)
	_sights = _part(_draw_sights); _info = _part(_draw_info); _compass = _part(_draw_compass)
	Events.soldier_hit.connect(_on_hit); Events.soldier_died.connect(_on_died)

func _part(cb: Callable) -> Control:
	var c := Control.new(); c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(cb); add_child(c)
	return c

func soldier() -> Object:
	var s = Match.player_soldier
	return s if is_instance_valid(s) and s.alive else null

func _on_hit(s: Object, attacker: Object, zone: StringName, _amount: float) -> void:
	var me := soldier()
	if me == null: return
	if s == me:
		_flash = 0.35
		if is_instance_valid(attacker) and attacker != me:
			for h in _hurt:
				if h[0].distance_to(attacker.global_position) < 6.0: h[1] = HIT_SHOW; return
			_hurt.append([attacker.global_position, HIT_SHOW])
			if _hurt.size() > 6: _hurt.pop_front()
	elif attacker == me and s.side != me.side:
		_hit_head = zone == &"head"
		if Settings.g(&"hit_markers"): _hit_time = 0.22
		if _hit_head and Settings.g(&"headshot_sound"): UiKit.sfx(&"headshot")

func _on_died(s: Object, killer: Object, zone: StringName) -> void:
	if not Settings.g(&"kill_feed"): return
	var by := "" if killer == null or killer == s else String(Defs.WEAPONS[killer.weapon].name)
	_feed.append(["%s %s" % [["US", "German"][s.side], String(Defs.ROLE_NAME[s.role])] + ("" if by == "" else "  -  " + by) + ("  (head)" if zone == &"head" else ""), UiKit.side_color(s.side), 5.0])
	if _feed.size() > 5: _feed.pop_front()

func clear() -> void: _hurt.clear(); _hit_time = 0.0; _flash = 0.0; _grenade = Vector3.INF

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	for h in _hurt: h[1] -= dt
	while _hurt and _hurt[0][1] <= 0.0: _hurt.pop_front()
	for f in _feed: f[2] -= dt
	while _feed and _feed[0][2] <= 0.0: _feed.pop_front()
	_hit_time -= dt; _flash = maxf(0.0, _flash - dt)
	var me := soldier()
	if me:
		_hp_shown = lerpf(_hp_shown, me.hp, 1.0 - exp(-10.0 * dt))
		var low := clampf(1.0 - me.hp / (me.max_hp * 0.45), 0, 1)
		var a := low * (0.62 + 0.14 * sin(Time.get_ticks_msec() * 0.006)) + _flash * 1.2
		_vignette.modulate = Color(0.45, 0.02, 0.0, clampf(a, 0, 0.9))
	else: _vignette.modulate.a = 0.0
	_sights.queue_redraw(); _compass.queue_redraw()
	_wait -= dt
	if _wait <= 0.0: _wait = 0.05; _info.queue_redraw(); _find_grenade(me)

func _find_grenade(me: Object) -> void:
	_grenade = Vector3.INF
	if me == null: return
	var best := 9.0
	for g in get_tree().get_nodes_in_group(&"grenades"):
		if g.get("kind") == &"smoke": continue
		var d: float = g.global_position.distance_to(me.global_position)
		if d < best and (g.get("thrower") != me or d < 6.0): best = d; _grenade = g.global_position

## Direction on screen (up = straight ahead) from the camera to a world point.
func _bearing(p: Vector3) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return Vector2.UP
	var l := cam.global_basis.inverse() * ((p - cam.global_position) * Vector3(1, 0, 1))
	var flat := Vector2(l.x, l.z)
	return flat.normalized() if flat.length() > 0.01 else Vector2.UP

func _draw_sights() -> void:
	var me := soldier(); var cam := get_viewport().get_camera_3d()
	if me == null or cam == null: return
	var c := size * 0.5; var ads: float = me.get("ads_amount") if me.get("ads_amount") != null else 0.0
	var w: Dictionary = Defs.WEAPONS[me.weapon]
	var scoped: bool = w.has("scope") and ads > 0.9
	if scoped: _draw_scope(c, me.side)
	elif not ui_open:
		if ads < 0.85:
			var spread: float = me.current_spread() if me.has_method(&"current_spread") else 2.0
			var gap := clampf(tan(deg_to_rad(spread)) / tan(deg_to_rad(cam.fov * 0.5)) * size.y * 0.5, 5.0, 130.0)
			var a := (1.0 - ads / 0.85) * 0.92; var ln := 9.0
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				_sights.draw_line(c + d * (gap - 1), c + d * (gap + ln + 1), Color(0, 0, 0, a * 0.8), 4.8); _sights.draw_line(c + d * gap, c + d * (gap + ln), Color(1, 0.98, 0.9, a), 2.2)
		elif Settings.v.get(&"ads_dot", false): _sights.draw_circle(c, 3.2, Color(0, 0, 0, 0.6)); _sights.draw_circle(c, 2.1, UiKit.CREAM)
	if _hit_time > 0.0:
		var a := clampf(_hit_time / 0.12, 0, 1)
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: _sights.draw_line(c + d * 8, c + d * 16, Color(UiKit.BAD if _hit_head else Color.WHITE, a), 2.6)
	for h in _hurt:
		var b := _bearing(h[0]); var a: float = clampf(h[1] / 0.7, 0, 1); var ang := b.angle()
		_sights.draw_arc(c, 172, ang - 0.36, ang + 0.36, 20, Color(0, 0, 0, a * 0.35), 15, true); _sights.draw_arc(c, 172, ang - 0.33, ang + 0.33, 20, Color(0.86, 0.1, 0.05, a * 0.9), 9, true)
		_sights.draw_colored_polygon(PackedVector2Array([c + b * 196, c + b * 177 + b.orthogonal() * 12, c + b * 177 - b.orthogonal() * 12]), Color(0.86, 0.1, 0.05, a * 0.9))
	if _grenade != Vector3.INF:
		var b := _bearing(_grenade); var p := c + b * 128; var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.02)
		_sights.draw_circle(p, 27, Color(0.05, 0.03, 0.02, 0.8), true, -1, true); _sights.draw_arc(p, 27, 0, TAU, 32, Color(UiKit.BAD, pulse), 4, true)
		UiKit.draw_icon(_sights, &"frag", p, 34, Color(1, 0.86, 0.7))
		_sights.draw_colored_polygon(PackedVector2Array([p + b * 45, p + b * 32 + b.orthogonal() * 10, p + b * 32 - b.orthogonal() * 10]), Color(UiKit.BAD, pulse))

func _draw_scope(c: Vector2, side: int) -> void:
	var h := size.y * 1.04; var r := Rect2(c - Vector2(h, h) * 0.5, Vector2(h, h))
	_sights.draw_texture_rect(UiKit.tex("scope"), r, false)
	var k := Color.BLACK
	_sights.draw_rect(Rect2(0, 0, r.position.x + 1, size.y), k); _sights.draw_rect(Rect2(r.end.x - 1, 0, size.x - r.end.x + 1, size.y), k)
	var ink := Color(0.02, 0.02, 0.02, 0.95); var rad := h * 0.478
	if side == Defs.US:  # fine cross hairs, Weaver style
		_sights.draw_line(c - Vector2(rad, 0), c + Vector2(rad, 0), ink, 2.0); _sights.draw_line(c - Vector2(0, rad), c + Vector2(0, rad), ink, 2.0)
	else:  # pointed post with side bars, ZF style
		var g := 34.0
		_sights.draw_rect(Rect2(c.x - rad, c.y - 4.5, rad - g, 9), ink); _sights.draw_rect(Rect2(c.x + g, c.y - 4.5, rad - g, 9), ink)
		_sights.draw_rect(Rect2(c.x - 4.5, c.y + 16, 9, rad - 16), ink); _sights.draw_colored_polygon(PackedVector2Array([c, c + Vector2(4.5, 16), c + Vector2(-4.5, 16)]), ink)

func _plate(r: Rect2) -> void:
	UiKit.metal(_info, r, true, false); _info.draw_style_box(UiKit.box("frame_thin", 16), r)

func _draw_info() -> void:
	var me := soldier()
	if me == null: return
	var y := size.y - 24.0
	# health, bottom left
	var r := Rect2(24, y - 92, 330, 92); _plate(r)
	var f := clampf(_hp_shown / me.max_hp, 0, 1); var col := UiKit.GOOD if f > 0.6 else (UiKit.AMBER if f > 0.3 else UiKit.BAD)
	UiKit.draw_icon(_info, me.role, r.position + Vector2(34, 28), 30, UiKit.side_color(me.side)); UiKit.text(_info, Defs.ROLE_NAME[me.role], r.position.x + 58, r.position.y + 28, 22, UiKit.CREAM, 0, true)
	UiKit.text(_info, str(ceili(me.hp)), r.end.x - 20, r.position.y + 28, 30, col, 2, true)
	var bar := Rect2(r.position + Vector2(16, 52), Vector2(r.size.x - 32, 24)); _info.draw_style_box(UiKit.box("groove", 9), bar)
	var n := 20; var pw := (bar.size.x - 10) / n
	for i in n:
		var on := i < ceili(f * n)
		_info.draw_rect(Rect2(bar.position.x + 5 + i * pw, bar.position.y + 6, pw - 2.5, 12), col if on else Color(1, 1, 1, 0.07))
	var cap := bar.position.x + 5 + pw * n * Defs.REGEN_CAP - 1.5
	_info.draw_rect(Rect2(cap, bar.position.y + 2, 2, 20), Color(1, 1, 1, 0.5))
	# weapon and ammo, bottom right
	var w: Dictionary = Defs.WEAPONS[me.weapon]
	r = Rect2(size.x - 24 - 290, y - 92, 290, 92); _plate(r)
	UiKit.text(_info, w.name, r.end.x - 20, r.position.y + 26, 22, UiKit.CREAM, 2, true)
	var left: float = me.get("reload_left") if me.get("reload_left") != null else 0.0
	var low: bool = me.ammo <= maxi(1, w.mag / 4)
	var x := r.end.x - 20 - UiKit.text(_info, "/ %d" % me.reserve, r.end.x - 20, r.position.y + 63, 26, UiKit.DIM if me.reserve > 0 else UiKit.BAD, 2, true)
	UiKit.text(_info, str(me.ammo), x - 10, r.position.y + 60, 46, UiKit.BAD if low else UiKit.AMBER, 2, true)
	if left > 0.0:
		var t: float = 1.0 - left / maxf(0.1, me.reload_total)
		UiKit.text(_info, "Reloading", r.position.x + 18, r.position.y + 56, 20, UiKit.AMBER); _info.draw_rect(Rect2(r.position.x + 18, r.position.y + 72, 90, 6), Color(0, 0, 0, 0.6)); _info.draw_rect(Rect2(r.position.x + 18, r.position.y + 72, 90 * t, 6), UiKit.AMBER)
	elif low and me.reserve > 0: UiKit.text(_info, "Reload  [%s]" % Settings.bind_text(&"reload"), r.position.x + 18, r.position.y + 62, 20, UiKit.BAD, 0, true)
	for i in 2: _skill(me, i, Rect2(r.position.x - 8 - (2 - i) * 98, y - 92, 92, 92))
	for i in _feed.size(): UiKit.text(_info, _feed[i][0], size.x - 30, 120 + i * 28, 20, Color(_feed[i][1], clampf(_feed[i][2], 0, 1)), 2, true, true)

func _skill(me: Object, slot: int, r: Rect2) -> void:
	var k: Dictionary = Defs.SKILLS[me.role][slot]; _plate(r)
	var cds: Variant = me.get("cooldown"); var left: float = cds[slot] if cds is Array else (0.0 if me.skill_ready(slot) else 1.0)
	var act: float = me.get("active_left") if slot == 1 and me.get("active_left") != null else 0.0
	var ready := left <= 0.0; var c := r.position + Vector2(46, 38)
	if act > 0.0:
		_info.draw_rect(r.grow(-7), Color(UiKit.AMBER, 0.3)); _info.draw_rect(Rect2(r.position.x + 7, r.end.y - 12, (r.size.x - 14) * act / float(k.get("time", 1.0)), 4), UiKit.AMBER)
	elif slot == 0 and me.get("deployed") == true: _info.draw_rect(r.grow(-7), Color(UiKit.AMBER, 0.3))
	UiKit.draw_icon(_info, k.id, c, 46, UiKit.CREAM if ready or act > 0.0 else Color(0.62, 0.62, 0.55, 0.55))
	if not ready and act <= 0.0:
		var f := clampf(left / k.cd, 0, 1); var pts := PackedVector2Array([c]); var steps := maxi(2, ceili(f * 28))
		for i in steps + 1: pts.append(c + Vector2.from_angle(-PI / 2 - TAU * f * (1.0 - i / float(steps))) * 29)
		if f > 0.02: _info.draw_colored_polygon(pts, Color(0, 0, 0, 0.6))
		UiKit.text(_info, str(ceili(left)), c.x, c.y, 28, UiKit.CREAM, 1, true, true)
	var key := Settings.bind_text(&"skill_1" if slot == 0 else &"skill_2")
	UiKit.text(_info, key, r.position.x + 14, r.position.y + 18, 20, UiKit.AMBER, 0, true, true)
	UiKit.text(_info, SHORT.get(k.id, k.name.split(" ")[0]), c.x, r.end.y - 21, 18, UiKit.CREAM if ready else UiKit.DIM, 1)

func _draw_compass() -> void:
	var cam := get_viewport().get_camera_3d(); var me := soldier()
	if cam == null or me == null: return
	var fwd := -cam.global_basis.z; var yaw := atan2(fwd.x, -fwd.z)
	var c := Vector2(size.x * 0.5, 96.0); var half := 230.0; var per := half / deg_to_rad(62.0)
	_compass.draw_rect(Rect2(c.x - half, c.y - 17, half * 2, 34), Color(0.05, 0.06, 0.04, 0.5))
	for i in 24:
		var d := wrapf(TAU * i / 24.0 - yaw, -PI, PI); var x := d * per
		if absf(x) > half - 12: continue
		var a := 1.0 - pow(absf(x) / half, 3.0)
		if i % 3 == 0:
			var word: String = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][i / 3]
			UiKit.text(_compass, word, c.x + x, c.y - 1, 22 if i % 6 == 0 else 18, Color(UiKit.CREAM, a), 1, i % 6 == 0)
		else: _compass.draw_rect(Rect2(c.x + x - 1, c.y - 5, 2, 9), Color(UiKit.CREAM, a * 0.5))
	var goal := goal_point(me)
	for i in Defs.POINTS.size():
		var to: Vector3 = Defs.POINTS[i].pos - me.global_position; var x := wrapf(atan2(to.x, -to.z) - yaw, -PI, PI) * per
		if i != goal and absf(x) > half - 12: continue
		x = clampf(x, -half + 12, half - 12)
		var p := Vector2(c.x + x, c.y + 24); var col := UiKit.side_color(Minimap.point_owner(i))
		_compass.draw_circle(p, 11 if i == goal else 7, Color(0, 0, 0, 0.65), true, -1, true); _compass.draw_circle(p, 9 if i == goal else 5.5, col, true, -1, true)
		if i == goal: UiKit.draw_icon(_compass, &"flag", p + Vector2(1, 0), 13, Color(0.05, 0.05, 0.04))
	_compass.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -22), c + Vector2(6, -22), c + Vector2(0, -14)]), UiKit.AMBER)
	if goal >= 0:
		var g: Dictionary = Defs.POINTS[goal]; var dist: float = (g.pos - me.global_position).length(); var who := Minimap.point_owner(goal)
		var verb := "Hold the" if who == me.side else "Take the"
		var s := "%s %s" % [verb, g.name] + ("" if dist < Defs.CAPTURE_RADIUS else ",  %d m" % roundi(dist))
		var w := UiKit.font(true).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 24.0
		_compass.draw_rect(Rect2(c.x - w * 0.5, c.y + 38, w, 28), Color(0.05, 0.06, 0.04, 0.45))
		UiKit.text(_compass, s, c.x, c.y + 52, 21, UiKit.CREAM, 1, true, true)

## Next point on this soldier's lane: the first one we do not hold, else the last one we do.
static func goal_point(me: Object) -> int:
	var best := -1; var bd := INF; var held := -1
	for i in Defs.POINTS.size():
		var d: Dictionary = Defs.POINTS[i]
		if d.lane != me.lane: continue
		var far: float = d.pos.distance_to(Defs.BASE_POS[me.side])
		if Minimap.point_owner(i) == me.side: held = i
		elif far < bd: bd = far; best = i
	return best if best >= 0 else held
