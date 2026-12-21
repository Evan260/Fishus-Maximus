class_name SettingsPanel
## Settings in four tabs, Sound, Display, Gameplay and Keys, opened from the title and the boat. Each row names a
## setting on the left and has one button on the right: On or Off, or the choice it is at, which a click steps on.
## A phone leaves out what only a computer has: the keys, the window, the strip, a music folder and a taskbar, and has
## a Notifications tab instead of the keys, since only a phone is sent reminders while the game is put away.

const TABS := ["Sound", "Display", "Gameplay", "Keys"]
const PHONE_TABS := ["Sound", "Display", "Gameplay", "Notifications"]
const UI_SIZES := {-1: "Smaller", 0: "Normal", 1: "Larger", 2: "Largest"}
## Each language's name in that language, for the language list.
const NATIVE_NAMES := {"en": "English", "fr": "Français", "de": "Deutsch", "es": "Español", "it": "Italiano", "pt_BR": "Português (BR)",
	"pl": "Polski", "tr": "Türkçe", "ru": "Русский", "uk": "Українська", "ja": "日本語", "ko": "한국어", "zh_CN": "简体中文", "zh_TW": "繁體中文"}
## The page's width, and its height, so changing tab never makes the window jump.
const WIDTH := 270.0
const PAGE := 168.0

## The tab last open, shown again the next time the window opens.
static var tab := "Sound"
## The action waiting for a new key on the Keys tab, or "".
static var _waiting := ""
static var _scroll: ScrollContainer
## Opens a web page; the tests replace it so no browser starts.
static var open_url := func(url: String) -> void: OS.shell_open(url)


static func open() -> void:
	var kept := _scroll.scroll_vertical if is_instance_valid(_scroll) and Ui.window_open() and is_settings_open() else 0
	var col := Ui.frame("Settings", WIDTH + 24.0, PAGE + 52.0)
	Nav.ui.get_node("Window").set_meta("settings", true)
	if not tab in tabs():
		tab = "Sound"
	var tabs := Ui.tab_row(col)
	for t in tabs():
		Ui.tab_button(tabs, t, t == tab, func():
			tab = t
			_waiting = ""
			open())
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(WIDTH + 8.0, PAGE)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	Ui.touch_scroll(_scroll)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_top", 3)
	margin.add_theme_constant_override("margin_right", 6)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(margin)
	var page := VBoxContainer.new()
	page.name = tab
	page.add_theme_constant_override("separation", 3)
	margin.add_child(page)
	match tab:
		"Sound":
			_sound(page)
		"Display":
			_display(page)
		"Gameplay":
			_gameplay(page)
		"Notifications":
			_notifications(page)
		_:
			_keys(page)
	_scroll.set_deferred("scroll_vertical", kept)


## The tabs shown: a phone has no keyboard to change keys on, and has reminders to set instead when it can be sent them.
static func tabs() -> Array:
	if not Windowing.phone:
		return TABS
	return PHONE_TABS if PhoneServices.can_remind() else PHONE_TABS.slice(0, 3)


static func is_settings_open() -> bool:
	return Ui.window_open() and Nav.ui.get_node("Window").has_meta("settings")


## Shows a change made from outside the window, such as F11, while the window is open.
static func refresh() -> void:
	if is_settings_open():
		open()


static func waiting_for_key() -> bool:
	return _waiting != "" and is_settings_open()


static func _sound(page: VBoxContainer) -> void:
	for bus in [["master", "Everything"], ["music", "Music"], ["effects", "Effects"], ["ambience", "Ambience"]]:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 6)
		page.add_child(r)
		Ui.label(r, bus[1]).custom_minimum_size = Vector2(70, 0)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = float(Settings.get(bus[0]))
		slider.focus_mode = Control.FOCUS_NONE
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.custom_minimum_size.y = Windowing.touch_px()
		r.add_child(slider)
		var amount := Ui.label(r, _percent(slider.value), "MutedLabel")
		amount.custom_minimum_size = Vector2(30, 0)
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var key: String = bus[0]
		slider.value_changed.connect(func(v):
			amount.text = _percent(v)
			Settings.set_value(key, v))
	# A phone keeps the game's folders out of the player's reach, and its game is silent while put away.
	if Windowing.phone:
		return
	var own := Ui.setting(page, TranslationServer.translate("Your own music"), TranslationServer.translate("Open folder"), func(): Audio.open_music_folder(), WIDTH)
	own.get_parent().name = "OwnMusic"
	Ui.tip_on(own, "Music you put in this folder (.ogg, .mp3 or .wav) plays between the game's own tracks.")
	var quiet := {"full": "Full volume", "quieter": "Quieter", "muted": "Muted"}
	Ui.setting(page, "While you use other windows", quiet.get(Settings.background_sound, "Full volume"), func():
		Settings.set_value("background_sound", {"full": "quieter", "quieter": "muted"}.get(Settings.background_sound, "full"))
		open(), WIDTH).get_parent().name = "background_sound"


static func _display(page: VBoxContainer) -> void:
	Ui.setting(page, "Interface size", UI_SIZES.get(Settings.ui_scale_step, "Normal"), func():
		Settings.set_value("ui_scale_step", Settings.next_ui_step(Settings.ui_scale_step, Windowing.phone))
		open(), WIDTH).get_parent().name = "InterfaceSize"
	if not Windowing.phone:
		Ui.on_off(page, "Full screen (F11)", DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN,
			func(): Settings.toggle_fullscreen(), WIDTH)
	Ui.setting(page, "Weights", "Kilograms" if Settings.units == "metric" else "Pounds", func():
		Settings.set_value("units", "imperial" if Settings.units == "metric" else "metric")
		open(), WIDTH).get_parent().name = "Weights"
	if Windowing.phone:
		return
	var strip := Ui.on_off(page, TranslationServer.translate("Desktop strip (%s)") % Controls.key_name("toggle_strip"), Windowing.strip, func():
		Ui.close_window()
		Windowing.set_strip(not Windowing.strip), WIDTH)
	Ui.tip_on(strip, "The boat fishes on its own along the bottom of your screen.")


static func _gameplay(page: VBoxContainer) -> void:
	_languages(page)
	_toggle(page, "Old Rufus's advice for new players", "guide")
	_toggle(page, "Tips when you hold a finger on a button" if Windowing.phone else "Tips when you point at a button", "tooltips")
	_toggle(page, "Larger text for messages", "large_text")
	_toggle(page, "Reduced motion", "reduced_motion")
	_toggle(page, "Gentle fishing: lines never snap", "gentle")
	if not Windowing.phone:
		_toggle(page, "Flash the taskbar when something needs you", "notifications")
		_toggle(page, "Share anonymous play stats", "play_stats")
		var about := Ui.label(page, "Sends how long you play and how far you get, with nothing about who you are.", "MutedLabel")
		about.name = "PlayStatsNote"
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		about.custom_minimum_size.x = WIDTH
	# A new phone or a reinstall asks the store; the website has no accounts, so its buyer proves it by an emailed code.
	if FullGame.locked():
		Ui.setting(page, "Already bought the full game?", "Restore purchase", _restore, WIDTH)
		# Giveaway codes are made by the website's store, so only its copies take them.
		if FullGame.website():
			Ui.setting(page, "Have a code for the full game?", "Redeem a code", func(): RedeemBox.open(), WIDTH)
	# Android phones and the phone preview come from Google Play, whose page the rating opens.
	if Windowing.phone and not OS.has_feature("ios"):
		var rate := Ui.setting(page, "Enjoying the game?", "Rate the game", rate_game, WIDTH)
		rate.get_parent().name = "RateGame"
	# Google Play and the App Store ask for the privacy policy to be reachable from inside the game.
	if Windowing.phone:
		Ui.setting(page, "Privacy policy", "Open", func(): open_url.call(String(Data.value("privacy_policy", ""))), WIDTH)


## Opens the game's page in the Play Store app, or in the browser where that app is missing, as on a computer.
static func rate_game() -> void:
	var id: String = ProjectSettings.get_setting("slowsunday/package_name", "")
	if OS.has_feature("android") and OS.shell_open("market://details?id=" + id) == OK:
		return
	open_url.call("https://play.google.com/store/apps/details?id=" + id)


static func _restore() -> void:
	if FullGame.website():
		RestoreBox.open()
	else:
		FullGame.restore()


## The reminders a phone sends while the game is put away, off until the player taps Allow; the phone is only asked
## about its permission while this tab is open.
static func _notifications(page: VBoxContainer) -> void:
	if not Settings.reminders:
		Ui.setting(page, "Notifications are off", "Allow", func():
			PhoneServices.allow()
			open(), WIDTH).get_parent().name = "allow"
	elif not PhoneServices.notifications_allowed():
		# A phone that has said no once only changes its mind in its own settings.
		Ui.setting(page, "Your phone has notifications turned off for this game", "Phone settings",
			func(): PhoneServices.open_notification_settings(), WIDTH).get_parent().name = "phone_settings"
	_toggle(page, "Your pots are full", "remind_pots")
	_toggle(page, "Your boat has stopped fishing", "remind_boat")
	var about := Ui.label(page, "While the game is put away, your phone can tell you when your pots and your boat need you.", "MutedLabel")
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = WIDTH


## Every translated language, named in its own words and letters, so a player can find theirs whatever is showing.
static func _languages(page: VBoxContainer) -> void:
	var locales := TranslationServer.get_loaded_locales()
	if locales.size() < 2:
		return
	Ui.label(page, Ui.upper("Language"), "Heading")
	var grid := GridContainer.new()
	grid.name = "Languages"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	page.add_child(grid)
	var now := UiTheme.language()
	for loc in NATIVE_NAMES.keys().filter(func(l: String) -> bool: return l in locales):
		var code: String = loc
		var b := Ui.button(grid, NATIVE_NAMES[code], func():
			if code != now:
				Settings.set_language(code))
		b.name = code
		b.toggle_mode = true
		b.set_pressed_no_signal(code == now)
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.custom_minimum_size.x = 86
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", UiTheme.body_font(code))
		b.add_theme_font_size_override("font_size", UiTheme.text_size(code))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 3)
	page.add_child(gap)


static func _toggle(page: VBoxContainer, text: String, key: String) -> void:
	var on := bool(Settings.get(key))
	Ui.on_off(page, text, on, func():
		Settings.set_value(key, not on)
		open(), WIDTH).get_parent().name = key


static func _keys(page: VBoxContainer) -> void:
	for action in Controls.ACTIONS:
		var a: String = action
		var text := "Press a key..." if _waiting == a else Controls.key_name(a)
		var b := Ui.setting(page, Controls.ACTIONS[a]["name"], text, func():
			_waiting = a
			open(), WIDTH)
		b.get_parent().name = a
		if Pad.active or not Input.get_connected_joypads().is_empty():
			var pic := TextureRect.new()
			pic.name = "PadGlyph" if Controls.glyph(a) else "NoPadGlyph"
			pic.texture = Controls.glyph(a)
			pic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			pic.custom_minimum_size = Vector2(16, 0)
			b.get_parent().add_child(pic)
		# A key's name is the same in every language, so it is never looked up as words to translate.
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if _waiting != a else Node.AUTO_TRANSLATE_MODE_INHERIT
	page.add_child(KeyCatcher.new())
	Ui.label(page, "The arrow keys and a controller work too.", "MutedLabel")


static func _stop_waiting() -> void:
	_waiting = ""
	open()


static func _percent(v: float) -> String:
	return "%d%%" % int(roundf(v * 100.0))


## Takes the next key pressed while an action on the Keys tab waits for one. Escape keeps the old key, except for
## closing a window or going back, whose usual key Escape is.
class KeyCatcher extends Node:
	var _caught := false

	func _input(event: InputEvent) -> void:
		if _caught or SettingsPanel._waiting == "" or not (event is InputEventKey and event.pressed and not event.echo):
			return
		_caught = true
		get_viewport().set_input_as_handled()
		var action := SettingsPanel._waiting
		if event.physical_keycode != KEY_ESCAPE or action == "close_panel":
			Controls.rebind(action, event.physical_keycode)
		# It stops waiting a frame later, so Escape reaching the game after this never also closes the window.
		SettingsPanel._stop_waiting.call_deferred()
