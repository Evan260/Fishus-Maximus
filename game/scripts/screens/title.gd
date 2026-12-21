extends Node2D
## The title: the harbour at sunset with Continue, New game, Load, Settings, More games and Quit. It is built from the
## coast's own pieces with the camera held still, so it always looks as the game does: the sky with its drifting clouds,
## the town, the lighthouse and the headland, the land carried on down under the water, the sand, the murk and the fish.
## It runs before any game is loaded, so it reads nothing from a game and changes nothing in one.

const PLACE := "harbour"
const HOUR := 19.3
const SEASON := "summer"
## Where the camera rests in a 480 by 270 view; a view of another shape is centred on the same spot.
const AT := Vector2(60, CoastCamera.HOME_Y)

var place := {}
var seabed: Seabed
var cam := AT
var swimmers: Swimmers
var _time := 0.0
var _sky: SkyView
var _lit: Node2D
var _layers: ParallaxLayers
var _floor: FloorView
var _water: WaterView
var _ground: GroundView
var _surface: Node2D
var _land: UnderLand
var _murk: Murk
var _menu: VBoxContainer
## The dog being chosen for a new game, as in Farmus: its breed and coat, its picture, the labels between the arrows
## and its name.
var _dog_choice := {"breed": "hound", "coat": "golden"}
var _dog_picture: TextureRect
var _dog_labels := {}
var _dog_name: LineEdit
var _heading: Label
## "Demo" under the name, in the demo and on a phone that sells the full game, where it shows until it is bought.
var _demo: Label
var _sub: Label
var _version: Label


func enter(_args: Dictionary) -> void:
	place = Data.places[PLACE]
	seabed = Seabed.new(place["seabed"])
	_build()
	Windowing.view_changed.connect(_place)
	_place()
	swimmers.populate()
	Audio.set_ambience({"gulls": 0.15, "cicadas": 0.2})
	_show_menu()
	FullGame.changed.connect(_on_store_changed)


func _exit_tree() -> void:
	if is_instance_valid(_sky):
		_sky.queue_free()


## The coast's pieces in the coast's own order, so each is drawn over what it is drawn over in the game.
func _build() -> void:
	_sky = SkyView.new()
	Nav.sky.add_child(_sky)
	_lit = Node2D.new()
	add_child(_lit)
	_layers = ParallaxLayers.new()
	_layers.sky = _sky
	_lit.add_child(_layers)
	_layers.build(place["layers"])
	_floor = FloorView.new()
	_floor.z_index = -8
	_floor.bake(place, seabed)
	_lit.add_child(_floor)
	_water = WaterView.new()
	_water.depth = float(place["depth"])
	_water.z_index = -10
	_lit.add_child(_water)
	_ground = GroundView.new()
	_ground.build(seabed, float(place["width"]), float(place.get("ground_below", 24)))
	_ground.z_index = -6
	_lit.add_child(_ground)
	swimmers = Swimmers.new()
	swimmers.z_index = -4
	swimmers.with_legends = false
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	swimmers.setup(PLACE, seabed, rng)
	swimmers.hour = HOUR
	swimmers.season = SEASON
	_lit.add_child(swimmers)
	_surface = Node2D.new()
	_surface.draw.connect(func(): WaterView.draw_surface(_surface, cam, _time))
	_lit.add_child(_surface)
	# These shade the lit picture under them, so inside the light they would tint it a second time.
	_land = UnderLand.new(place)
	_land.z_index = _water.z_index
	add_child(_land)
	_murk = Murk.new()
	_murk.z_index = swimmers.z_index
	_murk.set_depth(float(place["depth"]))
	add_child(_murk)


## Centres the camera's resting spot in the view, as far as the harbour reaches, and lays the menu over it.
func _place() -> void:
	var view := Nav.view()
	cam = Vector2(clampf(AT.x + (Nav.SIZE.x - view.x) / 2.0, 0.0, float(place["width"]) - view.x), AT.y - Nav.offset().y)
	_relayout()
	if is_instance_valid(_menu):
		# Each line keeps its place on the scene, but a larger interface pushes the next one down rather than overlap it.
		var heading := roundf(_row(26))
		var sub := maxf(roundf(_row(46)), heading + 20)
		if is_instance_valid(_demo) and _demo.visible:
			Ui.hang(_demo, "top", Vector2(0, heading + 19), Vector2(0, 12))
			sub = maxf(sub, heading + 33)
		var menu := maxf(roundf(_row(120)), sub + 24)
		menu = maxf(sub + 16, minf(menu, Nav.ui_view().y - _menu.get_combined_minimum_size().y - 6))
		Ui.hang(_heading, "top", Vector2(0, heading), Vector2(0, 20))
		Ui.hang(_sub, "top", Vector2(0, sub), Vector2(0, 14))
		Ui.hang(_menu, "top", Vector2(0, menu), Vector2(100, 0))
		# The version takes a fingertip's taps, reaching up and left from where it is drawn.
		Ui.hang(_version, "bottom_right", Vector2(4, 2), Vector2.ONE * Windowing.touch_px())


## What a card hung in the top left corner steps down past: the game's name, the lines under it and the menu.
func corner_clear() -> Array:
	return [_heading, _demo, _sub, _menu]


## A row of the 480 by 270 scene in interface pixels.
func _row(y: float) -> float:
	return Nav.to_ui(Vector2(0, y + Nav.offset().y)).y


func _process(delta: float) -> void:
	_time += delta
	swimmers.step(delta, null, "")
	_relayout()


func _relayout() -> void:
	_sky.follow(cam, HOUR, "clear")
	_layers.time = _time
	_layers.place(cam)
	_floor.place_at(cam)
	_water.cam = cam
	_water.time = _time
	_lit.modulate = Color(SkyView.light(HOUR), 1.0)
	_land.place_at(cam)
	_murk.place_at(cam, _lit.modulate)
	swimmers.cam = cam
	_water.queue_redraw()
	_ground.place_at(cam)
	_surface.queue_redraw()


func _show_menu() -> void:
	for c in Nav.ui.get_children():
		c.queue_free()
	_heading = Ui.label(Nav.ui, "FISHUS MAXIMUS", "Title")
	# The game's name is Silkscreen in every language.
	_heading.add_theme_font_override("font", UiTheme.name_font())
	_heading.add_theme_font_size_override("font_size", 16)
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_heading.add_theme_color_override("font_outline_color", UiTheme.INK)
	_heading.add_theme_constant_override("outline_size", 4)
	_demo = null
	if Game.is_demo() or FullGame.sold_here():
		_demo = Ui.label(Nav.ui, Ui.upper("Demo"), "Heading")
		_demo.name = "Demo"
		# A phone selling the full game shows its limits without calling itself a demo, which App Review refuses.
		_demo.visible = Game.is_demo() and not FullGame.sold_here()
		_demo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_demo.add_theme_color_override("font_color", UiTheme.GOLD)
		_demo.add_theme_color_override("font_outline_color", UiTheme.INK)
		_demo.add_theme_constant_override("outline_size", 3)
	_sub = Ui.label(Nav.ui, "A fishing life on the Bay of Naples, AD 72", "LightLabel")
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.add_theme_color_override("font_outline_color", UiTheme.INK)
	_sub.add_theme_constant_override("outline_size", 2)
	_version = Ui.label(Nav.ui, "v" + str(ProjectSettings.get_setting("application/config/version", "")), "LightLabel")
	_version.name = "Version"
	_version.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_version.modulate.a = 0.7
	_version.add_theme_color_override("font_outline_color", UiTheme.INK)
	_version.add_theme_constant_override("outline_size", 2)
	_version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_version.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_version.mouse_filter = Control.MOUSE_FILTER_STOP
	_version.gui_input.connect(_on_version_input)
	_menu = VBoxContainer.new()
	_menu.custom_minimum_size = Vector2(100, 0)
	_menu.add_theme_constant_override("separation", 4)
	Nav.ui.add_child(_menu)
	var last := _latest_slot()
	if last > 0:
		Ui.button(_menu, "Continue", func(): _play(last))
	var fresh := Ui.button(_menu, "New game", _new_game)
	# A game is never written over, so with every slot taken one has to be deleted first.
	if Saves.free_slot() == 0:
		fresh.disabled = true
		Ui.tip_on(fresh, "You already keep three games. Delete one to start another.")
	if last > 0:
		Ui.button(_menu, "Load", _load)
	DemoEnd.full_game_button(_menu)
	# Settings and More games share a row, so a phone's fingertip-tall buttons all fit on its screen.
	var row := HBoxContainer.new()
	row.name = "SettingsRow"
	row.add_theme_constant_override("separation", 4)
	_menu.add_child(row)
	Ui.button(row, "Settings", func(): SettingsPanel.open()).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MoreGamesPanel.menu_button(row).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# A phone game is put away rather than quit, so a phone has no Quit.
	if not Windowing.phone:
		Ui.button(_menu, "Quit", quit_game)
	_place()


## A phone's back gesture on the title asks first, since a stray swipe would otherwise end the game.
func ask_quit() -> void:
	var col := Ui.frame("Quit the game?", 200, 64)
	var row := HBoxContainer.new()
	row.name = "QuitRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	var quit := Ui.button(row, "Quit", quit_game)
	quit.name = "Quit"
	var keep := Ui.button(row, "Keep playing", Ui.close_window)
	keep.name = "KeepPlaying"


## The close notification goes out first, so the window's size and the settings are kept as when closing the window.
func quit_game() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	Audio.quit()


## The store's price arrived or the full game was bought, which changes the unlock button and the word Demo.
func _on_store_changed() -> void:
	if is_instance_valid(_demo):
		_demo.visible = Game.is_demo() and not FullGame.sold_here()
	# Deferred, so the menu has given up the hidden button's room before it is hung again.
	_place.call_deferred()


## Five quick taps on the version open the box for Google Play's reviewer code while the full game is locked.
func _on_version_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if FullGame.review_tap(Time.get_ticks_msec() / 1000.0):
			_review_code()


## The window for the code that opens the full game for Google Play's reviewers, in English since only they see it.
func _review_code() -> void:
	var list := Ui.window("Reviewer code", 260, 84)
	Nav.ui.get_node("Window").auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# The message and the buttons sit above and beside the field, which a phone's keyboard stops just below.
	var wrong := Ui.label(list, "That code isn't right.")
	wrong.add_theme_color_override("font_color", UiTheme.RED)
	wrong.visible = false
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	list.add_child(row)
	var field := LineEdit.new()
	field.name = "ReviewCode"
	field.placeholder_text = "XXXX-XXXX-XXXX"
	field.max_length = 20
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(field)
	var enter := func():
		if FullGame.redeem(field.text):
			Ui.close_window()
		else:
			wrong.visible = true
	field.text_submitted.connect(func(_t): enter.call())
	Ui.button(row, "OK", enter)
	Ui.button(row, "Cancel", func(): Ui.close_window())
	field.grab_focus.call_deferred()


## The slot played most recently, or 0 when there are no saves.
func _latest_slot() -> int:
	var best := 0
	var when := -1.0
	for n in range(1, Saves.SLOTS + 1):
		var path := Saves.path_for(n)
		if FileAccess.file_exists(path) and FileAccess.get_modified_time(path) > when:
			when = FileAccess.get_modified_time(path)
			best = n
	return best


func _play(n: int) -> void:
	if Saves.load_slot(n):
		Game.catch_up()
		Nav.go("coast", {"place": str(Game.state.get("place", "harbour"))})


func _new_game() -> void:
	var slot := Saves.free_slot()
	if slot == 0:
		return
	var list := Ui.window("A new game", 300, 196)
	Ui.label(list, "Your name", "MutedLabel")
	var name := LineEdit.new()
	name.text = "Marcus"
	name.max_length = 16
	list.add_child(name)
	Ui.label(list, "Your dog, who rides in the bow", "MutedLabel")
	_dog_choice = {"breed": "hound", "coat": "golden"}
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	list.add_child(row)
	_dog_picture = TextureRect.new()
	_dog_picture.custom_minimum_size = Vector2(72, 60)
	_dog_picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(_dog_picture)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	row.add_child(col)
	_dog_labels["breed"] = _chooser(col, _step_breed)
	_dog_labels["coat"] = _chooser(col, _step_coat)
	_dog_name = LineEdit.new()
	_dog_name.text = Dogs.DEFAULT_NAME
	_dog_name.max_length = 14
	_dog_name.placeholder_text = "Its name"
	col.add_child(_dog_name)
	_show_dog()
	Ui.button(list, "Set out", func():
		_begin(name.text, slot)
		Nav.go("coast", {"place": "harbour", "first": true}))


## Starts the new game chosen in the window: you, your dog as chosen, saved in its slot.
func _begin(your_name: String, slot: int) -> void:
	var dog_name := _dog_name.text.strip_edges()
	Game.new_game(your_name.strip_edges() if your_name.strip_edges() != "" else "Marcus", _dog_choice["breed"], _dog_choice["coat"],
		dog_name if dog_name != "" else Dogs.DEFAULT_NAME)
	Saves.slot = slot
	Saves.save(slot)
	Ui.close_window()


## A row with arrows either side of a label, for stepping through a list of choices.
func _chooser(parent: Node, step: Callable) -> Label:
	var r := HBoxContainer.new()
	parent.add_child(r)
	Ui.button(r, "<", func(): step.call(-1))
	var label := Ui.label(r, "")
	# The label takes the room between the arrows, so both rows are the same width and their arrows line up.
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	Ui.button(r, ">", func(): step.call(1))
	return label


func _step_breed(by: int) -> void:
	var breeds := Dogs.breeds()
	_dog_choice["breed"] = breeds[posmod(breeds.find(_dog_choice["breed"]) + by, breeds.size())]
	# Each breed has its own coats, so the coat starts again from that breed's first.
	_dog_choice["coat"] = Dogs.coats(_dog_choice["breed"]).keys()[0]
	_show_dog()


func _step_coat(by: int) -> void:
	var coats := Dogs.coats(_dog_choice["breed"]).keys()
	_dog_choice["coat"] = coats[posmod(coats.find(_dog_choice["coat"]) + by, coats.size())]
	_show_dog()


func _show_dog() -> void:
	var frames := Dogs.frames(_dog_choice["breed"], "sit_east", _dog_choice["coat"])
	_dog_picture.texture = frames[0] if not frames.is_empty() else null
	_dog_labels["breed"].text = tr(Dogs.NAMES[_dog_choice["breed"]])
	_dog_labels["coat"].text = tr(Dogs.coats(_dog_choice["breed"])[_dog_choice["coat"]])


func _load() -> void:
	var list := Ui.window("Load a game", 300, 170)
	for n in range(1, Saves.SLOTS + 1):
		var info := Saves.slot_info(n)
		var slot: int = n
		if info.is_empty():
			Ui.row(list, tr("Slot %d: empty") % n)
			continue
		var r := Ui.row(list, tr("Slot %d: %s, day %d, chapter %d") % [n, info["name"], int(info["day"]), int(info["chapter"])], "Play", func(): _play(slot))
		Ui.button(r, "Delete", func(): _confirm_delete(slot, info))


## A game cannot be brought back, so deleting one asks for the word typed out, which no stray click can do.
func _confirm_delete(slot: int, info: Dictionary) -> void:
	var list := Ui.window("Delete a game", 260, 140)
	Ui.closes_with(_load)
	var word := tr("delete")
	var fish := int(info.get("fish", 0))
	var gone_text := tr("%s's game, on day %d with %d kinds of fish caught, will be gone for good. Type \"%s\" to delete it.") % [info["name"], int(info["day"]), fish, word]
	if fish == 1:
		gone_text = tr("%s's game, on day %d with 1 kind of fish caught, will be gone for good. Type \"%s\" to delete it.") % [info["name"], int(info["day"]), word]
	var ask := Ui.label(list, gone_text)
	ask.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var field := LineEdit.new()
	field.placeholder_text = word
	field.max_length = 20
	list.add_child(field)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	list.add_child(row)
	# The English word works in every language too, for a player whose keyboard cannot easily type the translated one.
	var typed := func(t: String) -> bool: return t.strip_edges().to_lower() in [word.to_lower(), "delete"]
	var gone := func():
		if not typed.call(field.text):
			return
		Saves.delete(slot)
		if Saves.slot == slot:
			Saves.slot = 0
		# The menu is laid out again, so Continue goes to a save that is still there, or goes with the last.
		_show_menu()
		if _latest_slot() > 0:
			_load()
	var delete := Ui.button(row, "Delete", gone)
	delete.disabled = true
	field.text_changed.connect(func(t: String): delete.disabled = not typed.call(t))
	field.text_submitted.connect(func(_t): gone.call())
	Ui.button(row, "Cancel", _load)
	field.grab_focus.call_deferred()
