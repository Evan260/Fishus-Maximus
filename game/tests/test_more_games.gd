extends "res://tests/test_case.gd"
## More games on the title: the other Slow Sunday games as cards, each opening its page on the store this copy is from.


func _clear() -> void:
	for c in Nav.ui.get_children():
		c.free()


func _all(n: Node) -> Array:
	var out: Array = [n]
	for c in n.get_children():
		out += _all(c)
	return out


## Every game in the list as it would be on Steam with `apps` as their App IDs, by id, and the rest at 0.
func _on_steam(apps: Dictionary) -> Array:
	return MoreGames.load_games().map(func(g):
		var copy: Dictionary = g.duplicate()
		copy["steam"] = int(apps.get(str(g["id"]), 0))
		return copy)


func test_the_title_has_more_games_beside_the_settings() -> void:
	var kept := Game.state
	Game.state = {}
	_clear()
	var title: Node = load(Nav.SCREENS["title"]).new()
	Nav.port.add_child(title)
	title.enter({})
	var b: Button = Nav.ui.find_child("MoreGames", true, false)
	check(b != null, "the title's menu has More games")
	if b:
		check(b.visible == not MoreGamesPanel.games().is_empty(), "shown only while this store has another game")
		var menu: Array = b.get_parent().get_children().map(func(c): return str(c.text))
		check(menu.find("More games") == menu.find("Settings") + 1, "just after Settings, below the play entries: %s" % [menu])
	title.free()
	_clear()
	Game.state = kept


func test_the_button_hides_when_no_other_game_is_on_the_store() -> void:
	var box := VBoxContainer.new()
	var none := MoreGames.others(MoreGamesPanel.GAME_ID, "steam", _on_steam({}))
	check(none.is_empty(), "on Steam with no App IDs there is no other game")
	check(not MoreGamesPanel.menu_button(box, none).visible, "so More games hides")
	var one := MoreGames.others(MoreGamesPanel.GAME_ID, "steam", _on_steam({"farmus": 1234}))
	check(one.size() == 1, "one game with an App ID is listed")
	check(MoreGamesPanel.menu_button(box, one).visible, "and More games shows")
	check(MoreGamesPanel.menu_button(box, MoreGames.others(MoreGamesPanel.GAME_ID, "google_play")).visible, "and on a phone's store")
	box.free()


func test_the_game_leaves_itself_out() -> void:
	var games := MoreGames.load_games()
	check(games.any(func(g): return g["id"] == MoreGamesPanel.GAME_ID), "this game is in the shared list as %s" % MoreGamesPanel.GAME_ID)
	for on in ["google_play", "app_store"]:
		var others := MoreGames.others(MoreGamesPanel.GAME_ID, on, games)
		check(others.size() == games.size() - 1, "%s lists every other game" % on)
		check(not others.any(func(g): return g["id"] == MoreGamesPanel.GAME_ID), "%s leaves this game out" % on)
	var everyone := {}
	for g in games:
		everyone[str(g["id"])] = 99
	check(not MoreGames.others(MoreGamesPanel.GAME_ID, "steam", _on_steam(everyone)).any(func(g): return g["id"] == MoreGamesPanel.GAME_ID),
		"and so does Steam")


func test_each_store_has_its_own_link() -> void:
	var game := {"id": "x", "google_play": "com.slowsunday.x", "app_store": "6840202811", "steam": 4321}
	check(MoreGames.url_for(game, "google_play") == "https://play.google.com/store/apps/details?id=com.slowsunday.x", "Google Play's page by package")
	check(MoreGames.url_for(game, "app_store") == "https://apps.apple.com/app/id6840202811", "the App Store's page by its id")
	check(MoreGames.url_for(game, "steam") == "https://store.steampowered.com/app/4321/", "Steam's page by App ID")
	var blank := {"id": "y", "google_play": "", "app_store": "", "steam": 0}
	for on in ["google_play", "app_store", "steam"]:
		check(MoreGames.url_for(blank, on) == "", "a game not on %s has no link there" % on)


func test_a_card_opens_steam_in_the_client_while_it_runs() -> void:
	var game := {"id": "x", "steam": 4321, "url": "https://store.steampowered.com/app/4321/"}
	check(MoreGamesPanel.page(game, true, "steam") == "steam://store/4321", "inside the Steam client while Steam runs")
	check(MoreGamesPanel.page(game, false, "steam") == game["url"], "else the store page in the browser")
	var phone := {"id": "x", "steam": 4321, "url": "https://play.google.com/store/apps/details?id=com.slowsunday.x"}
	check(MoreGamesPanel.page(phone, true, "google_play") == phone["url"], "a phone always opens its store's own link")


func test_the_panel_has_a_card_for_each_other_game() -> void:
	_clear()
	var listed := MoreGames.others(MoreGamesPanel.GAME_ID, "google_play")
	MoreGamesPanel.open(listed)
	var w: Control = Nav.ui.get_node_or_null("Window")
	check(w != null, "More games opens a window")
	if w == null:
		return
	var heading: Array = _all(w).filter(func(n): return n is Label and n.text == Ui.upper("More from Slow Sunday Games"))
	check(heading.size() == 1, "headed More from Slow Sunday Games")
	var cards: Array = w.find_child("Cards", true, false).get_children()
	check(cards.size() == listed.size(), "one card for each of the %d other games, not %d" % [listed.size(), cards.size()])
	for i in mini(cards.size(), listed.size()):
		var card: Button = cards[i]
		var game: Dictionary = listed[i]
		var icon: TextureRect = card.find_child("Icon", true, false)
		check(icon.texture != null and icon.texture.get_size() == Vector2(MoreGamesPanel.ICON, MoreGamesPanel.ICON),
			"%s's icon is a quarter of its 256 pixel picture" % game["id"])
		check(icon.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "drawn with nearest filtering")
		check((card.find_child("GameName", true, false) as Label).text == game["name"], "%s has its name" % game["id"])
		check((card.find_child("Pitch", true, false) as Label).text == TranslationServer.translate(game["pitch"]), "and its line")
		check(_all(card).slice(1).all(func(n): return not (n is Control) or n.mouse_filter == Control.MOUSE_FILTER_IGNORE),
			"the whole card is the one button")
	Ui.close_top()
	check(not Ui.window_open(), "its X closes it as Escape does")
	_clear()


func test_cards_are_fingertip_sized_on_a_phone() -> void:
	var was := [Windowing.phone, Windowing.phone_preview, Windowing.get_window().size]
	Windowing.phone = true
	Windowing.phone_preview = true
	Windowing.get_window().size = Vector2i(1212, 540)
	Windowing._fit()
	_clear()
	MoreGamesPanel.open(MoreGames.others(MoreGamesPanel.GAME_ID, "google_play"))
	var finger := float(Windowing.touch_px())
	var cards: Array = Nav.ui.get_node("Window").find_child("Cards", true, false).get_children()
	check(finger > 0.0 and cards.all(func(c): return c.get_combined_minimum_size().x >= finger and c.get_combined_minimum_size().y >= finger),
		"every card is at least a fingertip (%d pixels) each way" % finger)
	var close: Control = Nav.ui.get_node("Window").find_child("Close", true, false)
	check(close.get_combined_minimum_size().y >= finger, "and so is the close button")
	_clear()
	Windowing.phone = was[0]
	Windowing.phone_preview = was[1]
	Windowing.get_window().size = was[2]
	Windowing._fit()
