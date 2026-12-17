extends Node
## Anonymous play stats for slowsundaygames.com, as every Slow Sunday game sends them: how long the game ran and had the
## focus, and the milestones reached (achievements, the stages of STAGES, the end of the free part, buying), each a JSON
## POST to <base>play.php. Every copy on a computer reports, from the website, itch, Steam or the Steam demo
## (`channel()`, itch's told apart from the website's by the ITCH_MARKER file its download carries); phones never do,
## nor the editor or the tests unless --play-stats-url=<address> is given. The only id is a one-way code of a random key
## kept in play.cfg for this alone. Nothing is sent or counted while the player has "Share anonymous play stats" off,
## and turning it off drops whatever was waiting.

const EVERY := 300.0
const MAX_SECONDS := 3600
const MAX_GAP_USEC := 10_000_000
const MAX_MILESTONES := 50
const REQUEST_SECONDS := 20.0
## The longest the game waits on closing for its last report's answer.
const LAST_WAIT := 2.0
## The file the release tool puts beside the game in itch.io's download: beside the executable, or beside the Mac app.
const ITCH_MARKER := "itch.txt"
## The points every player passes, in the order they pass them: a game begun, the first fish, the first fish sold, then
## each chapter after the first (`stage_reached`).
const STAGES := ["01-new-game", "02-first-catch", "03-first-sale", "04-rocky-shore", "05-lake-and-bay", "06-capri", "07-the-deep"]

## This game's id on the server.
var game: String = ProjectSettings.get_setting("slowsunday/store_game", "")
## The server's address, ending in a slash.
var base_url := stats_url()
## Where the player's key and the milestones already accepted are kept.
var cache_path := "user://play.cfg"
## Sends one report and answers done(status), with 0 when the server cannot be reached; the tests swap in a fake one.
var send: Callable = _post
## Whether the player shares play stats; the tests swap in their own.
var allowed := func() -> bool: return Settings.play_stats
## Whether this copy reports at all, set once at the start by `active_here()`.
var active := false
## Seconds `last_report()` waits at most; the tests shorten it.
var last_wait := LAST_WAIT

var _seconds := 0.0
var _focused := 0.0
var _last_tick := 0
var _has_focus := true
var _start_pending := true
var _sending := false
var _pending: Array[String] = []
## The milestones the server has accepted, read from cache_path the first time they are needed.
var _accepted: Variant = null


func _ready() -> void:
	# A paused game still counts as played.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	if active_here():
		begin()


## Starts counting and reporting: the milestones the saves and the store already show, a first report at once, and
## then one every EVERY seconds.
func begin() -> void:
	active = true
	_last_tick = Time.get_ticks_usec()
	set_process(true)
	Settings.changed.connect(_on_settings_changed)
	FullGame.changed.connect(_note_bought)
	Saves.saved.connect(func() -> void: note_game(Game.state))
	for n in range(1, Saves.SLOTS + 1):
		note_game(Saves.slot_data(n))
	_note_bought()
	var timer := Timer.new()
	timer.wait_time = EVERY
	timer.ignore_time_scale = true
	timer.timeout.connect(report)
	add_child(timer)
	timer.start()
	report()


## Whether this copy reports: every computer's export, and the editor or a test run only when given an address.
static func active_here(has: Callable = OS.has_feature, url := override_url()) -> bool:
	if has.call("android") or has.call("ios") or has.call("web"):
		return false
	if has.call("editor") or has.call("debug"):
		return url != ""
	return true


## The address given by --play-stats-url=<address>, or "".
static func override_url() -> String:
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--play-stats-url="):
			return arg.trim_prefix("--play-stats-url=")
	return ""


## The server's address: --play-stats-url=<address>, else the store's (which --store-url=<address> changes).
static func stats_url() -> String:
	var url := override_url()
	if url == "":
		url = WebStore.store_url()
	return url if url.ends_with("/") else url + "/"


## Where this copy came from: itch for the website's build downloaded from itch.io, which `marker` finds beside the
## game, else by the features its export was given. An itch copy is noted in `cfg_path`, so it stays one after an update
## replaces its files without the marker.
static func channel(has: Callable = OS.has_feature, marker: Callable = itch_marker_found, cfg_path := "user://play.cfg") -> String:
	if has.call("web_store"):
		var cfg := ConfigFile.new()
		cfg.load(cfg_path)
		if cfg.get_value("play", "channel", "") == "itch":
			return "itch"
		if marker.call():
			cfg.set_value("play", "channel", "itch")
			cfg.save(cfg_path)
			return "itch"
		return "website"
	if has.call("demo"):
		return "steam_demo"
	return "steam"


## Whether this copy's download carries ITCH_MARKER.
static func itch_marker_found() -> bool:
	return itch_marker_beside(OS.get_executable_path(), OS.has_feature("macos"))


## Whether ITCH_MARKER is beside the executable at `exe`, or for a Mac app (`mac`) beside the .app, which holds the
## executable in Contents/MacOS.
static func itch_marker_beside(exe: String, mac: bool) -> bool:
	var folder := exe.get_base_dir()
	if FileAccess.file_exists(folder.path_join(ITCH_MARKER)):
		return true
	return mac and FileAccess.file_exists(folder.get_base_dir().get_base_dir().get_base_dir().path_join(ITCH_MARKER))


## This copy's channel, an itch copy noted in this node's cache_path.
func here() -> String:
	return channel(OS.has_feature, itch_marker_found, cache_path)


## The one-way code that stands for this copy: the SHA-256 of "play|" and a random key made once and kept.
func player() -> String:
	var cfg := ConfigFile.new()
	cfg.load(cache_path)
	var key := str(cfg.get_value("play", "key", ""))
	if key.length() != 64 or not key.is_valid_hex_number():
		# The trimmed Windows engine has no Crypto class, so the bytes come straight from the system.
		key = OS.get_entropy(32).hex_encode()
		cfg.set_value("play", "key", key)
		cfg.save(cache_path)
	return ("play|" + key).sha256_text()


## Queues a milestone for the next report, unless the server has it already.
func reach(milestone: String) -> void:
	if not active or not allowed.call() or milestone in _pending or milestone in _sent():
		return
	_pending.append(milestone)


## Queues an achievement the player has earned.
func reach_achievement(id: String) -> void:
	reach(achievement(id))


## Queues every milestone a real game shows: its achievements, its stages and the end of the free part.
func note_game(state: Dictionary) -> void:
	if not active or not Awards.may_send():
		return
	for milestone in milestones_of(state, here()):
		reach(milestone)


## An achievement's milestone: its id lowercased, with anything but letters, digits, _ and - turned into _.
static func achievement(id: String) -> String:
	var out := ""
	for c in id.to_lower():
		out += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "_" or c == "-" else "_"
	return "ach:" + out


## The milestones a game as saved has reached, for a copy from `from`.
static func milestones_of(state: Dictionary, from: String) -> Array[String]:
	var out: Array[String] = []
	if state.is_empty():
		return out
	for id in state.get("achievements", []):
		out.append(achievement(str(id)))
	for i in STAGES.size():
		if stage_reached(i + 1, state):
			out.append("stage:" + STAGES[i])
	if state.get("demo_done", false):
		if from == "steam_demo":
			out.append("demo_end")
		elif from in ["website", "itch"]:
			out.append("trial_end")
	return out


## Whether a game has reached the stage numbered `stage` in STAGES.
static func stage_reached(stage: int, state: Dictionary) -> bool:
	var stats: Dictionary = state.get("stats", {})
	match stage:
		1:
			return true
		2:
			return not (state.get("logbook", {}) as Dictionary).is_empty()
		3:
			var delivered: bool = (state.get("clients", {}) as Dictionary).values().any(func(steps: Variant) -> bool: return int(steps) > 0)
			return int(stats.get("sold", 0)) > 0 or int(stats.get("orders", 0)) > 0 or delivered
	return int(state.get("chapter", 1)) >= stage - 2


## Sends what has added up since the last accepted report, unless one is on its way or the player has it off.
func report() -> void:
	if not active or _sending or not allowed.call():
		return
	var seconds := mini(int(_seconds), MAX_SECONDS)
	var focused := mini(int(_focused), seconds)
	var milestones := _pending.slice(0, MAX_MILESTONES)
	var body := {
		"game": game, "channel": here(), "player": player(),
		"version": str(ProjectSettings.get_setting("application/config/version", "")),
		"start": _start_pending, "seconds": seconds, "focused": focused, "milestones": milestones,
	}
	_sending = true
	send.call(body, func(code: int) -> void:
		_sending = false
		if code != 200:
			return
		_start_pending = false
		_seconds = maxf(_seconds - seconds, 0.0)
		_focused = maxf(_focused - focused, 0.0)
		_mark_sent(milestones))


## Sends what is left as the game closes and returns once the server answers, or after last_wait seconds without an
## answer, so a game that cannot reach the server still closes at once.
func last_report() -> void:
	if not active or not allowed.call():
		return
	report()
	var until := Time.get_ticks_msec() + int(last_wait * 1000.0)
	while _sending and Time.get_ticks_msec() < until:
		await get_tree().process_frame


## Adds the real time since the last tick, `now` in microseconds; a longer gap than MAX_GAP_USEC is the computer asleep.
func tick(now: int) -> void:
	var gap := now - _last_tick
	_last_tick = now
	if gap <= 0 or gap > MAX_GAP_USEC or not allowed.call():
		return
	var seconds := gap / 1_000_000.0
	_seconds = minf(_seconds + seconds, MAX_SECONDS)
	if _has_focus:
		_focused = minf(_focused + seconds, MAX_SECONDS)


## Drops everything waiting to be sent.
func forget() -> void:
	_pending.clear()
	_seconds = 0.0
	_focused = 0.0


func _process(_delta: float) -> void:
	tick(Time.get_ticks_usec())


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_IN:
			_has_focus = true
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			_has_focus = false
		NOTIFICATION_WM_CLOSE_REQUEST:
			report()


func _on_settings_changed() -> void:
	if not allowed.call():
		forget()


func _note_bought() -> void:
	if FullGame.website() and FullGame.owned():
		reach("bought")


func _sent() -> Array:
	if _accepted == null:
		var cfg := ConfigFile.new()
		cfg.load(cache_path)
		_accepted = Array(cfg.get_value("play", "sent", []))
	return _accepted


func _mark_sent(milestones: Array) -> void:
	if milestones.is_empty():
		return
	var sent := _sent()
	for milestone in milestones:
		_pending.erase(milestone)
		if not milestone in sent:
			sent.append(milestone)
	var cfg := ConfigFile.new()
	cfg.load(cache_path)
	cfg.set_value("play", "sent", sent)
	cfg.save(cache_path)


func _post(body: Dictionary, done: Callable) -> void:
	var http := HTTPRequest.new()
	http.timeout = REQUEST_SECONDS
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, _data: PackedByteArray) -> void:
		http.queue_free()
		done.call(code if result == HTTPRequest.RESULT_SUCCESS else 0))
	if http.request(base_url + "play.php", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		http.queue_free()
		done.call(0)
