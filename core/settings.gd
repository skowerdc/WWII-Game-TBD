extends Node
## Player settings, saved to user://settings.cfg. Read values anywhere, listen to `changed`.
signal changed(key: StringName)
const PATH := "user://settings.cfg"
const QUALITY_NAME := ["Potato", "Low", "Medium", "High", "Ultra"]
var v := {
	&"quality": 2, &"gore": true, &"ink": 1.0, &"resolution": 1.0, &"daytime": 0, &"weather": 0, &"sens_hip": 1.0, &"sens_ads": 0.7, &"sens_scope": 0.45, &"sens_command": 1.0,
	&"invert_y": false, &"ads_toggle": false, &"crouch_toggle": true, &"sprint_toggle": false, &"fov": 70.0,
	&"vol_master": 0.8, &"vol_sfx": 1.0, &"vol_ui": 0.8, &"vol_music": 0.6, &"auto_update": true, &"vsync": true, &"fullscreen": true, &"fps_cap": 0, &"show_fps": false,
	&"hit_markers": false, &"headshot_sound": false, &"kill_feed": false, &"camera_shake": 1.0, &"ads_reticle": true, &"reticle_scale": 1.0,
}
const ACTIONS := {  ## action: [label, default]. "m1" style = mouse button
	&"move_forward": ["Move forward", KEY_W], &"move_back": ["Move back", KEY_S], &"move_left": ["Move left", KEY_A], &"move_right": ["Move right", KEY_D],
	&"sprint": ["Sprint", KEY_SHIFT], &"crouch": ["Crouch", KEY_C], &"jump": ["Jump or vault", KEY_SPACE],
	&"fire": ["Fire", "m1"], &"ads": ["Aim down sights", "m2"], &"reload": ["Reload", KEY_R], &"shoulder": ["Swap shoulder", KEY_Q],
	&"primary": ["Main weapon", KEY_1], &"sidearm": ["Pistol", KEY_2], &"next_weapon": ["Switch weapon", "m4"],
	&"skill_1": ["Skill 1", KEY_3], &"skill_2": ["Skill 2", KEY_4], &"hq_menu": ["HQ radio menu", KEY_TAB], &"drop_in": ["Take control / back to command", KEY_F],
	&"radio_yes": ["Radio: yes", KEY_Y], &"radio_no": ["Radio: no", KEY_N], &"pause": ["Pause", KEY_ESCAPE], &"help": ["Goals and controls", KEY_F1],
	&"cmd_attack": ["Command: attack move", KEY_A], &"cmd_hold": ["Command: hold", KEY_H], &"cmd_auto": ["Command: back to automatic", KEY_G], &"cmd_base": ["Command: go to base", KEY_SPACE],
}
## Gamepad layout (Steam Deck). Buttons by JoyButton, axes as [JoyAxis, sign].
const PAD := {
	&"move_forward": [JOY_AXIS_LEFT_Y, -1], &"move_back": [JOY_AXIS_LEFT_Y, 1], &"move_left": [JOY_AXIS_LEFT_X, -1], &"move_right": [JOY_AXIS_LEFT_X, 1],
	&"look_up": [JOY_AXIS_RIGHT_Y, -1], &"look_down": [JOY_AXIS_RIGHT_Y, 1], &"look_left": [JOY_AXIS_RIGHT_X, -1], &"look_right": [JOY_AXIS_RIGHT_X, 1],
	&"fire": [JOY_AXIS_TRIGGER_RIGHT, 1], &"ads": [JOY_AXIS_TRIGGER_LEFT, 1],
	&"sprint": JOY_BUTTON_LEFT_STICK, &"crouch": JOY_BUTTON_B, &"jump": JOY_BUTTON_A, &"reload": JOY_BUTTON_X, &"shoulder": JOY_BUTTON_RIGHT_STICK,
	&"skill_1": JOY_BUTTON_LEFT_SHOULDER, &"skill_2": JOY_BUTTON_RIGHT_SHOULDER, &"hq_menu": JOY_BUTTON_BACK, &"drop_in": JOY_BUTTON_Y,
	&"next_weapon": JOY_BUTTON_DPAD_RIGHT, &"radio_yes": JOY_BUTTON_DPAD_UP, &"radio_no": JOY_BUTTON_DPAD_DOWN, &"pause": JOY_BUTTON_START}
var binds := {}
func _init() -> void:
	for a in ACTIONS: binds[a] = ACTIONS[a][1]
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k in v: v[k] = c.get_value("settings", k, v[k])
		for a in binds: binds[a] = c.get_value("binds", a, binds[a])
	for a in binds: _apply_bind(a)
	for a in PAD: if not binds.has(a): _add_pad(a)
func _ready() -> void:
	if not FileAccess.file_exists(PATH):   # first start: guess a sensible quality from the graphics card
		var gpu := RenderingServer.get_video_adapter_name().to_lower()
		if gpu.contains("rtx") or gpu.contains("radeon rx"): v[&"quality"] = 4
		elif gpu.contains("vangogh") or gpu.contains("custom gpu") or gpu.contains("intel") or gpu.contains("llvmpipe"): v[&"quality"] = 1
	apply_display()
func g(k: StringName): return v[k]
func put(k: StringName, val) -> void:
	v[k] = val; save()
	if k in [&"vsync", &"fullscreen", &"fps_cap", &"vol_master"]: apply_display()
	changed.emit(k)
func rebind(action: StringName, event: InputEvent) -> void:
	if event is InputEventKey: binds[action] = event.physical_keycode if event.physical_keycode else event.keycode
	elif event is InputEventMouseButton: binds[action] = "m%d" % event.button_index
	_apply_bind(action); save(); changed.emit(&"binds")
func reset_binds() -> void:
	for a in ACTIONS: binds[a] = ACTIONS[a][1]; _apply_bind(a)
	save(); changed.emit(&"binds")
func bind_text(action: StringName) -> String:
	var b = binds[action]
	if b is String: return {"m1":"Left mouse","m2":"Right mouse","m3":"Middle mouse","m4":"Wheel up","m5":"Wheel down"}.get(b, "Mouse " + b.substr(1))
	return OS.get_keycode_string(b)
func _apply_bind(a: StringName) -> void:
	if not InputMap.has_action(a): InputMap.add_action(a, 0.3)
	InputMap.action_erase_events(a)
	var b = binds[a]; var e: InputEvent
	if b is String: e = InputEventMouseButton.new(); e.button_index = int(b.substr(1))
	else: e = InputEventKey.new(); e.physical_keycode = b
	InputMap.action_add_event(a, e)
	_add_pad(a)
func _add_pad(a: StringName) -> void:
	if not InputMap.has_action(a): InputMap.add_action(a, 0.15)
	if not PAD.has(a): return
	var p = PAD[a]; var e: InputEvent
	if p is Array: e = InputEventJoypadMotion.new(); e.axis = p[0]; e.axis_value = p[1]
	else: e = InputEventJoypadButton.new(); e.button_index = p
	e.device = -1; InputMap.action_add_event(a, e)
func save() -> void:
	var c := ConfigFile.new()
	for k in v: c.set_value("settings", k, v[k])
	for a in binds: c.set_value("binds", a, binds[a])
	c.save(PATH)
func apply_display() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v[&"vol_master"], 0.0001)))
	if DisplayServer.get_name() == "headless": return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v[&"vsync"] else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = v[&"fps_cap"]
	if not "windowed" in OS.get_cmdline_user_args(): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if v[&"fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED)
