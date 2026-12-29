class_name Weather extends RefCounted
## Clock, weather and visibility. Pure simulation, also runs without graphics: what the fog shader draws is what soldiers can see through.
## Both sides use the same rules. Atmosphere ticks it and draws it.
const KINDS := {  ## haze and bank: how much light a metre of air eats. bank is the extra in drifting fog banks
	&"clear": {"name": "Clear", "haze": .0035, "bank": 0.0, "cloud": .22, "rain": 0.0, "wind": .5, "storm": 0.0},
	&"haze": {"name": "Hazy", "haze": .008, "bank": .035, "cloud": .45, "rain": 0.0, "wind": .4, "storm": 0.0},
	&"overcast": {"name": "Overcast", "haze": .009, "bank": .015, "cloud": .92, "rain": 0.0, "wind": .9, "storm": 0.0},
	&"fog": {"name": "Dense fog", "haze": .042, "bank": .20, "cloud": .90, "rain": 0.0, "wind": .25, "storm": 0.0},
	&"rain": {"name": "Rain", "haze": .016, "bank": .05, "cloud": 1.0, "rain": .7, "wind": 1.0, "storm": 0.0},
	&"storm": {"name": "Storm", "haze": .021, "bank": .07, "cloud": 1.0, "rain": 1.0, "wind": 1.8, "storm": 1.0}}
const NEXT := {  ## what may follow, likelier ones listed twice
	&"clear": [&"haze", &"overcast", &"fog"], &"haze": [&"fog", &"fog", &"clear", &"overcast"], &"overcast": [&"rain", &"rain", &"fog", &"clear"],
	&"fog": [&"haze", &"clear", &"overcast"], &"rain": [&"storm", &"overcast", &"fog"], &"storm": [&"rain", &"overcast"]}
const SAY := {&"fog": "Fog's rolling in, sir. We won't see them until they're close.", &"rain": "Rain coming down. Keep an eye out.", &"storm": "Storm's on top of us. Can't hear a thing out here.", &"clear": "Sky's clearing. We can see again, and so can they."}
const START_HOUR := 17.6
const HOURS_PER_SEC := 0.8 / 60.0    ## a whole day passes in one 30 minute match
const FADE := 28.0                   ## seconds from one weather to the next
const TILE := 210.0                  ## metres covered by the fog bank pattern
const SEEN := 2.3                    ## a shape is lost once this much light has been eaten (about 90 percent)
static var hour := START_HOUR
static var kind: StringName = &"clear"
static var now := {}                 ## blended values of KINDS
static var drift := Vector2.ZERO
static var dark := 0.0               ## 0 day, 1 deep night
static var fires: PackedVector3Array = []   ## burning wrecks light up whoever stands near them
static var _from := {}
static var _to: StringName = &"clear"
static var _k := 1.0
static var _left := 80.0
static var _rng := RandomNumberGenerator.new()
static var _px: PackedByteArray = []
static var _image: Image
static var _strike := 6.0
static var strikes := 0              ## goes up with every lightning bolt

static func reset(seed_ := 0) -> void:
	_rng.seed = seed_ if seed_ else randi(); hour = START_HOUR; drift = Vector2(_rng.randf(), _rng.randf()) * TILE; fires = []; strikes = 0
	kind = &"haze" if _rng.randf() < .5 else &"clear"; _apply_setting(); _to = kind; _from = KINDS[kind].duplicate(); now = _from.duplicate(); _k = 1.0; _left = _rng.randf_range(55.0, 95.0); _light()

static func _apply_setting() -> void:
	var w: int = Settings.g(&"weather"); if w > 0: kind = [&"clear", &"clear", &"fog", &"rain", &"storm"][w]
	var t: int = Settings.g(&"daytime"); if t > 0: hour = [0.0, 18.6, 20.9, 0.5, 5.9][t]

static func change(to: StringName) -> void:
	if to == _to: return
	_from = now.duplicate(); _to = to; kind = to; _k = 0.0; _left = _rng.randf_range(95.0, 200.0) * (.8 if to in [&"fog", &"storm"] else 1.0)
	if SAY.has(to) and Match.running: Events.radio.emit(SAY[to])

static func tick(dt: float) -> void:
	if now.is_empty(): reset()
	if Settings.g(&"daytime") == 0: hour = fposmod(hour + dt * HOURS_PER_SEC * (1.5 if hour > 21.5 or hour < 4.0 else 1.0), 24.0)
	if Settings.g(&"weather") == 0:
		_left -= dt
		if _left <= 0.0: var o: Array = NEXT[_to]; change(o[_rng.randi() % o.size()])
	if _k < 1.0:
		_k = minf(1.0, _k + dt / FADE); var k := smoothstep(0.0, 1.0, _k); var t: Dictionary = KINDS[_to]
		for key in t: if key != "name": now[key] = lerpf(_from[key], t[key], k)
	drift += Vector2(.9, .35) * dt * (.6 + float(now.wind) * 1.6)
	if now.storm > .5:
		_strike -= dt
		if _strike <= 0.0: _strike = _rng.randf_range(5.0, 17.0); strikes += 1
	_light()

static func use_settings() -> void:
	var k := kind; _apply_setting()
	if Settings.g(&"weather") > 0 and kind != _to: var w := kind; kind = k; change(w)
	_light()

static func _light() -> void: dark = 1.0 - smoothstep(-9.0, 3.0, sun_height())
## Degrees above the horizon. Sunrise 5:30, sunset 21:00.
static func sun_height() -> float:
	if hour >= 5.5 and hour <= 21.0: return sin((hour - 5.5) / 15.5 * PI) * 54.0
	return -sin((fposmod(hour - 21.0, 24.0)) / 8.5 * PI) * 30.0
static func clock() -> String: return "%02d:%02d" % [int(hour), int(fposmod(hour, 1.0) * 60.0)]
static func label() -> String: return KINDS[_to].name

# ------------------------------------------------------------ fog banks, the same pattern the shader reads
static func bank_image() -> Image:
	if _image == null:
		var f := FastNoiseLite.new(); f.seed = 21; f.frequency = .034; f.fractal_octaves = 3; f.fractal_gain = .45
		_image = f.get_seamless_image(128, 128); _image.convert(Image.FORMAT_L8); _px = _image.get_data()
	return _image
static func _bank(x: float, z: float) -> float:
	if _px.is_empty(): bank_image()
	var u := fposmod((x + drift.x) / TILE, 1.0) * 128.0 - .5; var v := fposmod((z + drift.y) / TILE, 1.0) * 128.0 - .5
	var iu := floori(u); var iv := floori(v); var fu := u - iu; var fv := v - iv
	var a := (iv & 127) * 128; var b := ((iv + 1) & 127) * 128; var c := iu & 127; var d := (iu + 1) & 127
	return lerpf(lerpf(_px[a + c], _px[a + d], fu), lerpf(_px[b + c], _px[b + d], fu), fv) / 255.0
static func density(p: Vector3) -> float:
	var h := exp(-maxf(p.y - 2.5, 0.0) / 6.0)
	return now.haze + now.bank * smoothstep(.40, .68, _bank(p.x, p.z)) * h
## How much light the air between two points eats. Smoke grenades are handled by Ballistics.
static func murk(a: Vector3, b: Vector3) -> float:
	if now.is_empty(): return 0.0
	var l := a.distance_to(b)
	if now.bank < .004: return l * now.haze
	var s := 0.0
	for i in 5: s += density(a.lerp(b, (i + .5) / 5.0))
	return s / 5.0 * l
static func hides(a: Vector3, b: Vector3, loud := false) -> bool: return murk(a, b) > SEEN * (1.45 if loud else 1.0)
## Night shortens sight, except toward men lit by a fire.
static func night_reach(at: Vector3) -> float:
	if dark < .05: return 1.0
	for f in fires: if f.distance_squared_to(at) < 120.0: return 1.0
	return lerpf(1.0, .58, dark)
