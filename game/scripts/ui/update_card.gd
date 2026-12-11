class_name UpdateCard
extends CanvasLayer
## The card under the screen's panel in the top left corner, the title's corner on the title, that offers the website
## build's downloaded update ("Version 1.0.1 is ready" and Update & restart), or, for a copy that cannot update itself,
## a link to the newer version's page ("is out" and Download). Closing it leaves a downloaded update to install as the
## game closes, until a newer one is ready. It stands on a layer of its own over the interface, as the tips do, so it
## can still be pressed with a window open, and it steps aside while it would cover that window, old Rufus or a landed
## fish's banner, while a fish is at the bait, on the line or coming in, since a fight is never saved, while a window
## the restart could not open again is open, and in the desktop strip. --update-card shows it with a pretend ready
## 1.0.1, and --update-card=out as a link.
##
## The restart opens the game where it was (`where_now()`, `return_to()`): the slot's game on the screen it was on, on
## the coast at the place with the boat where it lay, and the open window at its page or tab. A line cast with nothing at
## it is not kept, so he casts again.

const SCREENS := ["title", "coast", "town", "shore", "map"]
## The windows a restart can open again, by the title they were opened with, and the name `where_now()` keeps them by.
const WINDOWS := {"Logbook": "logbook", "Settings": "settings", "Tackle": "tackle", "The fish market": "market",
	"The netmaker": "netmaker", "The boatwright": "boatwright", "The goldsmith": "goldsmith", "The harbour board": "board",
	"The garum works": "garum", "The fish pond": "pond", "Load a game": "load", "More from Slow Sunday Games": "more_games"}
## The line's states with a fish at the bait, on the line or being brought in, which a restart would lose or not tell.
const FISH_ON := ["nibble", "bite", "fighting", "taken", "landing"]

static var _current: UpdateCard

var _card: PanelContainer
var _text: Label
var _button: Button
var _closed := false
## What the card says now, so its words are set again only when the offer, the language or the text size changes.
var _shows := ""
## The screen the corner's panel was looked for on, and the panel found there, if one was.
var _searched: Node
var _corner: Control
var _found := false


func _ready() -> void:
	layer = 6
	_current = self
	_card = PanelContainer.new()
	_card.name = "UpdateCard"
	_card.theme = UiTheme.build()
	_card.visible = false
	add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	_card.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 4)
	col.add_child(top)
	_text = Ui.label(top, "")
	_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Ui.close_button(top, func() -> void: _closed = true)
	_button = Ui.button(col, "", _on_pressed)
	_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	Updater.update_ready.connect(_on_ready)


func _exit_tree() -> void:
	if _current == self:
		_current = null


func _on_ready(_version: String) -> void:
	_closed = false


func _process(_delta: float) -> void:
	transform = Nav.ui_layer.transform
	var on_offer := offer()
	var show := not on_offer.is_empty() and not _closed and _here()
	if show:
		_fill(on_offer)
		_place()
		show = not _covers_something()
	if show != _card.visible:
		_card.visible = show
		Toast.place()


## The version on offer and whether it is downloaded and ready to install, or an empty array with nothing on offer.
func offer() -> Array:
	var ready := Updater.ready_version
	var out := Updater.available_version
	if Dev.has("update-card"):
		if Dev.get_arg("update-card") == "out":
			out = "1.0.1"
		else:
			ready = "1.0.1"
	if ready != "":
		return [ready, true]
	return [out, false] if out != "" else []


## Whether the game could open again just where it is now.
func _here() -> bool:
	if Windowing.strip or Dev.has("no-hud") or not Nav.current_name in SCREENS or not is_instance_valid(Nav.current):
		return false
	if Nav.current_name == "coast" and Nav.current.has_method("line_state") and Nav.current.line_state() in FISH_ON:
		return false
	return window_now() != "other"


func _fill(version: Array) -> void:
	var key := "%s|%s|%s|%s" % [version[0], version[1], TranslationServer.get_locale(), Settings.large_text]
	if key == _shows:
		return
	_shows = key
	var ready: bool = version[1]
	_text.text = (tr("Version %s is ready") if ready else tr("Version %s is out")) % version[0]
	# The pixel font stays sharp only at whole multiples of its size, so larger text for messages is twice as big.
	if Settings.large_text:
		_text.add_theme_font_size_override("font_size", UiTheme.text_size() * 2)
	else:
		_text.remove_theme_font_size_override("font_size")
	_button.text = tr("Update & restart") if ready else tr("Download")
	_button.disabled = false


## Under the screen's panel in the top left corner, or in that corner on the title, which has none, stepping down past
## the title's name and menu where a larger interface brings them into the corner.
func _place() -> void:
	var at := Vector2(4, 4) + Windowing.safe_top_left
	if _searched != Nav.current or (_found and not is_instance_valid(_corner)):
		_searched = Nav.current
		_corner = null
		for p in Nav.ui.find_children("*", "PanelContainer", true, false):
			if p.get_global_rect().position == at and not p.is_queued_for_deletion():
				_corner = p
				break
		_found = _corner != null
	if _found and is_instance_valid(_corner) and _corner.is_visible_in_tree():
		# A panel filled this frame has its own size only once laid out, but its least size at once.
		at.y += maxf(_corner.size.y, _corner.get_combined_minimum_size().y) + 3.0
	_card.reset_size()
	if Nav.current.has_method("corner_clear"):
		var stepped := true
		while stepped:
			stepped = false
			for c in Nav.current.corner_clear():
				if is_instance_valid(c) and c is Control and c.is_visible_in_tree() and c.get_global_rect().intersects(Rect2(at, _card.size)):
					at.y = c.get_global_rect().end.y + 3.0
					stepped = true
	_card.position = at


## Whether the card where it stands would run off the bottom or cover the open window, old Rufus or a landed fish's
## banner.
func _covers_something() -> bool:
	var here := Rect2(_card.position, _card.size)
	if here.end.y > Nav.ui_view().y:
		return true
	for c in [Nav.ui.get_node_or_null("Window"), Nav.ui.get_node_or_null("CatchCard"), GuideNote.find()]:
		if c is Control and c.is_visible_in_tree() and c.get_global_rect().intersects(here):
			return true
	return false


func _on_pressed() -> void:
	if Updater.ready_version == "":
		if Updater.available_page != "":
			OS.shell_open(Updater.available_page)
		_closed = true
		return
	_button.disabled = true
	if not Updater.install_and_restart():
		_closed = true
		Toast.say("The update will try again when you close the game")


## The card's bottom edge in interface pixels while it shows, or 0, so the messages under the corner's panel go below it.
static func bottom() -> float:
	if is_instance_valid(_current) and _current._card.visible:
		return _current._card.get_rect().end.y
	return 0.0


## The open window by the name the restart opens it again by: "" with none open, or "other" for one it cannot.
static func window_now() -> String:
	if not Ui.window_open():
		return ""
	return WINDOWS.get(str(Nav.ui.get_node("Window").get_meta("title", "")), "other")


## Where the player is, kept across an update's restart: the screen, the slot's game off the title, on the coast the
## place and where the boat lies, and the open window with the logbook's page or the settings' tab.
static func where_now() -> Dictionary:
	var here := {"screen": Nav.current_name}
	if Nav.current_name != "title" and Saves.slot > 0 and not Game.state.is_empty():
		here["slot"] = Saves.slot
	if Nav.current_name == "coast" and is_instance_valid(Nav.current):
		here["place"] = Nav.current.place_id
		here["boat_x"] = Nav.current.boat_x
	var window := window_now()
	if window != "" and window != "other":
		here["window"] = window
	if window == "logbook":
		here["section"] = LogbookPanel._sections()[LogbookPanel.section]
		here["spread"] = LogbookPanel.spread
		here["fish"] = LogbookPanel.selected
	elif window == "settings":
		here["tab"] = SettingsPanel.tab
	return here


## Opens the game where `where_now()` said it was before an update restarted it; false when that game's slot cannot be
## loaded, so the game starts on the title as usual.
static func return_to(back: Dictionary) -> bool:
	var screen := str(back.get("screen", ""))
	if not screen in SCREENS:
		return false
	if screen != "title":
		if not Saves.load_slot(int(back.get("slot", 0))):
			return false
		Game.catch_up()
	var args := {}
	if screen == "coast":
		args = {"place": str(back.get("place", Game.state.get("place", "harbour"))), "boat_x": float(back.get("boat_x", Game.state.get("boat_x", 150.0)))}
	if back.has("window"):
		Nav.screen_changed.connect(func(_screen: String) -> void: _reopen.call_deferred(back), CONNECT_ONE_SHOT)
	Nav.go.call_deferred(screen, args)
	return true


## Opens the window `where_now()` kept, on the screen it belongs to.
static func _reopen(back: Dictionary) -> void:
	var screen := Nav.current_name
	match str(back.get("window", "")):
		"logbook":
			var at := LogbookPanel._sections().find(str(back.get("section", "")))
			if at >= 0:
				LogbookPanel.section = at
				LogbookPanel.spread = int(back.get("spread", 0))
				LogbookPanel.selected = str(back.get("fish", ""))
			LogbookPanel.open(LogbookPanel.section)
		"settings":
			if str(back.get("tab", "")) in SettingsPanel.TABS + SettingsPanel.PHONE_TABS:
				SettingsPanel.tab = str(back["tab"])
			SettingsPanel.open()
		"tackle":
			if screen == "coast" and Nav.current.hud:
				TacklePanel.open(Nav.current.hud.method_buttons["line"])
		"market":
			if screen == "town":
				ShopPanel.market()
		"netmaker":
			if screen == "town":
				ShopPanel.netmaker()
		"boatwright":
			if screen == "town":
				ShopPanel.boatwright()
		"goldsmith":
			if screen == "town":
				ShopPanel.goldsmith()
		"board":
			if screen == "town":
				BoardPanel.open()
		"garum":
			if screen == "shore":
				GarumPanel.open()
		"pond":
			if screen == "shore":
				PondPanel.open(Nav.current.pond)
		"load":
			if screen == "title":
				Nav.current.call("_load")
		"more_games":
			if screen == "title":
				MoreGamesPanel.open()
