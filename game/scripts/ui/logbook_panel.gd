class_name LogbookPanel
## The logbook, drawn as an open book: bookmarks down the side choose a place, the legends or the achievements, the two
## pages list its fish, those not yet caught as dark shapes and a legend by its clue, and clicking one shows its record
## facing it; the achievements are one spread, those earned on the left page and those still to earn on the right, each
## page scrolling, with what each asks.

const SHORT := {"harbour": "Harbour", "rocky_shore": "Rocky shore", "lucrine": "Lucrine", "open_bay": "Open bay", "capri": "Capri",
	"misenum": "Misenum", "legends": "Legends", "achievements": "Achievements"}
const PAGE_W := 186
const PAGE_H := 210
## How many page edges show under each page, the fold between the pages, and the margins of the writing.
const STACK := 3
const SPINE := 4
const TOP := 7
const OUTER := 7
const INNER := 9
const ROWS := 6
const ROW := Vector2(PAGE_W - OUTER - INNER, 30)
## An achievement's row leaves room for its page's scroll bar.
const HONOUR := Vector2(PAGE_W - OUTER - INNER - 6, 34)
const LIST_H := PAGE_H - TOP - 4 - 16
const STAR := "res://assets/art/ui/banner_star.png"
const PICTURE := Vector2(62, 30)
const PAPER := Color8(244, 229, 192)
const EDGE := Color8(140, 102, 71)
const TAB := Color8(212, 181, 133)
const LEATHER := Color8(92, 56, 36)
const SHADOW := Color8(68, 49, 37)

static var section := 0
static var spread := 0
static var selected := ""
static var _paper := {}
static var _shadows := {}
static var _cover: StyleBoxTexture
static var _book: Control
static var _turning := false
## A turn asked for while another is under way, as [section, spread], taken as soon as that one lands.
static var _queued := []
## Whether something shown on the pages changed while a leaf was turning, so they are laid out again when it lands.
static var _stale := false


static func open(at := -1) -> void:
	_stale = false
	var sections := _sections()
	if at < 0:
		var place := str(Game.state.get("place", "harbour"))
		at = sections.find(place) if place in Data.places else 0
	if at >= 0 and at != section:
		section = at
		spread = 0
		selected = ""
	section = posmod(section, sections.size())
	var here: String = sections[section]
	var all := _entries(here)
	var rows := ROWS
	var spreads := 1 if here == "achievements" else maxi(1, ceili(all.size() / float(rows * 2)))
	spread = clampi(spread, 0, spreads - 1)
	var shown := all.slice(spread * rows * 2, (spread + 1) * rows * 2)
	if not shown.has(selected):
		selected = ""
	_prepare()
	var col := Ui.frame("Logbook", 462, 252)
	var win: PanelContainer = col.get_parent()
	win.add_theme_stylebox_override("panel", _cover)
	var top: HBoxContainer = col.get_child(0)
	top.get_child(0).theme_type_variation = "LightHeading"
	if spreads > 1:
		var turn := HBoxContainer.new()
		top.add_child(turn)
		top.move_child(turn, 1)
		Ui.button(turn, "<", func(): _turn(spread - 1)).disabled = spread == 0
		Ui.label(turn, "%d / %d" % [spread + 1, spreads], "LightLabel").auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		Ui.button(turn, ">", func(): _turn(spread + 1)).disabled = spread == spreads - 1
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	col.add_child(row)
	var marks := VBoxContainer.new()
	marks.name = "Bookmarks"
	marks.add_theme_constant_override("separation", 1)
	var tab_list: ScrollContainer = null
	if Windowing.phone:
		# A phone's bookmarks are a fingertip tall, more than the page's height holds, so they scroll beside the book.
		tab_list = ScrollContainer.new()
		tab_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tab_list.custom_minimum_size = Vector2(0, PAGE_H + STACK)
		_light_bar(tab_list.get_v_scroll_bar())
		row.add_child(tab_list)
		tab_list.add_child(marks)
		Ui.touch_scroll(tab_list)
	else:
		row.add_child(marks)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 5)
	marks.add_child(gap)
	for i in sections.size():
		var mark := _bookmark(marks, i, sections[i])
		if tab_list != null and i == section:
			tab_list.ensure_control_visible.call_deferred(mark)
	var book := Control.new()
	book.custom_minimum_size = Vector2(STACK * 2 + PAGE_W * 2 + SPINE, PAGE_H + STACK)
	book.draw.connect(_draw_book.bind(book))
	row.add_child(book)
	_book = book
	var detail_side := 0 if shown.find(selected) >= rows else 1
	var pages := [_page(book, STACK + OUTER), _page(book, STACK + PAGE_W + SPINE + INNER)]
	if here == "achievements":
		_honours(pages, all)
		return
	for side in 2:
		var page: VBoxContainer = pages[side]
		if selected != "" and side == detail_side:
			_detail(page, selected)
			continue
		if side == 0:
			_header(page, here, all)
		else:
			_overall(page)
		for id in shown.slice(side * rows, (side + 1) * rows):
			_entry(page, id)


## Colours a scroll bar that lies on the leather rather than on a page in the bookmarks' tan, so it shows there.
static func _light_bar(bar: VScrollBar) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = SHADOW
	track.set_content_margin(SIDE_LEFT, 2)
	track.set_content_margin(SIDE_RIGHT, 2)
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	for state in [["grabber", TAB], ["grabber_highlight", TAB.lightened(0.18)], ["grabber_pressed", TAB.darkened(0.2)]]:
		var g := StyleBoxFlat.new()
		g.bg_color = state[1]
		bar.add_theme_stylebox_override(state[0], g)


## Opens the logbook at the achievements.
static func open_achievements() -> void:
	open(_sections().find("achievements"))


## Lays the achievements' pages out again while they are open, after the leaf in flight lands if a page is turning.
static func refresh_achievements() -> void:
	if not is_instance_valid(_book) or not Ui.window_open() or not Nav.ui.get_node("Window").is_ancestor_of(_book) 			or _sections()[section] != "achievements":
		return
	if _turning:
		_stale = true
		return
	var kept := _book.find_children("*", "ScrollContainer", true, false).map(func(c): return c.scroll_vertical)
	open(section)
	var lists := _book.find_children("*", "ScrollContainer", true, false)
	for i in mini(kept.size(), lists.size()):
		lists[i].set_deferred("scroll_vertical", kept[i])


static func _sections() -> Array:
	return Data.places.keys() + ["legends", "achievements"]


## The fish written under a place are the ordinary ones first found there; every legend has the legends' own pages, and
## the achievements theirs.
static func _entries(here: String) -> Array:
	if here == "achievements":
		return Data.achievements.map(func(a): return str(a["id"]))
	return Data.fish.keys().filter(func(id):
		var f: Dictionary = Data.fish[id]
		var places: Array = f["places"]
		return here == ("legends" if f["legend"] else (str(places[0]) if not places.is_empty() else "harbour")))


static func _turn(to: int) -> void:
	_flip_to(section, to)


## Turn to another section when a location bookmark is chosen.
static func _bookmark_turn(to: int) -> void:
	_flip_to(to, 0)


## Turns the leaf to another spread or section: the pages as they are now are pictured, the new spread is laid out
## underneath, and a PageTurn leaf carries the old page over with the new one on its back.
static func _flip_to(to_section: int, to_spread: int) -> void:
	if to_section == section and to_spread == spread:
		return
	if _turning:
		_queued = [to_section, to_spread]
		return
	if not is_instance_valid(_book) or not _book.is_inside_tree():
		return
	if Settings.reduced_motion:
		Audio.play("page_turn")
		section = to_section
		spread = to_spread
		selected = ""
		open(section)
		return
	_turning = true
	var direction := 1 if (to_section > section if to_section != section else to_spread > spread) else -1
	var turn := PageTurn.new()
	var shots := turn.capture([_shot(_book, 1 if direction > 0 else 0), _shot(_book, 0 if direction > 0 else 1)], Nav.ui_zoom)
	Audio.play("page_turn")
	section = to_section
	spread = to_spread
	selected = ""
	open(section)
	turn.direction = direction
	turn.left_page = Rect2(STACK, 0, PAGE_W, PAGE_H)
	turn.right_page = Rect2(STACK + PAGE_W + SPINE, 0, PAGE_W, PAGE_H)
	turn.front = shots[0]
	turn.behind = shots[1]
	turn.gutter = func(canvas: Control): _draw_spine(canvas)
	turn.size = _book.size
	turn.landed.connect(_landed)
	# A leaf that landed has already passed the turning on to the next one, so only a leaf cut short clears it.
	turn.tree_exiting.connect(func():
		if turn.progress < 1.0:
			_turning = false
			_queued = [])
	_book.add_child(turn)
	# The new page is pictured a frame later, long before the leaf shows its back, so no one frame does all the work.
	await turn.get_tree().process_frame
	if is_instance_valid(turn):
		var back := _shot(_book, 0 if direction > 0 else 1)
		back["page"] = back["page"].duplicate()
		turn.back = turn.capture([back], Nav.ui_zoom)[0]


## A turn asked for while the last one was under way follows as soon as the leaf lands.
static func _landed() -> void:
	_turning = false
	if not _queued.is_empty():
		var next: Array = _queued
		_queued = []
		_flip_to(next[0], next[1])
	elif _stale:
		refresh_achievements()


## A page of the book as it is laid out, to be pictured with its paper: 0 the left page, 1 the right.
static func _shot(book: Control, side: int) -> Dictionary:
	var pages := book.get_children().filter(func(c): return c is VBoxContainer)
	return {"page": pages[side], "paper": _paper[side == 0], "at": Vector2(OUTER if side == 0 else INNER, TOP),
		"size": Vector2(PAGE_W, PAGE_H), "theme": Nav.ui.theme}


static func _caught(id: String) -> Dictionary:
	return Game.state["logbook"].get(id, {})


## The leather cover and the two pages of paper, made before the book is drawn.
static func _prepare() -> void:
	if _cover == null:
		_cover = StyleBoxTexture.new()
		_cover.texture = _leather()
		_cover.set_texture_margin_all(6)
		_cover.set_content_margin_all(7)
		_cover.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		_cover.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	for gutter_right in [true, false]:
		if not _paper.has(gutter_right):
			_paper[gutter_right] = _make_paper(gutter_right)


## A divider tab beside the book; the open one is the colour of the page.
static func _bookmark(parent: Node, i: int, id: String) -> Button:
	var open_now := i == section
	var b := Button.new()
	b.text = TranslationServer.translate(SHORT.get(id, str(Data.places.get(id, {}).get("name", id))))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = Windowing.touch_px()
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = PAPER if open_now else (TAB.lightened(0.12) if state.begins_with("hover") else TAB)
		box.border_color = EDGE
		box.set_border_width_all(1)
		box.content_margin_left = 5
		box.content_margin_right = 4
		box.content_margin_top = 1
		box.content_margin_bottom = 1
		b.add_theme_stylebox_override(state, box)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, UiTheme.INK if open_now else UiTheme.INK.lightened(0.18))
	b.pressed.connect(func():
		_bookmark_turn(i))
	parent.add_child(b)
	return b


static func _page(book: Control, x: int) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.position = Vector2(x, TOP)
	col.custom_minimum_size = Vector2(ROW.x, PAGE_H - TOP - 4)
	col.add_theme_constant_override("separation", 1)
	book.add_child(col)
	return col


static func _header(page: VBoxContainer, here: String, all: Array) -> void:
	var head := HBoxContainer.new()
	head.custom_minimum_size = Vector2(0, 15)
	page.add_child(head)
	var title: String = {"legends": "Legends of the bay", "achievements": "Achievements"}.get(here, str(Data.places.get(here, {}).get("name", here)))
	Ui.label(head, Ui.upper(title), "Heading").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var have := all.filter(func(id): return _earned(id) if here == "achievements" else not _caught(id).is_empty())
	var count := Ui.label(head, "%d / %d" % [have.size(), all.size()], "Heading")
	count.add_theme_color_override("font_color", UiTheme.MUTED)


## The achievements' spread: those earned under the head of the left page and those still to earn on the right, each
## list scrolling within its page.
static func _honours(pages: Array, all: Array) -> void:
	var earned := all.filter(func(id): return _earned(id))
	var to_earn := all.filter(func(id): return not _earned(id))
	_header(pages[0], "achievements", all)
	var head := HBoxContainer.new()
	head.custom_minimum_size = Vector2(0, 15)
	pages[1].add_child(head)
	Ui.label(head, Ui.upper("Still to earn"), "Heading").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.label(head, str(to_earn.size()), "Heading").add_theme_color_override("font_color", UiTheme.MUTED)
	for side in 2:
		var scroll := ScrollContainer.new()
		scroll.name = "Earned" if side == 0 else "StillToEarn"
		scroll.custom_minimum_size = Vector2(ROW.x, LIST_H)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		pages[side].add_child(scroll)
		Ui.touch_scroll(scroll)
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 1)
		scroll.add_child(list)
		var ids: Array = earned if side == 0 else to_earn
		if ids.is_empty():
			_para(list, "None earned yet." if side == 0 else "Every one earned.", "MutedLabel").custom_minimum_size.x = HONOUR.x
		for id in ids:
			_honour(list, id)


static func _earned(id: String) -> bool:
	return id in Game.state.get("achievements", [])


## One achievement on the page: a starfish, bright once it is earned and a dark shape until then, its name, and what it
## asks.
static func _honour(page: Container, id: String) -> void:
	var a := Achievements.find(id)
	var earned := _earned(id)
	var line := HBoxContainer.new()
	line.name = "Honour_" + id
	line.custom_minimum_size = HONOUR
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 4)
	page.add_child(line)
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(20, HONOUR.y)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(holder)
	var star := TextureRect.new()
	star.name = "Star"
	star.texture = load(STAR) if earned else _shadow("_star", load(STAR))
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.custom_minimum_size = star.texture.get_size() * 2.0
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not earned:
		star.modulate.a = 0.45
	holder.add_child(star)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	var name := _line(words, TranslationServer.translate(str(a.get("name", id))), "" if earned else "MutedLabel")
	name.name = "Name"
	var asks := _two_lines(TranslationServer.translate(str(a.get("text", ""))), HONOUR.x - 24)
	for part in asks:
		if part != "":
			_line(words, part, "MutedLabel").modulate.a = 1.0 if earned else 0.75


## The logbook's total across the bay, at the head of the right-hand page.
static func _overall(page: VBoxContainer) -> void:
	var head := HBoxContainer.new()
	head.custom_minimum_size = Vector2(0, 15)
	head.alignment = BoxContainer.ALIGNMENT_END
	page.add_child(head)
	var kinds: int = Data.fish.size()
	var l := Ui.label(head, TranslationServer.translate("%d of %d kinds caught") % [Game.state["logbook"].size(), kinds], "MutedLabel")
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN


## One fish on the page: its picture or its shadow, its name, and how many and how big, or a legend's clue.
static func _entry(page: VBoxContainer, id: String) -> void:
	var f: Dictionary = Data.fish[id]
	var got := _caught(id)
	var b := Button.new()
	b.custom_minimum_size = ROW
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(UiTheme.INK, 0.07)
	for state in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, hover)
	if id == selected:
		var mark := StyleBoxFlat.new()
		mark.bg_color = PAPER.darkened(0.1)
		mark.border_color = EDGE
		mark.set_border_width_all(1)
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, mark)
	b.pressed.connect(func():
		Audio.play("click", -8.0)
		selected = "" if selected == id else id
		open(section))
	page.add_child(b)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 4)
	b.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.add_child(_picture(id, PICTURE, false, got.is_empty()))
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	var width := ROW.x - PICTURE.x - 4
	if not got.is_empty():
		_line(words, _short_name(f), "")
		_line(words, TranslationServer.translate("x%d, best %s") % [int(got["count"]), Units.weight(float(got["best"]))], "MutedLabel")
	elif f["legend"]:
		var clue := _two_lines(TranslationServer.translate("\"%s\"") % TranslationServer.translate(Legends.clue(id)), width)
		_line(words, clue[0], "MutedLabel")
		_line(words, clue[1], "MutedLabel")
	else:
		_line(words, Data.fish_name(id), "MutedLabel")
		var not_yet := _line(words, "Not yet caught", "MutedLabel")
		not_yet.modulate.a = 0.7


## A legend's name without its "The" (its "short" name), so the longest still fits beside its picture.
static func _short_name(f: Dictionary) -> String:
	return TranslationServer.translate(str(f.get("short", f["name"])))


static func _line(parent: Node, text: String, variation: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS if Ui.sentence_gap() != "" else TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(l)
	return l


## The first two lines of a long text at this width; the second is cut short by its label when it runs on.
static func _two_lines(text: String, width: float) -> Array:
	var font := UiTheme.body_font()
	var gap := Ui.sentence_gap()
	var first := ""
	# Chinese and Japanese leave no spaces between words, so their lines break between letters.
	var words: Array = Array(text.split(" ")) if gap != "" else Array(text.split(""))
	var i := 0
	while i < words.size():
		var next: String = (first + gap + str(words[i])).strip_edges() if first != "" else str(words[i])
		if first != "" and font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.text_size()).x > width:
			break
		first = next
		i += 1
	return [first, gap.join(PackedStringArray(words.slice(i)))]


## A fish's picture, or its dark shape, in a box of this size: at its own size when it fits, doubled for the record
## page when that fits too, and otherwise shrunk smoothly to fit.
static func _picture(id: String, box: Vector2, may_double: bool, dark: bool) -> Control:
	var holder := CenterContainer.new()
	holder.custom_minimum_size = box
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := "res://assets/art/fish/%s.png" % id
	if not ResourceLoader.exists(path):
		return holder
	var tex: Texture2D = _shadow(id, load(path)) if dark else load(path)
	var size := tex.get_size()
	var pic := TextureRect.new()
	pic.texture = tex
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if may_double and size.x * 2.0 <= box.x and size.y * 2.0 <= box.y:
		pic.custom_minimum_size = size * 2.0
	elif size.x <= box.x and size.y <= box.y:
		pic.custom_minimum_size = size
	else:
		pic.custom_minimum_size = (size * minf(box.x / size.x, box.y / size.y)).floor()
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	holder.add_child(pic)
	return holder


## A fish's outline filled with one dark colour, made once for each kind.
static func _shadow(id: String, tex: Texture2D) -> Texture2D:
	if not _shadows.has(id):
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				img.set_pixel(x, y, Color(SHADOW, img.get_pixel(x, y).a))
		_shadows[id] = ImageTexture.create_from_image(img)
	return _shadows[id]


## The whole record of one fish, written on the page facing it, with a button back to the list.
static func _detail(page: VBoxContainer, id: String) -> void:
	var f: Dictionary = Data.fish[id]
	var got := _caught(id)
	var secret: bool = got.is_empty() and f["legend"]
	var head := HBoxContainer.new()
	page.add_child(head)
	var title := _para(head, Ui.upper("A legend" if secret else str(f["name"])), "Heading")
	title.custom_minimum_size.x = 0
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ui.button(head, "Back", func():
		selected = ""
		open(section)).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if not got.is_empty() and str(f.get("latin", "")) != "":
		_para(page, str(f["latin"]).substr(0, 1).to_upper() + str(f["latin"]).substr(1), "MutedLabel")
	var frame := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER.darkened(0.08)
	box.border_color = EDGE
	box.set_border_width_all(1)
	box.set_content_margin_all(2)
	frame.add_theme_stylebox_override("panel", box)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(frame)
	frame.add_child(_picture(id, Vector2(ROW.x - 4, 66), true, got.is_empty()))
	var waters := TranslationServer.translate("Waters: %s.") % Ui.series(f["places"].map(func(p): return Data.lower_of(Data.places[p])))
	if secret:
		_para(page, TranslationServer.translate("\"%s\"") % TranslationServer.translate(Legends.clue(id)), "MutedLabel")
	elif got.is_empty():
		_para(page, "Not yet caught.", "")
		_para(page, waters, "MutedLabel")
		_habits(page, id)
	else:
		_para(page, TranslationServer.translate("Caught %d. Best %s, %s.") % [int(got["count"]), Units.weight(float(got["best"])), TranslationServer.translate(Catalog.grade(id, float(got["best"])))], "")
		if f["legend"]:
			_para(page, "A legend of the bay.", "")
		_para(page, waters, "MutedLabel")
		_habits(page, id)
		_para(page, TranslationServer.translate("Baits: %s.") % Ui.series(f["baits"].map(func(b): return Data.lower_of(Data.bait[b]))), "MutedLabel")


## When and where an ordinary fish is found, if it keeps to a time of day or a depth.
static func _habits(page: VBoxContainer, id: String) -> void:
	var habits := Catalog.habits(id)
	if not habits.is_empty():
		_para(page, TranslationServer.translate("Found %s.") % Ui.series(habits), "MutedLabel")


## A paragraph wrapped at the page's width, which it is given before it goes in so it is measured at that width.
static func _para(page: Container, text: String, variation: String) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(ROW.x, 0)
	l.size.x = ROW.x
	page.add_child(l)
	return l


## Two pages of paper with the edges of the pages under them showing at the sides and bottom, and a shadow running
## into the fold between them.
static func _draw_book(book: Control) -> void:
	var right_x := STACK + PAGE_W + SPINE
	for k in range(STACK, 0, -1):
		var shade := PAPER.darkened(0.12 + 0.1 * (k % 2))
		book.draw_rect(Rect2(STACK - k, k, PAGE_W, PAGE_H), shade)
		book.draw_rect(Rect2(right_x + k, k, PAGE_W, PAGE_H), shade)
	book.draw_rect(Rect2(0, STACK, 1, PAGE_H), EDGE)
	book.draw_rect(Rect2(right_x + PAGE_W + STACK - 1, STACK, 1, PAGE_H), EDGE)
	book.draw_texture(_paper[true], Vector2(STACK, 0))
	book.draw_texture(_paper[false], Vector2(right_x, 0))
	book.draw_rect(Rect2(STACK, 0, PAGE_W, 1), PAPER)
	book.draw_rect(Rect2(right_x, 0, PAGE_W, 1), PAPER)
	_draw_spine(book)


## Keep all four pixels of the gutter visible above the turning leaf, exactly as on the flat book.
static func _draw_spine(canvas: Control) -> void:
	var x := STACK + PAGE_W
	# Keep the lower three pixels open where the page block parts around the binding.
	# The four bands read as a paper edge, recessed crease, deep fold, and reflected light.
	canvas.draw_rect(Rect2(x, 0, 1, PAGE_H), Color8(151, 113, 78))
	canvas.draw_rect(Rect2(x + 1, 0, 1, PAGE_H), Color8(111, 80, 57))
	canvas.draw_rect(Rect2(x + 2, 0, 1, PAGE_H), Color8(75, 55, 43))
	canvas.draw_rect(Rect2(x + 3, 0, 1, PAGE_H), Color8(133, 99, 70))


## A page of paper: a fine grain, a few fibres and age spots, edges a little browned, and a shadow towards the fold.
static func _make_paper(gutter_right: bool) -> Texture2D:
	var img := Image.create(PAGE_W, PAGE_H, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 if gutter_right else 23
	for y in PAGE_H:
		for x in PAGE_W:
			var c := PAPER
			if rng.randf() < 0.14:
				c = c.darkened(0.035)
			var inner := PAGE_W - 1 - x if gutter_right else x
			var edge := mini(PAGE_W - 1 - inner, PAGE_H - 1 - y)
			if edge < 4:
				c = c.darkened(0.07 * (1.0 - edge / 4.0))
			if inner < 16:
				c = c.darkened(0.2 * pow(1.0 - inner / 16.0, 2.0))
			img.set_pixel(x, y, c)
	for i in 70:
		var x := rng.randi_range(3, PAGE_W - 8)
		var y := rng.randi_range(3, PAGE_H - 4)
		for k in rng.randi_range(2, 5):
			img.set_pixel(x + k, y, img.get_pixel(x + k, y).darkened(0.05))
	for i in 9:
		var at := Vector2i(rng.randi_range(6, PAGE_W - 8), rng.randi_range(6, PAGE_H - 8))
		var spot := Color(0.72, 0.52, 0.32)
		img.set_pixelv(at, img.get_pixelv(at).lerp(spot, 0.22))
		img.set_pixelv(at + Vector2i(1, 0), img.get_pixelv(at + Vector2i(1, 0)).lerp(spot, 0.12))
	return ImageTexture.create_from_image(img)


## The cover: grained leather with a tooled line round its edge and brass caps on its corners, cut as a nine-slice.
static func _leather() -> Texture2D:
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in n:
		for x in n:
			var c := LEATHER
			var r := rng.randf()
			if r < 0.12:
				c = c.darkened(0.08)
			elif r < 0.18:
				c = c.lightened(0.05)
			var edge := mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			if edge == 0:
				c = LEATHER.darkened(0.5)
			elif edge == 3:
				c = LEATHER.lightened(0.16)
			img.set_pixel(x, y, c)
	var brass := [Color8(226, 180, 98), Color8(194, 139, 58), Color8(152, 106, 45)]
	for corner in [Vector2i(0, 0), Vector2i(n - 1, 0), Vector2i(0, n - 1), Vector2i(n - 1, n - 1)]:
		var dx := 1 if corner.x == 0 else -1
		var dy := 1 if corner.y == 0 else -1
		for i in 5:
			for j in 5 - i:
				var shade: Color = brass[0] if i + j < 2 else (brass[1] if i + j < 4 else brass[2])
				img.set_pixel(corner.x + dx * i, corner.y + dy * j, shade)
	return ImageTexture.create_from_image(img)
