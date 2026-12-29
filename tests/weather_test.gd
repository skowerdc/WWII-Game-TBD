extends Node
## Checks the clock, weather and what fog and night hide. Prints OK or FAIL. Runs headless.
func ok(n: String, c: bool, extra = "") -> void: print("OK   " if c else "FAIL ", n, " ", extra)
var _lo := 999.0
var _hi := 0.0
func reach(k: StringName) -> float:   ## average distance at which a man disappears
	Weather.now = Weather.KINDS[k].duplicate(); var t := 0.0; _lo = 999.0; _hi = 0.0
	for i in 60:
		var a := Vector3(randf_range(-200, 200), 1.6, randf_range(-200, 200)); var d := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU); var r := 4.0
		while r < 300.0 and not Weather.hides(a, a + d * r): r += 2.0
		t += r; _lo = minf(_lo, r); _hi = maxf(_hi, r)
	return t / 60.0
func _ready() -> void:
	Match.running = false; Weather.reset(5); var seen := {}; var lo := 99.0; var hi := -99.0; var t := 0.0; var last := Weather.hour; var jump := 0.0
	while t < 1800.0:
		Weather.tick(.1); t += .1; seen[Weather.kind] = seen.get(Weather.kind, 0.0) + .1; lo = minf(lo, Weather.sun_height()); hi = maxf(hi, Weather.sun_height()); jump = maxf(jump, fposmod(Weather.hour - last, 24.0)); last = Weather.hour
	ok("one match has day and night", lo < -15.0 and hi > 40.0, "%.0f..%.0f" % [lo, hi]); ok("weather changes", seen.size() >= 4, seen); ok("clock is smooth", jump < .01)
	var c := reach(&"clear"); var r := reach(&"rain"); var f := reach(&"fog"); ok("clear air: far", c > 280.0, "%.0f m" % c); ok("fog fields: blind inside, clear between", _lo < 22.0 and _hi > 200.0, "%.0f to %.0f m" % [_lo, _hi]); ok("rain in between", r < c, "%.0f m" % r)
	Weather.now = Weather.KINDS[&"fog"].duplicate(); var same := true
	for i in 200: var a := Vector3(randf_range(-200, 200), 1.6, randf_range(-200, 200)); var b := a + Vector3(randf_range(-60, 60), 0, randf_range(-60, 60)); if absf(Weather.murk(a, b) - Weather.murk(b, a)) > .001: same = false
	ok("fog is fair both ways", same); Weather.dark = 1.0; Weather.fires = [Vector3.ZERO]; ok("night shortens sight, fire gives you away", Weather.night_reach(Vector3(50, 0, 0)) < .6 and Weather.night_reach(Vector3(5, 0, 0)) == 1.0)
	get_tree().quit()
