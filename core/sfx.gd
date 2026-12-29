extends Node
## Sound: pooled 3D voices, menus, weather, and the film score. Battle sounds are assets/sfx/*.wav; a trailing number means random variants.
## Far sounds arrive late, as they do in the open: about a third of a second for every hundred metres.
const LOUD := {&"explosion": 420.0, &"far": 520.0, &"farauto": 420.0, &"farboom": 700.0, &"tail": 260.0, &"step": 11.0, &"flesh": 34.0, &"gore": 40.0, &"ping": 45.0, &"whiz": 20.0, &"bolt": 22.0, &"clink": 30.0, &"rico": 70.0, &"hit_dirt": 45.0, &"hit_stone": 55.0, &"hit_wood": 50.0, &"draw": 14.0, &"dry": 12.0, &"launcher": 130.0}
const GAIN := {&"step": -21.0, &"whiz": -5.0, &"explosion": 7.0, &"farboom": -2.0, &"far": -5.0, &"farauto": -8.0, &"tail": -11.0, &"ping": -9.0, &"pain": -5.0, &"death": -3.0, &"clink": -9.0, &"rico": -9.0, &"flesh": -5.0, &"bolt": -7.0, &"draw": -10.0, &"hit_dirt": -6.0, &"hit_stone": -7.0, &"hit_wood": -5.0, &"power": -10.0, &"bandage": -6.0}
const GUN := {&"m1_garand": &"shot_us_rifle", &"g43": &"shot_de_rifle", &"kar98k": &"shot_de_rifle", &"m1_carbine": &"shot_carbine", &"bar": &"shot_bar", &"mg42": &"shot_mg42", &"m3_grease": &"shot_grease", &"mp40": &"shot_mp40", &"m1911a1": &"shot_us_pistol", &"p38": &"shot_de_pistol", &"m1903a4": &"shot_sniper", &"kar98k_zf": &"shot_sniper"}
const AUTO: Array[StringName] = [&"shot_bar", &"shot_mg42", &"shot_grease", &"shot_mp40"]
const RELOAD := {&"m1_garand": &"reload_clip", &"bar": &"reload_heavy", &"mg42": &"reload_belt", &"m3_grease": &"reload_mag", &"mp40": &"reload_mag", &"kar98k": &"reload_bolt", &"m1903a4": &"reload_bolt", &"kar98k_zf": &"reload_bolt", &"m1911a1": &"reload_pistol", &"p38": &"reload_pistol"}
const FAR := 85.0                    ## metres after which a shot is only a thud and an echo
const SOUND_SPEED := 343.0
var _lib := {}
var _count := {}                     ## name -> number of variants
var _pool: Array[AudioStreamPlayer3D] = []
var _rank: PackedFloat32Array = []
var _ui: AudioStreamPlayer
var _amb: AudioStreamPlayer
var _ring: AudioStreamPlayer
var _last := {}
var _late: Array = []                ## sounds still on their way: [time, name, position, pitch, gain]
var _bursts := {}                    ## shooter id -> [time of last round, position]
var quiet := false
var _loops := {}
var _muffle: AudioEffectLowPassFilter
var _deaf := 0.0
var _t := 0.0
func _ready() -> void:
	quiet = DisplayServer.get_name() == "headless"
	if quiet: return
	process_mode = Node.PROCESS_MODE_ALWAYS
	_buses()
	for f in ResourceLoader.list_directory("res://assets/sfx"):
		if not f.ends_with(".wav"): continue
		var n := f.get_basename(); _lib[StringName(n)] = load("res://assets/sfx/" + f)
		var bare := n.rstrip("0123456789")
		if bare != n and n.right(1).is_valid_int(): var k := StringName(n.left(-1)); _count[k] = maxi(_count.get(k, 0), int(n.right(1)) + 1)
	for i in 64:
		var p := AudioStreamPlayer3D.new(); p.bus = &"Battle"
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; p.max_db = 4.0; p.panning_strength = .85
		p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(p); _pool.append(p); _rank.append(0.0)
	_ui = AudioStreamPlayer.new(); _ui.max_polyphony = 4; add_child(_ui)
	_amb = AudioStreamPlayer.new(); _amb.bus = &"Battle"; add_child(_amb)
	_ring = AudioStreamPlayer.new(); add_child(_ring); _ring.stream = _whine()
	for n in [&"rain", &"wind"]: _loops[n] = AudioStreamPlayer.new(); _loops[n].bus = &"Battle"; add_child(_loops[n]); _loops[n].stream = _looped(n); _loops[n].volume_db = -80.0
	_score_setup()
	Settings.changed.connect(func(k): if k == &"vol_sfx": _amb.volume_db = _vol(&"vol_sfx") - 7.0)
func _vol(k: StringName) -> float: return linear_to_db(maxf(Settings.g(k), .001))
## One bus for the battle, pressed together like a film track so a barrage gets dense instead of clipping. One for the score.
func _buses() -> void:
	for n in ["Battle", "Score"]: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, n); AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	var b := AudioServer.get_bus_index(&"Battle"); var c := AudioEffectCompressor.new(); c.threshold = -15.0; c.ratio = 2.6; c.attack_us = 14000.0; c.release_ms = 140.0; c.gain = 2.0; AudioServer.add_bus_effect(b, c)
	_muffle = AudioEffectLowPassFilter.new(); _muffle.cutoff_hz = 9000.0; AudioServer.add_bus_effect(b, _muffle)
	var l := AudioEffectHardLimiter.new(); l.ceiling_db = -.6; AudioServer.add_bus_effect(0, l)
## The high tone in the ears after a shell lands too close.
func _whine() -> AudioStreamWAV:
	var w := AudioStreamWAV.new(); w.format = AudioStreamWAV.FORMAT_16_BITS; w.mix_rate = 22050; var d := PackedByteArray(); d.resize(22050 * 6)
	for i in 22050 * 3: var t := i / 22050.0; d.encode_s16(i * 2, int(9000.0 * exp(-t * 1.5) * minf(1.0, t * 12.0) * (sin(TAU * 3150.0 * t) + .4 * sin(TAU * 4720.0 * t))))
	w.data = d; return w

func play(n: StringName, pos: Vector3, pitch := 1.0, gain := 0.0) -> void:
	if quiet: return
	var cam := get_viewport().get_camera_3d(); var d := cam.global_position.distance_to(pos) if cam else 0.0
	if d > float(LOUD.get(n, 60.0)) * (1.4 if cam and cam.fov < 40.0 else 1.0): return
	if d > 30.0: _late.append([_t + d / SOUND_SPEED, n, pos, pitch, gain]); return
	_start(n, pos, pitch, gain)
func _start(n: StringName, pos: Vector3, pitch: float, gain: float) -> void:
	if _t - float(_last.get(n, -1.0)) < .012: return
	_last[n] = _t
	var s: AudioStream = _lib.get(StringName(str(n) + str(randi() % int(_count[n]))) if _count.has(n) else n)
	if s == null: return
	var cam := get_viewport().get_camera_3d(); var d := cam.global_position.distance_to(pos) if cam else 0.0
	var db := float(GAIN.get(n, 0.0)) + gain; var rank := db - 8.0 * log(maxf(1.0, d / 8.0))
	# a free voice, or the quietest one that matters less than this
	var pick := -1; var low := rank
	for i in _pool.size():
		if not _pool[i].playing: pick = i; break
		if _rank[i] < low: low = _rank[i]; pick = i
	if pick < 0: return
	var p := _pool[pick]; _rank[pick] = rank
	var big := String(n); var wide := 46.0 if big.begins_with("far") else (26.0 if n == &"explosion" or n == &"tail" else (15.0 if big.begins_with("shot") else 7.0))
	p.stream = s; p.global_position = pos; p.unit_size = wide; p.max_distance = 0.0; p.attenuation_filter_cutoff_hz = 3600.0
	p.pitch_scale = pitch * randf_range(.95, 1.05); p.volume_db = db + _vol(&"vol_sfx"); p.play()

## One round. Close by you hear the gun, far off only the thud rolling over the fields. Automatic fire leaves its echo when the burst ends.
func shot(who: Object, weapon: StringName, pos: Vector3, mine := false) -> void:
	heat += .02
	if quiet: return
	var n: StringName = GUN.get(weapon, weapon); var auto := n in AUTO
	var cam := get_viewport().get_camera_3d(); var d := cam.global_position.distance_to(pos) if cam else 0.0
	if not mine: heat += .05 * exp(-d / 45.0)
	if d > FAR * (1.6 if cam and cam.fov < 40.0 else 1.0): play(&"farauto" if auto else &"far", pos, 1.25 if n == &"shot_mg42" else 1.0)
	elif d > 30.0: _late.append([_t + d / SOUND_SPEED, n, pos, 1.0, -2.0])
	else: _start(n, pos, 1.0, 2.0 if mine else 0.0)
	if auto: _bursts[who.get_instance_id() if who else 0] = [_t, pos]
func reload(weapon: StringName, pos: Vector3, secs: float, mine := false) -> void:
	var n: StringName = RELOAD.get(weapon, &"reload_mag"); if not _lib.has(n): return
	play(n, pos, clampf(_lib[n].get_length() / maxf(secs, .5), .85, 1.3), -3.0 if mine else -9.0)
func boom(pos: Vector3) -> void:
	heat += .35
	if quiet: return
	var cam := get_viewport().get_camera_3d(); var d := cam.global_position.distance_to(pos) if cam else 0.0
	if d < 130.0: play(&"explosion", pos)
	if d > 90.0: play(&"farboom", pos)
	if d < 16.0 and is_instance_valid(Match.player_soldier): _deaf = maxf(_deaf, 1.0 - d / 20.0); _ring.volume_db = lerpf(-38.0, -25.0, _deaf) + _vol(&"vol_sfx"); _ring.play()

func ui(n: StringName) -> void:
	if quiet or not _lib.has(n): return
	_ui.stream = _lib[n]; _ui.volume_db = _vol(&"vol_ui") - 5.0; _ui.play()
func _looped(n: StringName) -> AudioStreamWAV:
	if not _lib.has(n): return null
	var s: AudioStreamWAV = _lib[n].duplicate(); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length() * s.mix_rate) - 1
	return s
## Rain and wind loops, 0..1 and 0..2. Called every frame by Atmosphere.
func weather(rain: float, wind: float) -> void:
	if quiet: return
	for a in [[&"rain", rain * .5], [&"wind", maxf(0.0, wind - .3) * .3]]:
		var p: AudioStreamPlayer = _loops[a[0]]; var v: float = a[1] * float(Settings.g(&"vol_sfx"))
		if v < .01 or not Match.running: p.stop(); continue
		p.volume_db = linear_to_db(v); if not p.playing: p.play()
func thunder() -> void:
	if quiet or not Match.running: return
	var p := AudioStreamPlayer.new(); p.bus = &"Battle"; p.stream = _lib.get(StringName("thunder%d" % (randi() % 3))); p.pitch_scale = randf_range(.8, 1.05); p.volume_db = _vol(&"vol_sfx") - randf_range(1.0, 8.0); add_child(p); p.finished.connect(p.queue_free); p.play()
func _attach(n: StringName, parent: Node3D, at: Vector3, unit: float, reach: float, db: float) -> AudioStreamPlayer3D:
	if quiet or not _lib.has(n): return null
	var p := AudioStreamPlayer3D.new(); p.bus = &"Battle"; p.stream = _looped(n); p.unit_size = unit; p.max_distance = reach; p.volume_db = db + _vol(&"vol_sfx"); parent.add_child(p); p.position = at; p.play(randf() * 2.0); return p
func fire(parent: Node3D, at: Vector3) -> void: _attach(&"fire_loop", parent, at, 3.0, 34.0, -4.0)
func engine(parent: Node3D) -> AudioStreamPlayer3D: return _attach(&"engine", parent, Vector3(0, 1, -2), 5.0, 75.0, -6.0)
func ambience(on: bool) -> void:
	if quiet: return
	_late.clear(); _bursts.clear(); heat = 0.0
	if not on:
		for n in _loops: _loops[n].stop()
		_amb.stop(); return
	_amb.stream = _looped(&"ambience"); _amb.volume_db = _vol(&"vol_sfx") - 7.0; _amb.play()

func _process(dt: float) -> void:
	heat = clampf(heat - dt * .10, 0.0, 1.0); _t += dt
	if quiet: return
	for i in range(_late.size() - 1, -1, -1):
		if _t >= _late[i][0]: var l: Array = _late[i]; _late.remove_at(i); _start(l[1], l[2], l[3], l[4])
	for id in _bursts.keys(): if _t - _bursts[id][0] > .15: play(&"tail", _bursts[id][1]); _bursts.erase(id)
	if _deaf > 0.0: _deaf = maxf(0.0, _deaf - dt / 3.2)
	_muffle.cutoff_hz = lerpf(9000.0, 420.0, pow(_deaf, .6))
	_score(dt)

# ---------------------------------------------------------------- the score
## Film rules: silence and a low tremolo while nothing happens, the driving theme only when a real fight is on, short brass calls for news.
var heat := 0.0                      ## how fierce the fighting around the listener is, 0..1
var _music := {}                     ## name -> AudioStreamPlayer
var _wish := {}                      ## name -> wanted loudness 0..1
var _now := {}
var _call: AudioStreamPlayer
var _calls := {}
var _rest := 12.0                    ## seconds of silence left
var _fight := false
var _calm := 0.0
var _duck := 0.0
func _score_setup() -> void:
	for n in [&"title", &"tension", &"battle", &"victory", &"defeat"]:
		var p := AudioStreamPlayer.new(); p.bus = &"Score"; p.stream = load("res://assets/music/%s.ogg" % n); (p.stream as AudioStreamOggVorbis).loop = n in [&"title", &"tension", &"battle"]; p.volume_db = -60.0; add_child(p); _music[n] = p; _wish[n] = 0.0; _now[n] = 0.0
	for n in [&"taken", &"lost", &"alarm"]: _calls[n] = load("res://assets/music/%s.ogg" % n)
	_call = AudioStreamPlayer.new(); _call.bus = &"Score"; add_child(_call)
	Events.view_changed.connect(func(m): if m == &"menu": title())
	Events.match_started.connect(func(): _only(&""); _rest = 9.0; _fight = false; _calm = 0.0)
	Events.match_over.connect(func(w, _r): _only(&"victory" if w == Match.player_side else &"defeat"))
	Events.point_captured.connect(func(_id, s): call_out(&"taken" if s == Match.player_side else &"lost"))
	Events.alert.connect(func(t: String, _p): if t.begins_with("HQ"): call_out(&"alarm"))
func title() -> void: if not quiet: _only(&"title")
func _only(n: StringName) -> void:
	for k in _wish: _wish[k] = 1.0 if k == n else 0.0
	if n != &"" and not _music[n].playing: _now[n] = .6; _music[n].play()
func call_out(n: StringName) -> void:
	if quiet or not Match.running: return
	_call.stream = _calls[n]; _call.volume_db = _vol(&"vol_music") - 10.0; _call.play(); _duck = 4.0
func _score(dt: float) -> void:
	if Match.running and not get_tree().paused:
		if heat > .42 and not _fight: _fight = true; _calm = 0.0
		elif _fight: _calm = _calm + dt if heat < .16 else 0.0
		if _calm > 14.0: _fight = false; _calm = 0.0; _rest = randf_range(18.0, 40.0)
		_rest -= dt
		_wish[&"battle"] = .75 if _fight else 0.0; _wish[&"tension"] = .7 if not _fight and _rest < 0.0 else 0.0
		if not _fight and _rest < -90.0: _rest = randf_range(25.0, 50.0)
	_duck = maxf(0.0, _duck - dt)
	for n in _music:
		var p: AudioStreamPlayer = _music[n]; var to: float = _wish[n] * (.45 if _duck > 0.0 else 1.0)
		_now[n] = move_toward(_now[n], to, dt * (.45 if to > _now[n] else .28))
		if _now[n] <= .001 and _wish[n] <= 0.0: if p.playing: p.stop()
		else:
			p.volume_db = linear_to_db(maxf(.0001, _now[n])) + _vol(&"vol_music") - (4.0 if Match.running else 2.0)
			if not p.playing and _wish[n] > 0.0 and (p.stream as AudioStreamOggVorbis).loop: p.play()
