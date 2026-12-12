extends "res://tests/test_case.gd"
## The website build's updater: reading versions, the signed version file, checking and unpacking a download, and
## swapping the files, all in a scratch folder of its own; then the card that offers an update, and where the game
## opens again after the restart.

const U := preload("res://scripts/autoload/updater.gd")
const DIR := "user://.updater_test"


func _fresh() -> void:
	U.remove_tree(DIR)
	DirAccess.make_dir_recursive_absolute(DIR)


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)


func _sha(bytes: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(bytes)
	return h.finish()


func test_versions() -> void:
	check(U.newer("1.0.1", "1.0.0"), "1.0.1 is newer than 1.0.0")
	check(U.newer("1.10.0", "1.9.9"), "numbers compare as numbers")
	check(U.newer("2.0", "1.9.9"), "a missing part counts as 0")
	check(not U.newer("1.0.0", "1.0.0"), "the same version is not newer")
	check(not U.newer("1.0.0", "1.0.1"), "an older version is not newer")
	check(not U.newer("", "1.0.0") and not U.newer("abc", "1.0.0"), "a version that is not numbers is never newer")
	check(U.newer("1.1.0-beta1", "1.0.0"), "a suffix is ignored")
	check(U.platform_key("Windows") == "windows" and U.platform_key("macOS") == "macos" and U.platform_key("Linux") == "linux", "platform names")
	check(U.platform_key("Android") == "", "phones never update themselves")


func test_installer_setup_steps() -> void:
	check(U.setup_step(PackedStringArray(["--veloapp-install", "1.0.1"])), "the installer's step after installing")
	check(U.setup_step(PackedStringArray(["--veloapp-uninstall", "1.0.1"])), "the installer's step before removing")
	check(not U.setup_step(PackedStringArray()), "a normal start")
	check(not U.setup_step(PackedStringArray(["--no-update"])), "a start with other arguments")


func test_signed_version_file() -> void:
	var crypto := Crypto.new()
	var key := crypto.generate_rsa(2048)
	var other := crypto.generate_rsa(2048)
	var body := JSON.stringify({"game": "fishus", "version": "1.0.1", "files": {}}).to_utf8_buffer()
	var sig := Marshalls.raw_to_base64(crypto.sign(HashingContext.HASH_SHA256, _sha(body), key))
	var pem := key.save_to_string(true)
	var got := U.read_manifest(body, sig, pem, "fishus")
	check(str(got.get("version", "")) == "1.0.1", "a file signed with the key is read")
	var changed := body.duplicate()
	changed[changed.size() - 2] = 32
	check(U.read_manifest(changed, sig, pem, "fishus").is_empty(), "a changed file fails")
	check(U.read_manifest(body, sig, other.save_to_string(true), "fishus").is_empty(), "another key fails")
	check(U.read_manifest(body, sig, pem, "farmus").is_empty(), "another game's file is refused")
	check(U.read_manifest(body, "not base64!", pem, "fishus").is_empty(), "a broken signature fails")
	check(U.read_manifest(body, "", pem, "fishus").is_empty(), "a missing signature fails")
	check(U.read_manifest(body, sig, U.PUBLIC_KEY, "fishus").is_empty(), "the studio key does not accept a test signature")


func test_download_check() -> void:
	_fresh()
	var path := DIR.path_join("pkg.zip")
	_write(path, "the new game")
	var bytes := FileAccess.get_file_as_bytes(path)
	var sha := _sha(bytes).hex_encode()
	check(U.file_matches(path, bytes.size(), sha), "a matching download passes")
	check(U.file_matches(path, -1, sha.to_upper()), "the size may be left out, and the hash may be in capitals")
	check(not U.file_matches(path, bytes.size() + 1, sha), "a download of another size fails")
	check(not U.file_matches(path, bytes.size(), sha.replace(sha[0], "0" if sha[0] != "0" else "1")), "another hash fails")
	check(not U.file_matches(path, bytes.size(), ""), "no hash fails")
	check(not U.file_matches(DIR.path_join("missing.zip"), 1, sha), "a missing file fails")
	U.remove_tree(DIR)


func test_unzip() -> void:
	_fresh()
	var zip := ZIPPacker.new()
	zip.open(DIR.path_join("pkg.zip"))
	for entry in [["Game/game.exe", "new exe"], ["Game/sub/lib.dll", "new lib"], ["Game/Credits.txt", "credits"]]:
		zip.start_file(entry[0])
		zip.write_file(entry[1].to_utf8_buffer())
		zip.close_file()
	zip.close()
	var stage := DIR.path_join(".update")
	check(U.unzip(DIR.path_join("pkg.zip"), stage), "the package unpacks")
	check(FileAccess.get_file_as_string(stage.path_join("game.exe")) == "new exe", "without its top folder")
	check(FileAccess.get_file_as_string(stage.path_join("sub/lib.dll")) == "new lib", "with folders kept")
	var files := U.files_under(stage)
	files.sort()
	check(files == ["Credits.txt", "game.exe", "sub/lib.dll"], "every file is listed relative to the folder: %s" % [files])

	var evil := ZIPPacker.new()
	evil.open(DIR.path_join("evil.zip"))
	evil.start_file("Game/../../escaped.txt")
	evil.write_file("x".to_utf8_buffer())
	evil.close_file()
	evil.close()
	check(not U.unzip(DIR.path_join("evil.zip"), DIR.path_join(".update2")), "a path out of the folder is refused")
	check(not FileAccess.file_exists("user://escaped.txt"), "and nothing is written outside it")
	check(not U.unzip(DIR.path_join("missing.zip"), DIR.path_join(".update3")), "a missing package fails")
	U.remove_tree(DIR)


func test_swap() -> void:
	_fresh()
	var install := DIR.path_join("Game")
	var stage := install.path_join(".update")
	var old := install.path_join(".update-old")
	_write(install.path_join("game.exe"), "old exe")
	_write(install.path_join("keep.txt"), "kept")
	_write(stage.path_join("game.exe"), "new exe")
	_write(stage.path_join("sub/lib.dll"), "new lib")
	check(U.swap_files(install, stage, old), "the swap works")
	check(FileAccess.get_file_as_string(install.path_join("game.exe")) == "new exe", "the new file is in place")
	check(FileAccess.get_file_as_string(install.path_join("sub/lib.dll")) == "new lib", "new folders are made")
	check(FileAccess.get_file_as_string(install.path_join("keep.txt")) == "kept", "files the update does not hold stay")
	check(FileAccess.get_file_as_string(old.path_join("game.exe")) == "old exe", "the old file is set aside")
	check(not DirAccess.dir_exists_absolute(stage), "the unpacked folder is gone")
	check(not U.swap_files(install, stage, old), "nothing unpacked means no swap")
	U.remove_tree(DIR)


func test_swap_undone_on_failure() -> void:
	_fresh()
	var install := DIR.path_join("Game")
	var stage := install.path_join(".update")
	var old := install.path_join(".update-old")
	_write(install.path_join("a.exe"), "old exe")
	# A folder where a new file must go cannot be replaced, so the swap fails after moving a.exe.
	_write(install.path_join("z/inside.txt"), "in the way")
	_write(stage.path_join("a.exe"), "new exe")
	_write(stage.path_join("z"), "new z")
	check(not U.swap_files(install, stage, old), "the swap fails")
	check(FileAccess.get_file_as_string(install.path_join("a.exe")) == "old exe", "the old file is back")
	check(FileAccess.get_file_as_string(stage.path_join("a.exe")) == "new exe", "the new file waits again")
	check(FileAccess.get_file_as_string(install.path_join("z/inside.txt")) == "in the way", "nothing else changed")
	U.remove_tree(DIR)


func test_app_swap() -> void:
	_fresh()
	var app := DIR.path_join("Game.app")
	var stage := DIR.path_join(".Game.update")
	var old := DIR.path_join(".Game.old.app")
	_write(app.path_join("Contents/version.txt"), "old")
	_write(stage.path_join("Game/Game.app/Contents/version.txt"), "new")
	var found := U.find_app(stage)
	check(found == stage.path_join("Game/Game.app"), "the new app is found one folder down")
	check(U.swap_app(app, found, old), "the apps swap")
	check(FileAccess.get_file_as_string(app.path_join("Contents/version.txt")) == "new", "the new app is in place")
	check(FileAccess.get_file_as_string(old.path_join("Contents/version.txt")) == "old", "the old app is set aside")
	check(not U.swap_app(app, "", old), "no new app means no swap")
	U.remove_tree(DIR)


func test_only_hidden_folders_are_deleted() -> void:
	_write("user://updater_visible/file.txt", "x")
	U.remove_tree("user://updater_visible")
	check(FileAccess.file_exists("user://updater_visible/file.txt"), "a folder whose name does not start with a dot is left alone")
	DirAccess.remove_absolute("user://updater_visible/file.txt")
	DirAccess.remove_absolute("user://updater_visible")


func test_off_outside_the_website_build() -> void:
	check(not Updater.enabled, "the tests' run is not an exported website build")
	check(Updater.take_resume().is_empty() and not Updater.resuming(), "nothing to resume")
	check(not Updater.install_and_restart(), "nothing to install")
	check(U.writable("user://"), "the user folder can be written")


func _coast() -> Node:
	for c in Nav.ui.get_children():
		c.free()
	Game.new_game("Test", "hound")
	# Old Rufus stands beside the corner on a narrow interface such as the tests', which the card would step aside for.
	Game.state["guide"]["finished"] = true
	var s: Node = load(Nav.SCREENS["coast"]).new()
	Nav.port.add_child(s)
	s.enter({"place": "harbour", "boat_x": 400.0})
	Nav.current = s
	Nav.current_name = "coast"
	return s


func _leave(s: Node) -> void:
	Nav.current = null
	Nav.current_name = ""
	for c in Nav.ui.get_children():
		c.free()
	s.free()


func test_the_windows_a_restart_opens_again() -> void:
	var kept := Game.state
	Game.new_game("Test", "hound")
	check(UpdateCard.window_now() == "", "no window is open")
	ShopPanel.market()
	check(UpdateCard.window_now() == "market", "a shop is known by its title")
	var view := PondView.new()
	TranslationServer.set_locale("de")
	PondPanel.open(view)
	check(UpdateCard.window_now() == "pond", "and the pond's window by its English title in any language")
	TranslationServer.set_locale("en")
	view.free()
	HoldChoice.ask({"fish": "bream", "pounds": 2.4})
	check(UpdateCard.window_now() == "other", "the full hold's choice holds a fish no save keeps, so it is not one of them")
	for c in Nav.ui.get_children():
		c.free()
	UpdateCard._reopen({"window": "settings", "tab": "Display"})
	check(UpdateCard.window_now() == "settings" and SettingsPanel.tab == "Display", "the settings open again at their tab")
	UpdateCard._reopen({"window": "logbook", "section": "achievements", "spread": 0, "fish": ""})
	check(UpdateCard.window_now() == "logbook" and LogbookPanel._sections()[LogbookPanel.section] == "achievements",
		"the logbook opens again at its section")
	for c in Nav.ui.get_children():
		c.free()
	SettingsPanel.tab = "Sound"
	Game.state = kept


func test_where_the_player_is_on_the_coast() -> void:
	var kept := Game.state
	var slot := Saves.slot
	var s := _coast()
	Saves.slot = 2
	var here := UpdateCard.where_now()
	check(here.get("screen") == "coast" and here.get("slot") == 2 and here.get("place") == "harbour", "the screen, the slot and the place: %s" % [here])
	check(is_equal_approx(float(here.get("boat_x", 0.0)), s.boat_x) and not here.has("window"), "and where the boat lies, with no window")
	TacklePanel.open(s.hud.method_buttons["line"])
	check(UpdateCard.where_now().get("window") == "tackle", "the tackle is kept as the open window")
	Ui.close_window()
	Nav.current_name = "title"
	check(not UpdateCard.where_now().has("slot"), "the title keeps no game, which Continue would load")
	Saves.slot = slot
	_leave(s)
	Game.state = kept


func test_a_restart_with_nothing_to_go_back_to_starts_as_usual() -> void:
	check(not UpdateCard.return_to({}), "nothing kept starts on the title")
	check(not UpdateCard.return_to({"screen": "coast", "slot": 3}), "a slot with no game in it starts on the title")
	check(not UpdateCard.return_to({"screen": "nowhere"}), "a screen the game no longer has starts on the title")


func test_the_card_offers_the_update_and_steps_aside() -> void:
	var kept := Game.state
	var s := _coast()
	Dev.args["update-card"] = ""
	var card := UpdateCard.new()
	Nav.port.add_child(card)
	card._process(0.0)
	var panel: Control = card._card
	check(panel.visible, "the card shows on the coast with an update ready")
	check(card._text.text == "Version 1.0.1 is ready" and card._button.text == "Update & restart", "it says so: %s" % card._text.text)
	var info: Control = Nav.ui.find_child("InfoPanel", true, false)
	check(panel.position.y >= info.position.y + info.get_combined_minimum_size().y and panel.position.x == info.get_global_rect().position.x,
		"under the boat's panel, in the top left corner")
	check(Pad.clicks_on(card._button) and Pad.clicks_on(panel.find_child("Close", true, false)),
		"the controller's A presses its buttons on the coast, where elsewhere it casts")
	Toast.say("A message")
	check(Toast._box.offset_top >= UpdateCard.bottom(), "messages go below the card")
	s._state = "fighting"
	card._process(0.0)
	check(not panel.visible, "it steps aside while a fish is on the line, which a restart would lose")
	s._state = "waiting"
	card._process(0.0)
	check(panel.visible, "and comes back with the line out and nothing at it")
	HoldChoice.ask({"fish": "bream", "pounds": 2.4})
	card._process(0.0)
	check(not panel.visible, "it steps aside for a window the restart could not open again")
	Ui.close_window()
	LogbookPanel.open()
	card._process(0.0)
	check(not panel.visible, "and for a window it would cover")
	Ui.close_window()
	ShopPanel.goldsmith()
	card._process(0.0)
	var beside: bool = not (Nav.ui.get_node("Window") as Control).get_global_rect().intersects(Rect2(panel.position, panel.size))
	check(panel.visible == beside, "but stays beside a window the restart opens again wherever it leaves room")
	Ui.close_window()
	(panel.find_child("Close", true, false) as Button).pressed.emit()
	card._process(0.0)
	check(not panel.visible, "the X closes it")
	Updater.update_ready.emit("1.0.2")
	card._process(0.0)
	check(panel.visible, "and a newer update brings it back")
	Dev.args["update-card"] = "out"
	card._process(0.0)
	check(card._text.text == "Version 1.0.1 is out" and card._button.text == "Download", "a copy that cannot update itself is offered the page")
	Dev.args.erase("update-card")
	card._process(0.0)
	check(not panel.visible, "with nothing on offer there is no card")
	card.free()
	_leave(s)
	Game.state = kept


func test_on_the_title_the_card_covers_neither_the_name_nor_the_menu() -> void:
	var kept := Game.state
	Game.state = {}
	for c in Nav.ui.get_children():
		c.free()
	var title: Node = load(Nav.SCREENS["title"]).new()
	Nav.port.add_child(title)
	title.enter({})
	Nav.current = title
	Nav.current_name = "title"
	Dev.args["update-card"] = ""
	var card := UpdateCard.new()
	Nav.port.add_child(card)
	card._process(0.0)
	var here := Rect2(card._card.position, card._card.size)
	var lines: Array = title.corner_clear().filter(func(c) -> bool: return is_instance_valid(c) and c.is_visible_in_tree())
	check(card._card.visible and lines.all(func(c: Control) -> bool: return not c.get_global_rect().intersects(here)),
		"it shows in the corner, stepping down past the game's name and menu where they reach it")
	check(here.end.y <= Nav.ui_view().y, "and never runs off the bottom")
	Dev.args.erase("update-card")
	card.free()
	Nav.current = null
	for c in Nav.ui.get_children():
		c.free()
	title.free()
	Game.state = kept


func test_only_the_window_closing_quits() -> void:
	var root := Nav.get_tree().root
	check(root.close_requested.is_connected(Audio.quit), "closing the window quits the game")
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(not Audio._quitting, "but the close notification an update sends to save first does not, so a failed update plays on")
