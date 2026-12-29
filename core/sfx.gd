extends Node
## Sound: pooled 3D voices plus UI and ambience. Names match assets/sfx/*.wav; a trailing number means random variants.
const VARIANTS := {&"step": 4, &"flesh": 3, &"pain": 2, &"death": 2}
const LOUD := {&"explosion": 260.0, &"shot_far": 500.0, &"step": 16.0, &"flesh": 40.0, &"gore": 45.0, &"ping": 60.0, &"whiz": 20.0, &"reload": 18.0, &"clink": 35.0}
const GAIN := {&"step": -14.0, &"whiz": -4.0, &"explosion": 5.0, &"reload": -5.0, &"ping": -5.0, &"pain": -4.0, &"death": -2.0, &"clink": -6.0}
var _lib := {}
var _pool: Array[AudioStreamPlayer3D] = []
var _next := 0
var _ui: AudioStreamPlayer
var _amb: AudioStreamPlayer
var _last := {}
var quiet := false
var _loops := {}
func _ready() -> void:
	quiet = DisplayServer.get_name() == "headless"
	if quiet: return
	for f in ResourceLoader.list_directory("res://assets/sfx"):
		if f.ends_with(".wav"): _lib[StringName(f.get_basename())] = load("res://assets/sfx/" + f)
	for i in 36:
		var p := AudioStreamPlayer3D.new()
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; p.unit_size = 9.0; p.max_db = 3.0
		p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(p); _pool.append(p)
	_ui = AudioStreamPlayer.new(); _ui.max_polyphony = 4; add_child(_ui)
	_amb = AudioStreamPlayer.new(); add_child(_amb)
	for n in [&"rain", &"wind"]: _loops[n] = AudioStreamPlayer.new(); add_child(_loops[n]); _loops[n].stream = _looped(n); _loops[n].volume_db = -80.0
	Settings.changed.connect(func(k): if k == &"vol_sfx": _amb.volume_db = linear_to_db(maxf(Settings.g(&"vol_sfx"), 0.001)) - 16.0)
func _pick(n: StringName) -> AudioStream:
	if VARIANTS.has(n): n = StringName(str(n) + str(randi() % int(VARIANTS[n])))
	return _lib.get(n)
func play(n: StringName, pos: Vector3, pitch := 1.0, gain := 0.0) -> void:
	if quiet: return
	var s := _pick(n)
	if s == null: return
	var cam := get_viewport().get_camera_3d()
	var far: float = LOUD.get(n, 180.0 if str(n).begins_with("shot") else 60.0)
	if cam and cam.global_position.distance_to(pos) > far + (70.0 if cam.fov < 40.0 else 0.0): return
	var t := Time.get_ticks_msec()
	if t - int(_last.get(n, -100)) < 25: return
	_last[n] = t
	var p := _pool[_next]; _next = (_next + 1) % _pool.size()
	p.stream = s; p.global_position = pos; p.max_distance = far + 80.0
	p.pitch_scale = pitch * randf_range(0.94, 1.06)
	p.volume_db = float(GAIN.get(n, 0.0)) + gain + linear_to_db(maxf(Settings.g(&"vol_sfx"), 0.001))
	p.play()
func ui(n: StringName) -> void:
	if quiet or not _lib.has(n): return
	_ui.stream = _lib[n]; _ui.volume_db = linear_to_db(maxf(Settings.g(&"vol_ui"), 0.001)) - 4.0; _ui.play()
func _looped(n: StringName) -> AudioStreamWAV:
	if not _lib.has(n): return null
	var s: AudioStreamWAV = _lib[n].duplicate(); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_end = s.data.size() / 2
	return s
## Rain and wind loops, 0..1 and 0..2. Called every frame by Atmosphere.
func weather(rain: float, wind: float) -> void:
	if quiet: return
	for a in [[&"rain", rain * .55], [&"wind", maxf(0.0, wind - .3) * .26]]:
		var p: AudioStreamPlayer = _loops[a[0]]; var v: float = a[1] * float(Settings.g(&"vol_sfx"))
		if v < .01 or not Match.running: p.stop(); continue
		p.volume_db = linear_to_db(v); if not p.playing: p.play()
func thunder() -> void:
	if quiet or not Match.running: return
	var p := AudioStreamPlayer.new(); p.stream = _lib.get(&"thunder%d" % (randi() % 2)); p.pitch_scale = randf_range(.85, 1.1); p.volume_db = linear_to_db(maxf(Settings.g(&"vol_sfx"), .001)) - randf_range(3.0, 10.0); add_child(p); p.finished.connect(p.queue_free); p.play()
func fire(parent: Node3D, at: Vector3) -> void:
	if quiet or not _lib.has(&"fire_loop"): return
	var p := AudioStreamPlayer3D.new(); p.stream = _looped(&"fire_loop"); p.unit_size = 3.0; p.max_distance = 32.0; p.volume_db = -5.0 + linear_to_db(maxf(Settings.g(&"vol_sfx"), .001)); parent.add_child(p); p.position = at; p.play(randf() * 2.0)
func ambience(on: bool) -> void:
	if quiet or not _lib.has(&"ambience"): return
	if not on: for n in _loops: _loops[n].stop()
	if not on: _amb.stop(); return
	var s: AudioStreamWAV = _lib[&"ambience"].duplicate(); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_end = s.data.size() / 2
	_amb.stream = s; _amb.volume_db = linear_to_db(maxf(Settings.g(&"vol_sfx"), 0.001)) - 16.0; _amb.play()
