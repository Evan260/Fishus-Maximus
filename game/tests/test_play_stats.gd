extends "res://tests/test_case.gd"
## Anonymous play stats: where a copy says it came from, the player's code, a report's fields and limits, the start
## flag, the setting that stops it all, milestones kept until the server accepts them, a computer asleep, the
## milestones a game has reached, and the wait for the last report as the game closes.

const P := preload("res://scripts/autoload/play_stats.gd")
const U := preload("res://scripts/autoload/updater.gd")
const CACHE := "user://test_play.cfg"
const STORE_CACHE := "user://test_play_store.cfg"

var _answer := 200
var _bodies: Array[Dictionary] = []
var _on := true


## A PlayStats that reports to a fake server answering _answer, with a cache of its own and _on as the setting.
func _stats(fresh := true) -> Node:
	if fresh:
		_forget(CACHE)
		_answer = 200
		_bodies.clear()
		_on = true
	var s: Node = P.new()
	s.game = "fishus"
	s.cache_path = CACHE
	s.active = true
	s.allowed = func() -> bool: return _on
	s.send = func(body: Dictionary, done: Callable) -> void:
		_bodies.append(body)
		done.call(_answer)
	return s


## A PlayStats in the tree whose fake server answers `after` seconds after a report, or never when it is negative.
func _answering_after(after: float) -> Node:
	var s := _stats()
	s.send = func(body: Dictionary, done: Callable) -> void:
		_bodies.append(body)
		if after >= 0.0:
			_tree().create_timer(after).timeout.connect(func() -> void: done.call(200))
	_tree().root.add_child(s)
	return s


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _forget(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _sent_on_disk() -> Array:
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	return cfg.get_value("play", "sent", [])


static func _features(list: Array) -> Callable:
	return func(feature: String) -> bool: return feature in list


## The server's rule for a milestone: 1 to 60 of a-z, 0-9, colon, underscore and dash, starting with a letter or digit.
static func _valid(m: String) -> bool:
	if m.length() < 1 or m.length() > 60:
		return false
	for i in m.length():
		var c := m[i]
		if not ((c >= "a" and c <= "z") or (c >= "0" and c <= "9") or (i > 0 and c in [":", "_", "-"])):
			return false
	return true


func test_the_channel_follows_the_export_and_the_itch_marker() -> void:
	_forget(CACHE)
	var none := func() -> bool: return false
	var marked := func() -> bool: return true
	check(P.channel(_features(["web_store"]), none, CACHE) == "website", "the website's build is the website's")
	check(P.channel(_features(["web_store"]), marked, CACHE) == "itch", "with itch.txt beside it, it is itch's")
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	check(cfg.get_value("play", "channel", "") == "itch", "and that is noted in play.cfg")
	check(P.channel(_features(["web_store"]), none, CACHE) == "itch", "so it stays itch's once an update has replaced its files")
	check(P.channel(_features(["windows"]), none, CACHE) == "steam", "a note in play.cfg makes only the website's build itch's")
	_forget(CACHE)
	check(P.channel(_features(["windows"]), marked, CACHE) == "steam" and not FileAccess.file_exists(CACHE),
		"a Steam copy with the file beside it stays Steam, and nothing is noted")
	check(P.channel(_features(["demo"]), marked, CACHE) == "steam_demo", "demo is the Steam demo")
	check(P.channel(_features(["windows", "pc"]), none, CACHE) == "steam", "anything else is Steam")
	check(P.channel() == "steam", "and this run counts as Steam")


func test_the_itch_marker_is_beside_the_game_or_the_mac_app() -> void:
	var folder := "user://.itch_marker_test"
	U.remove_tree(folder)
	var dir := ProjectSettings.globalize_path(folder)
	DirAccess.make_dir_recursive_absolute(dir.path_join("win"))
	DirAccess.make_dir_recursive_absolute(dir.path_join("mac/Fishus Maximus.app/Contents/MacOS"))
	var windows := dir.path_join("win/Fishus Maximus.exe")
	var mac := dir.path_join("mac/Fishus Maximus.app/Contents/MacOS/Fishus Maximus")
	check(not P.itch_marker_beside(windows, false) and not P.itch_marker_beside(mac, true), "no marker, no itch")
	FileAccess.open(dir.path_join("win/itch.txt"), FileAccess.WRITE).store_string("itch")
	check(P.itch_marker_beside(windows, false), "itch.txt beside the executable")
	FileAccess.open(dir.path_join("mac/itch.txt"), FileAccess.WRITE).store_string("itch")
	check(P.itch_marker_beside(mac, true), "itch.txt beside the Mac app, three folders up from its executable")
	check(not P.itch_marker_beside(mac, false), "which only a Mac looks for")
	U.remove_tree(folder)


func test_only_computers_report() -> void:
	for phone in ["android", "ios", "web"]:
		check(not P.active_here(_features([phone]), "http://localhost/"), "%s never reports" % phone)
	check(P.active_here(_features(["windows"]), ""), "an exported copy reports")
	check(not P.active_here(_features(["windows", "debug"]), ""), "a debug run does not")
	check(not P.active_here(_features(["windows", "editor", "debug"]), ""), "nor the editor")
	check(P.active_here(_features(["windows", "editor", "debug"]), "http://localhost/"), "unless given --play-stats-url")
	check(not P.active_here(), "and this test run does not")
	check(PlayStats.active == false, "so the game's own PlayStats is idle here")


func test_the_player_code_is_a_hash_of_a_kept_key() -> void:
	var s := _stats()
	var code: String = s.player()
	var cfg := ConfigFile.new()
	cfg.load(CACHE)
	var key := str(cfg.get_value("play", "key", ""))
	check(key.length() == 64 and key.is_valid_hex_number(), "the key is 64 hex characters: %s" % key)
	check(code == ("play|" + key).sha256_text(), "the code is the SHA-256 of play| and the key")
	check(code.length() == 64 and code == code.to_lower() and code.is_valid_hex_number(), "64 lower-case hex characters")
	check(s.player() == code, "asked again it is the same")
	s.free()
	var next := _stats(false)
	check(next.player() == code, "and the next run has the same code")
	next.free()
	var other := _stats()
	check(other.player() != code, "a new key makes another code")
	other.free()


func test_a_report_has_every_field_within_its_limits() -> void:
	var s := _stats()
	for i in 60:
		s.reach("stage:%02d-test" % i)
	s._seconds = 5000.0
	s._focused = 5000.0
	s.report()
	var b: Dictionary = _bodies[0]
	var keys := b.keys()
	keys.sort()
	check(keys == ["channel", "focused", "game", "milestones", "player", "seconds", "start", "version"], "the fields: %s" % [keys])
	check(b["game"] == "fishus" and b["channel"] == "steam", "this game and where it came from")
	check(b["player"] == s.player(), "the player's code")
	var version := str(b["version"])
	check(version == str(ProjectSettings.get_setting("application/config/version")) and version.length() <= 20
		and version != "" and Array(version.split("")).all(func(c: String) -> bool: return c in "0123456789.+-" or (c.to_lower() >= "a" and c.to_lower() <= "z")),
		"the game's version, as the server allows: %s" % version)
	check(b["start"] is bool and b["seconds"] is int and b["focused"] is int, "start is a bool, the times whole seconds")
	check(b["seconds"] == P.MAX_SECONDS and b["focused"] == P.MAX_SECONDS, "time past an hour is cut to an hour")
	check(b["milestones"].size() == P.MAX_MILESTONES and b["milestones"][0] == "stage:00-test", "at most 50 milestones, oldest first")
	var text := JSON.stringify(b)
	check(text.contains("\"seconds\":3600,") and text.contains("\"start\":true"), "sent as JSON numbers and booleans: %s" % text)
	s.report()
	check(_bodies[1]["milestones"].size() == 10, "the rest go with the next report")
	s._seconds = 30.0
	s._focused = 50.0
	s.report()
	check(_bodies[2]["focused"] == 30, "focused is never more than seconds")
	s.free()


func test_start_stays_true_until_a_report_is_accepted() -> void:
	var s := _stats()
	s._seconds = 100.0
	_answer = 0
	s.report()
	_answer = 500
	s.report()
	check(is_equal_approx(s._seconds, 100.0), "time not yet accepted keeps adding up")
	_answer = 200
	s.report()
	s.report()
	var starts := _bodies.map(func(b: Dictionary) -> bool: return b["start"])
	check(starts == [true, true, true, false], "start is true until the server takes a report: %s" % [starts])
	check(_bodies[2]["seconds"] == 100 and _bodies[3]["seconds"] == 0, "and the time it took is not sent again")
	s.free()


func test_turning_it_off_sends_nothing_and_drops_what_waits() -> void:
	var s := _stats()
	s.reach("ach:first_fish")
	s._seconds = 50.0
	s._focused = 40.0
	_on = false
	s._on_settings_changed()
	check(s._pending.is_empty() and s._seconds == 0.0 and s._focused == 0.0, "turning it off drops what was waiting")
	s.reach("stage:01-new-game")
	s._last_tick = 1_000_000
	s.tick(4_000_000)
	s.report()
	s._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(_bodies.is_empty(), "nothing is sent while it is off")
	check(s._pending.is_empty() and s._seconds == 0.0, "and nothing is counted or queued to send later")
	_on = true
	s.report()
	check(_bodies.size() == 1 and _bodies[0]["seconds"] == 0 and _bodies[0]["milestones"].is_empty(), "turned on again, it starts from nothing")
	s.free()
	var kept := Settings.play_stats
	var plain: Node = P.new()
	plain.cache_path = CACHE
	plain.active = true
	plain.send = func(body: Dictionary, done: Callable) -> void:
		_bodies.append(body)
		done.call(200)
	_bodies.clear()
	Settings.play_stats = false
	plain.report()
	check(_bodies.is_empty(), "the player's setting is what it follows")
	Settings.play_stats = kept
	plain.free()


func test_the_setting_is_on_by_default_and_on_the_gameplay_tab() -> void:
	var defaults: Node = load("res://scripts/autoload/settings.gd").new()
	check(defaults.play_stats == true, "sharing play stats is on by default")
	defaults.free()
	var kept := Settings.play_stats
	var cfg := ConfigFile.new()
	cfg.set_value("play", "play_stats", false)
	Settings.read_from(cfg)
	check(Settings.play_stats == false, "an Off is read back from the settings file")
	Settings.play_stats = true
	var out := ConfigFile.new()
	Settings.write_to(out)
	check(out.get_value("play", "play_stats") == true, "and kept in it")
	for c in Nav.ui.get_children():
		c.free()
	var tab_kept: String = SettingsPanel.tab
	SettingsPanel.tab = "Gameplay"
	SettingsPanel.open()
	var page: Control = Nav.ui.get_node("Window").find_child("Gameplay", true, false)
	var row: Control = page.get_node_or_null("play_stats")
	var note: Label = page.get_node_or_null("PlayStatsNote")
	check(row != null and row.get_child(0).text == "Share anonymous play stats" and row.get_child(1).text == "On", "Gameplay has the setting, On")
	check(note != null and note.get_index() == row.get_index() + 1
		and note.text == "Sends how long you play and how far you get, with nothing about who you are.", "with its line just under it")
	row.get_child(1).pressed.emit()
	page = Nav.ui.get_node("Window").find_child("Gameplay", true, false)
	check(Settings.play_stats == false and page.get_node("play_stats").get_child(1).text == "Off", "a click turns it off")
	Settings.play_stats = kept
	SettingsPanel.tab = tab_kept
	for c in Nav.ui.get_children():
		c.free()


func test_milestones_count_as_sent_only_after_a_200() -> void:
	var s := _stats()
	s.reach("ach:first_fish")
	s.reach("ach:first_fish")
	check(s._pending == ["ach:first_fish"], "a milestone waits once")
	_answer = 429
	s.report()
	check(s._pending == ["ach:first_fish"] and _sent_on_disk().is_empty(), "a refused report keeps it waiting")
	_answer = 200
	s.report()
	check(_bodies[1]["milestones"] == ["ach:first_fish"], "and it goes again with the next")
	check(s._pending.is_empty() and _sent_on_disk() == ["ach:first_fish"], "accepted, it is kept as sent")
	s.reach("ach:first_fish")
	check(s._pending.is_empty(), "so reaching it again sends nothing")
	s.free()
	var next := _stats(false)
	next.reach("ach:first_fish")
	next.reach("ach:logbook_10")
	check(next._pending == ["ach:logbook_10"], "nor in the next run")
	next.free()


func test_a_computer_asleep_is_not_counted() -> void:
	var s := _stats()
	s._last_tick = 1_000_000
	s.tick(3_000_000)
	s.tick(3_000_000 + 60_000_000)
	s.tick(4_000_000 + 60_000_000)
	check(is_equal_approx(s._seconds, 3.0) and is_equal_approx(s._focused, 3.0), "a minute asleep between two ticks is left out: %s" % s._seconds)
	s.tick(4_000_000 + 60_000_000 + P.MAX_GAP_USEC)
	check(is_equal_approx(s._seconds, 13.0), "ten seconds exactly still counts")
	s._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	s.tick(s._last_tick + 2_000_000)
	check(is_equal_approx(s._seconds, 15.0) and is_equal_approx(s._focused, 13.0), "time behind other windows counts as played, not focused")
	s._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	s._seconds = 3599.5
	s.tick(s._last_tick + 5_000_000)
	check(s._seconds == float(P.MAX_SECONDS), "time stops adding up at an hour")
	s.free()


func test_the_milestones_a_game_has_reached() -> void:
	check(P.milestones_of({}, "steam").is_empty(), "no game, no milestones")
	var state := Game.defaults()
	check(P.milestones_of(state, "steam") == ["stage:01-new-game"], "a new game has begun: %s" % [P.milestones_of(state, "steam")])
	state["achievements"] = ["first_fish"]
	state["logbook"] = {"mullet": {"count": 1, "best": 1.2}}
	check(P.milestones_of(state, "steam") == ["ach:first_fish", "stage:01-new-game", "stage:02-first-catch"], "the first fish: %s" % [P.milestones_of(state, "steam")])
	for sale in [{"stats": {"sold": 1}}, {"stats": {"orders": 1}}, {"clients": {"cook": 1}}]:
		var sold := state.duplicate(true)
		sold.merge(sale, true)
		check("stage:03-first-sale" in P.milestones_of(sold, "steam"), "a fish sold, an order filled or a client served is the first sale: %s" % [sale])
	state["stats"] = {"sold": 4}
	state["chapter"] = 2
	state["demo_done"] = true
	var all := P.milestones_of(state, "steam_demo")
	check("stage:04-rocky-shore" in all and not "stage:05-lake-and-bay" in all, "chapter 2 is the rocky shore")
	check("demo_end" in all and not "trial_end" in all, "the Steam demo reaching its end")
	for copy in ["website", "itch"]:
		var got := P.milestones_of(state, copy)
		check("trial_end" in got and not "demo_end" in got, "the %s copy reaching the end of its free part" % copy)
	check(not "trial_end" in P.milestones_of(state, "steam") and not "demo_end" in P.milestones_of(state, "steam"), "never the full game")
	state["chapter"] = 5
	var last := P.milestones_of(state, "steam").filter(func(m: String) -> bool: return m.begins_with("stage:"))
	check(last.size() == P.STAGES.size(), "the last chapter has every stage: %s" % [last])
	check(P.achievement("Big Fish!") == "ach:big_fish_", "an achievement's id is lowercased and anything else becomes _")


func test_every_milestone_is_one_the_server_takes() -> void:
	check(P.STAGES.size() >= 5 and P.STAGES.size() <= 12, "5 to 12 stages")
	for i in P.STAGES.size():
		var stage: String = P.STAGES[i]
		check(stage.begins_with("%02d-" % (i + 1)) and _valid("stage:" + stage), "stage %d is numbered in order: %s" % [i + 1, stage])
	for a in Data.achievements:
		var m := P.achievement(str(a["id"]))
		check(m == "ach:" + str(a["id"]) and _valid(m), "the achievement %s is sent as it is" % a["id"])
	for m in ["trial_end", "demo_end", "bought"]:
		check(_valid(m), m)


func test_buying_on_the_website_is_a_milestone() -> void:
	var s := _stats()
	var full: Node = (Engine.get_main_loop() as SceneTree).root.get_node("FullGame")
	s._note_bought()
	check(s._pending.is_empty(), "a Steam copy buys nothing")
	var kept: String = full.cache_path
	var cfg := ConfigFile.new()
	cfg.set_value("store", "full_game", true)
	cfg.save(STORE_CACHE)
	full.cache_path = STORE_CACHE
	var web := WebStore.new()
	web.cache_path = STORE_CACHE
	web.send = func(_endpoint: String, _body: Dictionary, done: Callable) -> void: done.call(200, {"owned": true})
	full.use_store(web, web.game)
	s._note_bought()
	check(s._pending == ["bought"], "the website's copy, once bought, is bought")
	full.use_store(null)
	full.cache_path = kept
	web.free()
	_forget(STORE_CACHE)
	s.free()


func test_a_redeemed_giveaway_code_is_bought() -> void:
	var s := _stats()
	var full: Node = (Engine.get_main_loop() as SceneTree).root.get_node("FullGame")
	var kept: String = full.cache_path
	_forget(STORE_CACHE)
	full.cache_path = STORE_CACHE
	var web := WebStore.new()
	web.cache_path = STORE_CACHE
	web.send = func(endpoint: String, _body: Dictionary, done: Callable) -> void: done.call(200, {"owned": endpoint == "redeem"})
	full.use_store(web, web.game)
	s._note_bought()
	check(s._pending.is_empty(), "a website copy without the full game has bought nothing")
	full.redeem_code("QX7P-29HD-MM4F")
	s._note_bought()
	check(s._pending == ["bought"], "a giveaway code redeemed is bought, as a restored purchase is")
	full.use_store(null)
	full.cache_path = kept
	web.free()
	_forget(STORE_CACHE)
	s.free()


func test_closing_waits_for_the_last_report_until_it_is_answered() -> void:
	var s := _answering_after(0.1)
	s._seconds = 40.0
	var start := Time.get_ticks_msec()
	await s.last_report()
	var took := Time.get_ticks_msec() - start
	check(_bodies.size() == 1 and _bodies[0]["seconds"] == 40 and not s._sending, "the last report goes and is answered")
	check(took < 1000, "and the game closes as soon as the answer comes, well inside the cap: %d ms" % took)
	s.free()


func test_closing_never_waits_past_the_cap() -> void:
	check(P.LAST_WAIT == 2.0, "the game waits two seconds at most")
	var s := _answering_after(-1.0)
	s.last_wait = 0.5
	var start := Time.get_ticks_msec()
	await s.last_report()
	var took := Time.get_ticks_msec() - start
	check(took >= 450 and took < 1500, "a server that never answers keeps the game only until the cap: %d ms" % took)
	start = Time.get_ticks_msec()
	await s.last_report()
	took = Time.get_ticks_msec() - start
	check(_bodies.size() == 1, "a report already on its way is waited for, not sent again")
	check(took >= 450 and took < 1500, "and that wait is capped too: %d ms" % took)
	s.free()


func test_closing_with_stats_off_waits_for_nothing() -> void:
	var s := _answering_after(-1.0)
	_on = false
	var start := Time.get_ticks_msec()
	await s.last_report()
	check(Time.get_ticks_msec() - start < 100 and _bodies.is_empty(), "with stats off the game closes at once and sends nothing")
	_on = true
	s.active = false
	start = Time.get_ticks_msec()
	await s.last_report()
	check(Time.get_ticks_msec() - start < 100 and _bodies.is_empty(), "as does a copy that never reports")
	s.free()
	start = Time.get_ticks_msec()
	await PlayStats.last_report()
	check(Time.get_ticks_msec() - start < 100, "so this test run's own PlayStats never holds up quitting")
