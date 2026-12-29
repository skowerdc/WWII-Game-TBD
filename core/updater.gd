class_name Updater
extends Node
## Keeps the game current. At startup it looks for a newer BootsAndBrass-<version>-Windows.zip beside the game and in the project folder on Google Drive,
## then asks GitHub for the newest release. Anything newer is checked, swapped in, and the game starts again.
## Windows lets a running program be renamed, so no helper program is needed: old file aside, new file in its place, restart.
## Everything that goes wrong (no internet, read-only folder, broken download) simply ends in starting the version that is there.
signal state(text: String, part: float)          ## what to show; part 0..1, or below 0 when there is no bar
signal done                                      ## no update: carry on
const FEED := "https://api.github.com/repos/skowerdc/WWII-Game-TBD/releases/latest"
const HOME := "https://github.com/skowerdc/WWII-Game-TBD/releases/download/"
const ASSET := {"Windows": ["Windows.zip", "BootsAndBrass.exe"], "Linux": ["Linux.zip", "BootsAndBrass.x86_64"]}
const DRIVE := "/My Drive/WWII Game"            ## on whatever letter Google Drive uses
const PATIENCE := 5.0                            ## seconds to wait for an answer before giving up
var _http: HTTPRequest
var _over := false
var _part := false
var _version := ""
var _hash := ""
var _file := ""
var _size := 1
var _task := -1
var _result := ""

static func exe() -> String: return OS.get_executable_path()
static func allowed() -> bool: return OS.has_feature("template") and ASSET.has(OS.get_name()) and Settings.g(&"auto_update") and not "--no-update" in OS.get_cmdline_user_args()
## 0.10.0 is newer than 0.9.3
static func newer(a: String, b: String) -> bool:
	var x := a.trim_prefix("v").split("."); var y := b.trim_prefix("v").split(".")
	for i in 3:
		var p := int(x[i]) if i < x.size() else 0; var q := int(y[i]) if i < y.size() else 0
		if p != q: return p > q
	return false
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not allowed(): _finish.call_deferred(); return
	for f in [exe() + ".old", OS.get_user_data_dir().path_join("update.zip")]: if FileAccess.file_exists(f): DirAccess.remove_absolute(f)      # left over from the last update
	if _in_folder(): _part = false; state.emit("Installing version %s" % _version, -1.0); _task = WorkerThreadPool.add_task(_unpack); return
	_ask(FEED, _on_feed, PATIENCE)
## A newer build waiting in a folder. The newest one wins.
func _in_folder() -> bool:
	var dirs := [exe().get_base_dir(), exe().get_base_dir().get_base_dir()]; var best: String = ProjectSettings.get_setting("application/config/version"); var at := ""
	if OS.get_name() == "Windows": for c in "DEFGHIJKLMNOPQRSTUVWXYZ": var d := c + ":" + DRIVE; if DirAccess.dir_exists_absolute(d): dirs.append(d)
	var rx := RegEx.create_from_string("^BootsAndBrass-(\\d+(?:\\.\\d+){1,2})-" + str(ASSET[OS.get_name()][0]).replace(".", "\\.") + "$")
	for d in dirs:
		for f in DirAccess.get_files_at(d): var m := rx.search(f); if m and newer(m.get_string(1), best): best = m.get_string(1); at = str(d).path_join(f)
	if at == "" or not _can_write(): return false
	_version = best; _file = at; _hash = ""; return true
func _ask(url: String, cb: Callable, limit: float, to := "") -> void:
	if _http: _http.queue_free()
	_http = HTTPRequest.new(); _http.timeout = limit; _http.use_threads = true; _http.max_redirects = 6; if to: _http.download_file = to; _http.download_chunk_size = 1 << 18
	add_child(_http); _http.request_completed.connect(cb)
	var p := OS.get_environment("HTTPS_PROXY").trim_prefix("http://"); if p.contains(":"): _http.set_https_proxy(p.get_slice(":", 0), int(p.get_slice(":", 1)))
	if _http.request(url, ["User-Agent: BootsAndBrass", "Accept: application/vnd.github+json" if to == "" else "Accept: application/octet-stream"]) != OK: _finish()
func _on_feed(res: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if _over or res != HTTPRequest.RESULT_SUCCESS or code != 200: _finish(); return
	var j = JSON.parse_string(body.get_string_from_utf8())
	if not j is Dictionary or not j.get("assets") is Array: _finish(); return
	_version = str(j.get("tag_name", "")).trim_prefix("v")
	if not newer(_version, ProjectSettings.get_setting("application/config/version")): _finish(); return
	for a in j.assets:
		var url := str(a.get("browser_download_url", ""))
		if not str(a.get("name", "")).ends_with(ASSET[OS.get_name()][0]) or not url.begins_with(HOME): continue
		_hash = str(a.get("digest", "")).trim_prefix("sha256:"); _size = maxi(1, int(a.get("size", 1)))
		if _hash.length() != 64 or not _can_write(): break
		_file = OS.get_user_data_dir().path_join("update.zip"); _part = true; state.emit("Downloading version %s" % _version, 0.0)
		_ask(url, _on_file, 0.0, _file); return
	_finish()
## The game's own folder must allow the swap.
func _can_write() -> bool:
	var p := exe() + ".new"; var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null: return false
	f.close(); DirAccess.remove_absolute(p); return true
func _process(_dt: float) -> void:
	if _part and _http: state.emit("Downloading version %s" % _version, clampf(float(_http.get_downloaded_bytes()) / _size, 0.0, 1.0))
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1
		if _result == "ok": _swap()
		else: push_warning("Update not installed: " + _result); _finish()
func _on_file(res: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	_part = false
	if _over: return
	if res != HTTPRequest.RESULT_SUCCESS or code != 200: _finish(); return
	state.emit("Installing version %s" % _version, -1.0); _task = WorkerThreadPool.add_task(_unpack)
## Runs beside the game. A download must be exactly what GitHub lists; every file must be a real program of full size.
func _unpack() -> void:
	if _hash and FileAccess.get_sha256(_file) != _hash: _result = "the download is damaged"; return
	var z := ZIPReader.new(); if z.open(_file) != OK: _result = "cannot open the download"; return
	var name_: String = ASSET[OS.get_name()][1]
	if not name_ in z.get_files(): _result = "no game file inside"; z.close(); return
	var data := z.read_file(name_); z.close(); var f := FileAccess.open(exe() + ".new", FileAccess.WRITE)
	if data.size() < 1 << 20 or not data.slice(0, 2).get_string_from_ascii() in ["MZ", "\u007fE"]: _result = "that is not the game"; return
	if f == null or not f.store_buffer(data): _result = "cannot write the new file"; return
	f.close(); _result = "ok" if FileAccess.get_size(exe() + ".new") == data.size() else "the new file is incomplete"
func _swap() -> void:
	var e := exe(); DirAccess.remove_absolute(e + ".old") if FileAccess.file_exists(e + ".old") else OK
	if DirAccess.rename_absolute(e, e + ".old") != OK: DirAccess.remove_absolute(e + ".new"); _finish(); return
	if DirAccess.rename_absolute(e + ".new", e) != OK: DirAccess.rename_absolute(e + ".old", e); _finish(); return      # put the old one back
	if OS.get_name() != "Windows": FileAccess.set_unix_permissions(e, 493)
	state.emit("Starting version %s" % _version, 1.0)
	var args := OS.get_cmdline_args(); var mine := OS.get_cmdline_user_args(); if mine: args.append("--"); args.append_array(mine)
	if OS.create_process(e, args) > 0: get_tree().quit()
	else: _finish()
## The player does not want to wait: stop and play what is there.
func skip() -> void:
	if _task >= 0: return
	if _http: _http.cancel_request()
	_part = false; _finish()
func busy() -> bool: return not _over and (_part or _task >= 0)
func _finish() -> void: if not _over: _over = true; done.emit()
