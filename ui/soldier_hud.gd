class_name SoldierHud
extends Control
## Everything on screen while you are a soldier. Each part redraws only as often as it must.
const HIT_SHOW := 1.6
const SOFT := Color("c4bfa9")   ## second-rank text; lighter than on panels because it stands on the scene
var ui_open := false
var reticle: Reticle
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
var _hp_alpha := 0.0           ## health bar fades away while you are unhurt
var _names := 0.0              ## skill names show for a moment after you take a soldier
var _feed: Array = []         ## [text, colour, time left], only if the setting is on
var _grenade := Vector3.INF
var _map: Minimap
var _orders := ""
var _orders_t := 0.0
const MAP := 236.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_vignette = TextureRect.new(); _vignette.texture = UiKit.tex("vignette"); _vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE; _vignette.modulate = Color(0, 0, 0, 0); add_child(_vignette)
	reticle = Reticle.new(); reticle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(reticle)
	_sights = _part(_draw_sights); _info = _part(_draw_info); _compass = _part(_draw_compass)
	_map = Minimap.new(); _map.paper = true; _map.field = true; _map.mouse_filter = Control.MOUSE_FILTER_IGNORE; _map.size = Vector2(MAP, MAP); add_child(_map); move_child(_map, _info.get_index())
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

func clear() -> void:
	_names = 5.0
	_hurt.clear(); _hit_time = 0.0; _flash = 0.0; _grenade = Vector3.INF

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	for h in _hurt: h[1] -= dt
	while _hurt and _hurt[0][1] <= 0.0: _hurt.pop_front()
	for f in _feed: f[2] -= dt
	while _feed and _feed[0][2] <= 0.0: _feed.pop_front()
	_hit_time -= dt; _flash = maxf(0.0, _flash - dt)
	var me := soldier()
	if me:
		_names = maxf(0.0, _names - dt); _hp_alpha = move_toward(_hp_alpha, 1.0 if me.hp < me.max_hp - 1.0 else 0.0, dt / (UiKit.FADE if me.hp < me.max_hp - 1.0 else 1.2))
		_hp_shown = lerpf(_hp_shown, me.hp, 1.0 - exp(-10.0 * dt))
		var low := clampf(1.0 - me.hp / (me.max_hp * 0.45), 0, 1)
		var a := low * (0.62 + 0.14 * sin(Time.get_ticks_msec() * 0.006)) + _flash * 1.2
		_vignette.modulate = Color(0.45, 0.02, 0.0, clampf(a, 0, 0.9))
	else: _vignette.modulate.a = 0.0
	reticle.off = ui_open; reticle.update(me, dt)
	_sights.queue_redraw(); _compass.queue_redraw()
	_map.position = Vector2(34, size.y - MAP - 76); _orders_t = maxf(0.0, _orders_t - dt)
	_wait -= dt
	if _wait <= 0.0: _wait = 0.05; _call_orders(me); _info.queue_redraw(); _find_grenade(me)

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
	var c := size * 0.5
	if _hit_time > 0.0:
		var a := clampf(_hit_time / 0.12, 0, 1)
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: _sights.draw_line(c + d * 9, c + d * 14, Color(UiKit.BAD if _hit_head else Color.WHITE, a), 1.5, true)
	for h in _hurt:                                   # thin arc toward whoever hit you
		var ang := _bearing(h[0]).angle(); var a: float = clampf(h[1] / 0.7, 0, 1)
		_sights.draw_arc(c, 150, ang - 0.24, ang + 0.24, 24, Color(0, 0, 0, a * 0.4), 6.0, true); _sights.draw_arc(c, 150, ang - 0.24, ang + 0.24, 24, Color(0.86, 0.24, 0.17, a), 3.2, true)
	if _grenade != Vector3.INF:
		var b := _bearing(_grenade); var p := c + b * 112; var pulse := 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.016)
		_sights.draw_circle(p, 19, Color(0.04, 0.045, 0.035, 0.78), true, -1, true); _sights.draw_arc(p, 19, 0, TAU, 40, Color(UiKit.BAD, pulse), 1.6, true)
		UiKit.draw_icon(_sights, &"frag", p, 24); _sights.draw_polyline(PackedVector2Array([p + b * 25 + b.orthogonal() * 6, p + b * 31, p + b * 25 - b.orthogonal() * 6]), Color(UiKit.BAD, pulse), 2.0, true)

## What the commander wants right now, in one line under the map.
func _call_orders(me: Object) -> void:
	if me == null: return
	var st := UiKit.state(); var g := goal_point(me)
	if st == null or g < -1: return
	if g == -1: _tell("Take their HQ"); return
	var lane: String = ["North road", "Center road", "South road"][Defs.POINTS[g].lane]; var mine: bool = Minimap.point_owner(g) == me.side
	var s := "%s: %s the %s" % [lane, "hold" if mine else ("push on" if st.stance > .7 else ("creep up to" if st.stance < .25 else "take")), Defs.POINTS[g].name]
	_tell(s)
func _tell(s: String) -> void: if s != _orders: _orders = s; _orders_t = 6.0
static func goal_pos(g: int, side: int) -> Vector3: return Defs.BASE_POS[1 - side] if g < 0 else Defs.POINTS[g].pos
func _draw_map_frame(ci: Control) -> void:
	var r := Rect2(_map.position, _map.size); var p := Color("e2d6b4"); var strip := Rect2(r.position.x - 7, r.end.y, r.size.x + 14, 34)
	for q: Rect2 in [Rect2(r.position - Vector2(7, 7), Vector2(r.size.x + 14, 7)), Rect2(r.position.x - 7, r.position.y, 7, r.size.y), Rect2(r.end.x, r.position.y, 7, r.size.y), strip]: ci.draw_rect(q, p)
	ci.draw_rect(r, Color(UiKit.INK, .75), false, 1.5); ci.draw_line(Vector2(r.get_center().x, r.position.y), Vector2(r.get_center().x, r.end.y), Color(.25, .2, .1, .16), 3.0); ci.draw_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), Color(.25, .2, .1, .16), 3.0)
	var f := UiKit.serif(); var fs := 19; while fs > 12 and f.get_string_size(_orders, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > strip.size.x - 14: fs -= 1
	var c := UiKit.INK.lerp(Color("8e1c12"), clampf(_orders_t, 0.0, 1.0) * (.75 + .25 * sin(Time.get_ticks_msec() * .008))); ci.draw_string(f, Vector2(strip.position.x, strip.position.y + 23), _orders, HORIZONTAL_ALIGNMENT_CENTER, strip.size.x, fs, c)

func _draw_info() -> void:
	var me := soldier()
	if me == null: return
	var ci := _info; var y := size.y - 32.0; var x := MAP + 76.0
	_draw_map_frame(ci)
	UiKit.gradient(ci, Rect2(0, 0, size.x, 170), 0.40)
	# health, bottom left: gone while you are unhurt
	var f := clampf(_hp_shown / me.max_hp, 0, 1)
	if _hp_alpha > 0.01:
		var a := _hp_alpha; var col := UiKit.CREAM if f > 0.6 else (UiKit.BRASS if f > 0.3 else UiKit.BAD)
		UiKit.shade(ci, Rect2(x - 160, y - 100, 480, 190), 0.5 * a)
		var w := UiKit.number(ci, str(ceili(me.hp)), x, y - 18, 24, Color(col, a), 0, 500, true); UiKit.caps(ci, "Health", x + w + 8, y - 16, Color(SOFT, a), 0, 16, true)
		ci.draw_rect(Rect2(x - 1, y - 1, 202, 5), Color(0, 0, 0, 0.45 * a)); ci.draw_rect(Rect2(x, y, 200, 3), Color(UiKit.CREAM, 0.22 * a)); ci.draw_rect(Rect2(x, y, 200 * f, 3), Color(col, a))
		ci.draw_rect(Rect2(x + 200 * Defs.REGEN_CAP, y - 4, UiKit.hair, 3), Color(UiKit.CREAM, 0.6 * a))
	# weapons, bottom right: the one in hand large, the other small above it
	x = size.x - 40.0; UiKit.shade(ci, Rect2(x - 560, y - 170, 760, 320), 0.72)
	var guns: Array = me.get("guns") if me.get("guns") is Array else []; var slot: int = me.get("slot") if me.get("slot") != null else 0
	var w: Dictionary = Defs.WEAPONS[me.weapon]; var low: bool = me.ammo <= maxi(1, w.mag / 4); var reload: float = me.get("reload_left") if me.get("reload_left") != null else 0.0
	var rw := UiKit.number(ci, str(me.reserve), x, y - 8, 20, SOFT if me.reserve > 0 else UiKit.BAD, 2, 500, true)
	UiKit.vline(ci, x - rw - 9, y - 18, 20, UiKit.LINE_HI)
	var aw := UiKit.number(ci, str(me.ammo), x - rw - 18, y - 14, 38, UiKit.BAD if low else UiKit.CREAM, 2, 500, true)
	var left := x - rw - 18 - maxf(aw, 40.0) - 14
	var pistol: bool = w.model == "pistol"
	UiKit.picture_fit(ci, UiKit.gun(me.weapon), Rect2(left - 176, y - 38, 176, 46) if not pistol else Rect2(left - 176, y - 38, 176, 42), Color(1.12, 1.1, 1.04), 2)
	UiKit.caps(ci, w.name, x, y - 48, UiKit.CREAM, 2, 16, true)
	if reload > 0.0:
		var t: float = clampf(1.0 - reload / maxf(0.1, me.reload_total), 0, 1); ci.draw_rect(Rect2(left - 176, y + 12, x - left + 176, 2), Color(UiKit.CREAM, 0.2)); ci.draw_rect(Rect2(left - 176, y + 12, (x - left + 176) * t, 2), UiKit.BRASS)
	elif low and me.reserve > 0: UiKit.text(ci, "%s  Reload" % UiKit.key(&"reload"), size.x * 0.5, size.y * 0.5 + 64, 18, UiKit.CREAM, 1, 600, true)
	if guns.size() > 1:
		var o: Dictionary = guns[1 - slot]; var oy := y - 82
		var kw := UiKit.text(ci, UiKit.key(&"sidearm" if slot == 0 else &"primary", str(2 - slot)), x, oy, 16, SOFT, 2, 500, true)
		var nw := UiKit.number(ci, "%d" % o.ammo, x - kw - 12, oy, 17, Color(UiKit.CREAM, 0.8), 2, 500, true)
		UiKit.picture_fit(ci, UiKit.gun(o.id), Rect2(x - kw - nw - 24 - 84, oy - 12, 84, 24), Color(1.5, 1.48, 1.4, 0.85), 2)
	for i in 2: _skill(me, i, Vector2(left - 176 - 40 - (1 - i) * 88, y))
	for i in _feed.size(): UiKit.text(ci, _feed[i][0], size.x - 40, 104 + i * 24, 17, Color(_feed[i][1], clampf(_feed[i][2], 0, 1)), 2, 500, true)

## Line icon, key below, and a countdown while it recharges.
func _skill(me: Object, slot: int, at: Vector2) -> void:
	var k: Dictionary = Defs.SKILLS[me.role][slot]; var cds: Variant = me.get("cooldown"); var left: float = cds[slot] if cds is Array else 0.0
	var act: float = me.get("active_left") if slot == 1 and me.get("active_left") != null else 0.0
	var on: bool = act > 0.0 or (slot == 0 and me.get("deployed") == true); var c := at + Vector2(-20, -24); var r := Rect2(c - Vector2(20, 20), Vector2(40, 40))
	_info.draw_rect(r, Color(0.03, 0.036, 0.026, 0.42)); UiKit.frame(_info, r, UiKit.BRASS if on else UiKit.LINE)
	UiKit.draw_icon(_info, k.id, c, 26, UiKit.BRASS if on else (UiKit.CREAM if left <= 0.0 else Color(UiKit.CREAM, 0.28)))
	if act > 0.0: _info.draw_rect(Rect2(r.position.x, r.end.y - 2, 40 * act / float(k.get("time", 1.0)), 2), UiKit.BRASS)
	elif left > 0.0 and k.cd > 1.5:
		UiKit.number(_info, str(ceili(left)), c.x, c.y, 20, UiKit.CREAM, 1, 500, true); _info.draw_rect(Rect2(r.position.x, r.end.y - 2, 40 * (1.0 - clampf(left / k.cd, 0, 1)), 2), Color(UiKit.CREAM, 0.6))
	UiKit.text(_info, UiKit.key(&"skill_1" if slot == 0 else &"skill_2"), c.x, at.y + 8, 16, SOFT, 1, 500, true)
	if _names > 0.0: UiKit.text(_info, k.name, c.x, at.y - 58, 16, Color(UiKit.CREAM, minf(1.0, _names)), 1, 500, true)

func _draw_compass() -> void:
	var cam := get_viewport().get_camera_3d(); var me := soldier(); var ci := _compass
	if cam == null or me == null: return
	var fwd := -cam.global_basis.z; var yaw := atan2(fwd.x, -fwd.z); var c := Vector2(size.x * 0.5, 92.0); var half := 200.0; var per := half / deg_to_rad(70.0)
	for i in 6: UiKit.hline(ci, c.x - half + i * half / 3.0, c.y, half / 3.0, Color(UiKit.CREAM, [0.12, 0.3, 0.5, 0.5, 0.3, 0.12][i]))
	for i in 24:
		var d := wrapf(TAU * i / 24.0 - yaw, -PI, PI); var x := d * per
		if absf(x) > half - 8: continue
		var a := 1.0 - pow(absf(x) / half, 3.0)
		if i % 3 == 0:
			UiKit.vline(ci, c.x + x, c.y, 7, Color(UiKit.CREAM, a * 0.9)); UiKit.text(ci, ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][i / 3], c.x + x, c.y + 18, 17 if i % 6 == 0 else 16, Color(UiKit.CREAM if i % 6 == 0 else SOFT, a), 1, 600 if i % 6 == 0 else 500, true)
		else: UiKit.vline(ci, c.x + x, c.y, 4, Color(UiKit.CREAM, a * 0.5))
	var goal := goal_point(me)
	for i in Defs.POINTS.size():
		var to: Vector3 = Defs.POINTS[i].pos - me.global_position; var x := wrapf(atan2(to.x, -to.z) - yaw, -PI, PI) * per
		if i != goal and absf(x) > half - 8: continue
		var p := Vector2(c.x + clampf(x, -half + 6, half - 6), c.y - 6); var z := 5.0 if i == goal else 3.0
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -z), p + Vector2(z, 0), p + Vector2(0, z), p + Vector2(-z, 0)]), UiKit.BRASS if i == goal else UiKit.side_color(Minimap.point_owner(i)))
	UiKit.vline(ci, c.x, c.y - 4, 12, Color.WHITE)
	if goal == -1: UiKit.text(ci, "Take their HQ, %d m" % roundi((goal_pos(-1, me.side) - me.global_position).length()), c.x, c.y + 42, 18, UiKit.CREAM, 1, 600, true)
	if goal >= 0:
		var g: Dictionary = Defs.POINTS[goal]; var dist: float = (g.pos - me.global_position).length()
		UiKit.text(ci, ("Hold the " if Minimap.point_owner(goal) == me.side else "Take the ") + String(g.name) + ("" if dist < Defs.CAPTURE_RADIUS else ", %d m" % roundi(dist)), c.x, c.y + 42, 18, UiKit.CREAM, 1, 600, true)

## Next point on this soldier's lane: the first one we do not hold, else the last one we do.
static func goal_point(me: Object) -> int:
	var boss = Match.director[me.side]; if boss and boss.lt.goal != -9: return boss.lt.goal
	var best := -1; var bd := INF; var held := -1
	for i in Defs.POINTS.size():
		var d: Dictionary = Defs.POINTS[i]
		if d.lane != me.lane: continue
		var far: float = d.pos.distance_to(Defs.BASE_POS[me.side])
		if Minimap.point_owner(i) == me.side: held = i
		elif far < bd: bd = far; best = i
	return best if best >= 0 else held
