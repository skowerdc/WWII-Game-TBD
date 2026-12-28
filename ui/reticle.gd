class_name Reticle
extends Control
## Crosshair, aiming dot and telescope view. Small on purpose: it must never cover the target.
const WHITE := Color(1.0, 0.99, 0.96, 0.85)
const HOSTILE := Color(0.94, 0.38, 0.30, 0.95)
var off    := false            ## a menu is open
var target := 0                ## what the bullet would meet first: 0 nothing, 1 enemy, 2 friend
var _wait := 0.0
var _gap := 6.0

static func setting(k: StringName, normal: Variant) -> Variant: return Settings.v.get(k, normal)

func update(me: Object, dt: float) -> void:
	_wait -= dt
	if _wait <= 0.0: _wait = 0.06; target = _first_hit(me)
	var cam := get_viewport().get_camera_3d()
	if cam and me and me.has_method(&"current_spread"):
		var real: float = tan(deg_to_rad(me.current_spread())) / tan(deg_to_rad(cam.fov * 0.5)) * size.y * 0.5
		_gap = lerpf(_gap, clampf(real * 0.35 * 0.5, 3.0, 14.0), 1.0 - exp(-22.0 * dt))
	queue_redraw()

func _first_hit(me: Object) -> int:
	if me == null or not me.has_method(&"eye_pos"): return 0
	var from: Vector3 = me.eye_pos(); var to: Vector3 = me.aim_point - from
	var reach := to.length() + 0.8; var dir := to.normalized(); var best := reach; var kind := 0
	for s in Match.soldiers:
		if s == me or not is_instance_valid(s) or not s.alive or not s is Soldier: continue
		var h := Ballistics.hit_soldier(s, from, dir, best)
		if h and h.t < best: best = h.t; kind = 2 if s.side == me.side else 1
	return kind

func _tick(a: Vector2, b: Vector2, w: float, c: Color) -> void:
	var d := (b - a).normalized()
	draw_line(a - d, b + d, Color(0, 0, 0, 0.32 * c.a), w + 2.0, true); draw_line(a, b, c, w, true)

func _dot(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c, r + 1.0, Color(0, 0, 0, 0.32 * col.a), true, -1, true); draw_circle(c, r, col, true, -1, true)

func _draw() -> void:
	var me: Variant = Match.player_soldier
	if off or not is_instance_valid(me) or not me.alive: return
	var c := size * 0.5; var ads: float = me.ads_amount
	var w: Dictionary = Defs.WEAPONS[me.weapon]; var k: float = setting(&"reticle_scale", 1.0)
	if w.has("scope") and ads > 0.9: _scope(c, me.side); return
	if w.has("scope") and ads > 0.5: return
	var col := HOSTILE if target == 1 else WHITE
	if target == 2:
		for d: Vector2 in [Vector2(1, 1), Vector2(1, -1)]: _tick(c - d * 4.5 * k, c + d * 4.5 * k, 1.5, Color(WHITE, 0.95))
		return
	if ads > 0.5:
		if not setting(&"ads_reticle", true): return
		col.a *= smoothstep(0.5, 0.8, ads)
		_dot(c, 1.25 * k, col)
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: _tick(c + d * 4.0 * k, c + d * 7.0 * k, 1.2, col)
		return
	col.a *= 1.0 - smoothstep(0.2, 0.5, ads)
	if me.get(&"sprinting") == true: col.a *= 0.35
	_dot(c, 1.0 * k, col)
	for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]: _tick(c + d * _gap * k, c + d * (_gap + 5.0) * k, 1.5, col)

func _scope(c: Vector2, side: int) -> void:
	var h := size.y * 1.1; var r := Rect2(c - Vector2(h, h) * 0.5, Vector2(h, h)); var k := Color.BLACK
	draw_texture_rect(UiKit.tex("scope"), r, false)
	draw_rect(Rect2(0, 0, r.position.x + 1, size.y), k); draw_rect(Rect2(r.end.x - 1, 0, size.x - r.end.x + 1, size.y), k)
	var ink := Color(0.03, 0.03, 0.03, 0.92); var rad := h * 0.46
	if side == Defs.US:                   # Weaver 330: fine cross hairs
		draw_line(c - Vector2(rad, 0), c + Vector2(rad, 0), ink, 1.3, true); draw_line(c - Vector2(0, rad), c + Vector2(0, rad), ink, 1.3, true)
	else:                                 # ZF39: pointed post and two side bars
		draw_line(c + Vector2(0, 14), c + Vector2(0, rad), ink, 4.5, true); draw_colored_polygon(PackedVector2Array([c, c + Vector2(2.6, 15), c + Vector2(-2.6, 15)]), ink)
		for s: float in [-1.0, 1.0]: draw_line(c + Vector2(s * 34, 0), c + Vector2(s * rad, 0), ink, 3.6, true)
	if target == 2:
		for d: Vector2 in [Vector2(1, 1), Vector2(1, -1)]: _tick(c + Vector2(22, -22) - d * 5, c + Vector2(22, -22) + d * 5, 1.5, WHITE)
