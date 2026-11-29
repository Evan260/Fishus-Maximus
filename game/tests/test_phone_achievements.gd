extends "res://tests/test_case.gd"
## Achievements on a phone: Google Play Games by its own ids from balance.json and Game Center by the game's own ids,
## through PhoneAchievements, signed in to once at start and sent each earned one as Steam is.


## Stands in for a phone's achievement plugin, keeping each call it is handed.
class FakeService:
	extends RefCounted
	var calls := []

	func sign_in() -> void:
		calls.append(["sign_in"])

	func unlock_achievement(id: String) -> void:
		calls.append(["unlock_achievement", id])


func _services() -> Dictionary:
	return {PhoneAchievements.PLAY_GAMES: FakeService.new(), PhoneAchievements.GAME_CENTER: FakeService.new()}


func test_every_achievement_has_a_google_play_entry() -> void:
	var ids: Array = Data.achievements.map(func(a): return str(a["id"]))
	var play: Dictionary = Data.value("play_games.achievements", {})
	check(not play.is_empty() and ids.all(func(id): return play.has(id)), "every achievement has an entry for its Google Play id in balance.json")
	check(play.keys().all(func(id): return id in ids), "and nothing else does")
	check(play.values().all(func(v): return v is String), "each id is text, blank until the Play Console gives it")


func test_start_signs_in_to_each_service_once() -> void:
	var services := _services()
	PhoneAchievements.start(services)
	for name in services:
		check(services[name].calls == [["sign_in"]], "%s is signed in to once: %s" % [name, services[name].calls])


func test_play_games_gets_its_own_id_and_game_center_the_games() -> void:
	var services := _services()
	var play: FakeService = services[PhoneAchievements.PLAY_GAMES]
	var center: FakeService = services[PhoneAchievements.GAME_CENTER]
	PhoneAchievements.unlock("first_fish", {"first_fish": "CgkIexample"}, services)
	check(play.calls == [["unlock_achievement", "CgkIexample"]], "Play Games gets the achievement by its Play id: %s" % [play.calls])
	check(center.calls == [["unlock_achievement", "first_fish"]], "Game Center gets it by the game's own id: %s" % [center.calls])
	PhoneAchievements.unlock("chapter_2", {"chapter_2": ""}, services)
	PhoneAchievements.unlock("chapter_3", {}, services)
	check(play.calls.size() == 1, "Play Games is skipped while an achievement's Play id is blank or missing")
	check(center.calls.slice(1) == [["unlock_achievement", "chapter_2"], ["unlock_achievement", "chapter_3"]], "while Game Center still gets them")


func test_the_games_unlock_path_reaches_the_phone() -> void:
	var kept := [Awards.phone, Awards._on_phone, Game.state, Dev.args.duplicate(), Saves.enabled, Game.acts_as_demo]
	var play_ids: Dictionary = Data.balance["play_games"]["achievements"]
	var was: String = play_ids["first_fish"]
	var was_chapter: String = play_ids["chapter_2"]
	play_ids["first_fish"] = "CgkIfirst"
	play_ids["chapter_2"] = ""
	var services := _services()
	var play: FakeService = services[PhoneAchievements.PLAY_GAMES]
	var center: FakeService = services[PhoneAchievements.GAME_CENTER]
	Awards.phone = services
	Awards._on_phone = {}
	# Tests never send achievements, so this one stands in for a real game played from its slot.
	Dev.args.erase("run-tests")
	Saves.enabled = true
	Game.state = {"achievements": ["first_fish", "chapter_2"]}
	check(Awards.may_send(), "a real game sends its achievements")
	Awards.sync()
	check(center.calls == [["unlock_achievement", "first_fish"], ["unlock_achievement", "chapter_2"]], "every earned one reaches Game Center: %s" % [center.calls])
	check(play.calls == [["unlock_achievement", "CgkIfirst"]], "and Play Games those it has an id for: %s" % [play.calls])
	Awards.sync()
	check(center.calls.size() == 2, "each is sent once a run, not again on every change of screen")
	Awards.unlock("chapter_3")
	check(center.calls.back() == ["unlock_achievement", "chapter_3"], "one newly earned is sent at once")
	Game.acts_as_demo = true
	Awards.unlock("chapter_4")
	check(center.calls.back() == ["unlock_achievement", "chapter_4"], "a phone's free game sends them too, since it is the same app")
	Game.acts_as_demo = false
	Dev.args["max-state"] = ""
	Awards.unlock("chapter_5")
	check(center.calls.size() == 4, "a made-up game sends nothing")
	check(play.calls.all(func(c): return c[0] == "unlock_achievement"), "and nothing here signs in again")
	play_ids["first_fish"] = was
	play_ids["chapter_2"] = was_chapter
	Awards.phone = kept[0]
	Awards._on_phone = kept[1]
	Game.state = kept[2]
	Dev.args = kept[3]
	Saves.enabled = kept[4]
	Game.acts_as_demo = kept[5]
