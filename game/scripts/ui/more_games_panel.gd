class_name MoreGamesPanel
## The other Slow Sunday games, opened from More games on the title: a card for each with its icon, its name and what
## it is about, which opens its page on the store this copy came from. On Steam the button hides until the other games
## have App IDs in data/more_games.json.

## This game's id in data/more_games.json, which leaves it out of its own list.
const GAME_ID := "fishus"
## An icon is drawn a quarter of its 256 pixel picture, one of its pixels to each interface pixel, as the other pictures are.
const ICON := 64
const CARD_WIDTH := 112.0
const CARD_GAP := 6.0
## The room inside a card's painted frame round its picture and words.
const CARD_PAD := 6.0
## The studio's news signup, tagged with where the player came from.
const NEWS := "https://slowsundaygames.com/news/?from=fishus-game"

static var _icons := {}


## The other games on this copy's store, each with its page as "url".
static func games() -> Array:
	return MoreGames.others(GAME_ID)


## The title's More games button, shown only while the store has another game to show.
static func menu_button(parent: Node, listed := games()) -> Button:
	var b := Ui.button(parent, "More games", func(): open())
	b.name = "MoreGames"
	b.visible = not listed.is_empty()
	return b


## The window of cards, side by side, closed by its X, Escape, a click beside it or a phone's back gesture.
static func open(listed := games()) -> void:
	var across := listed.size() * CARD_WIDTH + maxf(0.0, listed.size() - 1.0) * CARD_GAP
	var col := Ui.frame("More from Slow Sunday Games", maxf(240.0, across + 12.0), 190.0)
	col.add_theme_constant_override("separation", 6)
	var row := HBoxContainer.new()
	row.name = "Cards"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(CARD_GAP))
	col.add_child(row)
	for game in listed:
		_card(row, game)
	var signup := func(): OS.shell_open(NEWS)
	var news := Ui.button(col, "Get an email when a new game comes out", signup)
	news.name = "News"


## One game's card: the whole card is a button, with its picture, name and line about it laid on the wood.
static func _card(parent: Node, game: Dictionary) -> Button:
	var b := Button.new()
	b.name = str(game.get("id", "Card"))
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.x = CARD_WIDTH
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBox = UiTheme.build().get_stylebox(state, "Button").duplicate()
		# A card is far taller than a button, so the wood repeats its planks at their own size rather than widening them.
		if box is StyleBoxTexture:
			(box as StyleBoxTexture).axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		b.add_theme_stylebox_override(state, box)
	b.pressed.connect(Audio.play.bind("click", -6.0))
	b.pressed.connect(func(): OS.shell_open(page(game, Awards.steam_running())))
	parent.add_child(b)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 4)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = CARD_PAD
	col.offset_top = CARD_PAD
	col.offset_right = -CARD_PAD
	col.offset_bottom = -CARD_PAD
	b.add_child(col)
	var pic := TextureRect.new()
	pic.name = "Icon"
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	pic.custom_minimum_size = Vector2(ICON, ICON)
	pic.texture = icon(str(game.get("icon", "")))
	col.add_child(pic)
	var name := Ui.label(col, str(game.get("name", "")), "Heading")
	name.name = "GameName"
	name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# Game names are always in Silkscreen, as this game's own name is on the title.
	name.add_theme_font_override("font", UiTheme.name_font())
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var pitch := Ui.label(col, TranslationServer.translate(str(game.get("pitch", ""))))
	pitch.name = "Pitch"
	pitch.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	pitch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pitch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for l in [name, pitch]:
		l.custom_minimum_size.x = CARD_WIDTH - 2.0 * CARD_PAD
	# The button is not a container, so it takes the height its words wrap to once they are laid out.
	var fit := func(): b.custom_minimum_size.y = col.get_combined_minimum_size().y + 2.0 * CARD_PAD
	col.minimum_size_changed.connect(fit)
	fit.call()
	return b


## The page a card opens: on Steam, inside the Steam client while it runs, and otherwise the store's own link.
static func page(game: Dictionary, steam_running: bool, on := MoreGames.store()) -> String:
	if on == "steam" and steam_running:
		return MoreGames.steam_client_url(game)
	return str(game.get("url", ""))


## A game's icon averaged down to `ICON` pixels, as the game's own icon is for its small sizes, kept by its path.
static func icon(path: String) -> Texture2D:
	if not _icons.has(path):
		var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
		if tex == null:
			return null
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		while img.get_width() >= ICON * 2 and img.get_height() >= ICON * 2:
			img.shrink_x2()
		_icons[path] = ImageTexture.create_from_image(img)
	return _icons[path]
