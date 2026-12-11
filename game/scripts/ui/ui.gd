class_name Ui
## Small helpers for building the interface the same way everywhere.

## As wide as a button is tall, so a button of one letter comes out square.
const BUTTON_MIN_WIDTH := 22.0
## The paper of a window, the darker paper of a tab that is not open, and the line round tabs.
const TAB_OPEN := Color8(245, 227, 185)
const TAB_SHUT := Color8(222, 194, 150)
const TAB_EDGE := Color8(122, 88, 62)

## A denarius, five pixels across, for prices under pictures.
static var COIN: ImageTexture = _coin()
static var _close_icon: ImageTexture


static func _coin() -> ImageTexture:
	var rows := [".ooo.", "oxxxo", "oxoxo", "oxxxo", ".ooo."]
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	for y in 5:
		for x in 5:
			if rows[y][x] != ".":
				img.set_pixel(x, y, UiTheme.GOLD if rows[y][x] == "x" else UiTheme.GOLD.darkened(0.35))
	return ImageTexture.create_from_image(img)


## An amount of money in words, in the Roman silver coin: one denarius, two denarii.
static func coins_text(n: int) -> String:
	return text(coins(n))


## An amount of money kept as words to be read later, in whatever language is chosen by then.
static func coins(n: int) -> Dictionary:
	return say("%d denarius" if n == 1 else "%d denarii", [n])


## Words kept to show later in whatever language is chosen then: an English format and the parts that fill it.
static func say(format: String, args: Variant = []) -> Dictionary:
	return {"say": format, "args": args}


## Words in the player's language: a string translated whole, a say() translated and filled in, or a list of sentences.
static func text(v: Variant) -> String:
	if v is Dictionary and (v as Dictionary).has("say"):
		var format := String(TranslationServer.translate(str(v["say"])))
		var args: Variant = v.get("args", [])
		if args is Dictionary:
			var named := {}
			for k in args:
				named[k] = _part(args[k])
			return format.format(named)
		return format % (args as Array).map(func(a: Variant) -> Variant: return _part(a))
	if v is Array:
		var out := PackedStringArray()
		for part in v:
			var t := text(part)
			if t != "":
				out.append(t)
		return sentence_gap().join(out)
	return String(TranslationServer.translate(str(v))) if str(v) != "" else ""


static func _part(a: Variant) -> Variant:
	return text(a) if (a is String or a is StringName or a is Dictionary or a is Array) else a


## What goes between two sentences: a space, or nothing in Chinese and Japanese, which leave none.
static func sentence_gap() -> String:
	var loc := TranslationServer.get_locale()
	return "" if loc.begins_with("zh") or loc.begins_with("ja") else " "


## Things in a row as words, already in the player's language: "a", "a and b", "a, b and c".
static func list(items: Array) -> String:
	var names := items.map(func(i: Variant) -> String: return str(i))
	if names.size() <= 1:
		return "" if names.is_empty() else names[0]
	return String(TranslationServer.translate(", ")).join(names.slice(0, names.size() - 1)) + TranslationServer.translate(" and ") + names[-1]


## Things one after another, already in the player's language: "a, b, c", or "a、b、c" in Chinese and Japanese.
static func series(items: Array) -> String:
	return String(TranslationServer.translate(", ")).join(PackedStringArray(items.map(func(i: Variant) -> String: return str(i))))


## A heading in capitals, translated first; Turkish keeps the dot on its capital i.
static func upper(s: String) -> String:
	var t := String(TranslationServer.translate(s))
	if TranslationServer.get_locale().begins_with("tr"):
		t = t.replace("i", "İ")
	return t.to_upper()


static func label(parent: Node, text: String, variation := "") -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	parent.add_child(l)
	return l


static func button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.x = maxf(BUTTON_MIN_WIDTH, Windowing.touch_px())
	b.pressed.connect(Audio.play.bind("click", -6.0))
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## Hangs a control from one corner or edge of the view, `at` pixels in from it, so it stays there whatever the
## window's shape: "top_left", "top_right", "bottom_left", "bottom_right", "top" or "bottom" (centred across).
static func hang(c: Control, where: String, at: Vector2, size := Vector2.ZERO) -> void:
	at += inset_for(where, Windowing.safe_top_left, Windowing.safe_bottom_right)
	var right := where.ends_with("right")
	var bottom := where.begins_with("bottom")
	var across := where == "top" or where == "bottom"
	# A control never shrinks below its own size, so one hung in too small a box would grow out of its corner.
	var w := maxf(size.x, c.get_combined_minimum_size().x)
	var h := maxf(size.y, c.get_combined_minimum_size().y)
	c.anchor_left = 0.5 if across else (1.0 if right else 0.0)
	c.anchor_right = c.anchor_left
	c.anchor_top = 1.0 if bottom else 0.0
	c.anchor_bottom = c.anchor_top
	var x0 := -w / 2.0 + at.x if across else (-at.x - w if right else at.x)
	var y0 := -at.y - h if bottom else at.y
	c.offset_left = x0
	c.offset_right = x0 + w
	c.offset_top = y0
	c.offset_bottom = y0 + h


## How much further in a control hung at `where` sits on a phone, clear of the rounded corners and the camera given by
## the insets from the top left and the bottom right; a control centred across is away from the corners already.
static func inset_for(where: String, top_left: Vector2, bottom_right: Vector2) -> Vector2:
	if where == "top" or where == "bottom":
		return Vector2.ZERO
	return Vector2(bottom_right.x if where.ends_with("right") else top_left.x, bottom_right.y if where.begins_with("bottom") else top_left.y)


## A centred window with a heading, for panels.
static func panel(parent: Node, title: String) -> VBoxContainer:
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	parent.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	p.add_child(col)
	if title != "":
		label(col, upper(title), "Heading")
	return col


## A window with a heading, a scrolling list and a close button, replacing any window already open. Returns the list.
static func window(title: String, width := 300.0, height := 200.0) -> VBoxContainer:
	var col := frame(title, width, height)
	var scroll := ScrollContainer.new()
	# The heading's close button is a fingertip tall on a phone, so the list gives up the extra height.
	var heading := maxf(BUTTON_MIN_WIDTH, Windowing.touch_px()) - BUTTON_MIN_WIDTH
	scroll.custom_minimum_size = Vector2(width - 12, minf(height, tallest_window()) - 28 - heading)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	touch_scroll(scroll)
	col.get_parent().set_meta("list", scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)
	# Wrapped words find their height only once laid out, so a phone's window grows again when they do.
	if Windowing.phone:
		var window := col.get_parent()
		list.minimum_size_changed.connect(func(): fit_window(window))
	return list


## An empty, centred window with a heading and a close button, replacing any window already open, over a clear
## backdrop that closes it when clicked. Returns its column, whose first row holds the heading.
static func frame(title: String, width := 300.0, height := 200.0) -> VBoxContainer:
	close_window()
	var back := Control.new()
	back.mouse_filter = Control.MOUSE_FILTER_STOP
	# The backdrop keeps the click, so a click beside a window closes it without also casting or opening a building.
	back.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			back.accept_event()
			close_top())
	Nav.ui.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := PanelContainer.new()
	p.name = "Window"
	p.set_meta("title", title)
	p.custom_minimum_size = Vector2(width, 0)
	p.tree_exiting.connect(back.queue_free)
	Nav.ui.add_child(p)
	# Sized before anything goes in, so wrapped words are measured at its width, and grown evenly both ways if taller.
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	height = minf(height, tallest_window())
	p.offset_left = -roundf(width / 2.0)
	p.offset_right = p.offset_left + width
	p.offset_top = -roundf(height / 2.0)
	p.offset_bottom = p.offset_top + height
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	p.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var head := label(top, upper(title), "Heading")
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_button(top, func(): close_top())
	var fit := func(): fit_window(p)
	p.resized.connect(fit)
	Nav.ui.resized.connect(fit)
	p.tree_exiting.connect(func(): Nav.ui.resized.disconnect(fit))
	# A window whose contents never grow it past the size it opened at is fitted once they are in.
	p.call_deferred("emit_signal", "resized")
	return col


## A window's square close button with its pixel X, a fingertip wide on a phone.
static func close_button(parent: Node, action: Callable) -> Button:
	var close := button(parent, "", action)
	close.name = "Close"
	close.custom_minimum_size = Vector2.ONE * maxf(BUTTON_MIN_WIDTH, Windowing.touch_px())
	close.icon = _close_texture()
	close.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	return close


## The most a window's `height` may be: any on a computer, and on a phone what its short screen holds beside the frame
## round the window.
static func tallest_window() -> float:
	return Nav.ui_view().y - 17.0 if Windowing.phone else INF


## The top of a phone's on-screen keyboard in interface pixels, or INF while it is hidden or on a computer.
static func keyboard_top() -> float:
	var tall := DisplayServer.virtual_keyboard_get_height() if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) else 0
	if tall <= 0:
		return INF
	return Nav.window_to_ui(Vector2(0, DisplayServer.window_get_size().y - tall)).y


## While a phone's keyboard is up, the open window rises until the text field being typed in shows above it, and it
## settles back once the keyboard goes.
static func lift_for_keyboard(keyboard: float) -> void:
	if not window_open():
		return
	var w: Control = Nav.ui.get_node("Window")
	var lifted := float(w.get_meta("lifted", 0.0))
	var focus := w.get_viewport().gui_get_focus_owner()
	var lift := 0.0
	if focus is LineEdit and w.is_ancestor_of(focus):
		lift = Touch.keyboard_lift(focus.get_global_rect().end.y + lifted, keyboard, w.get_global_rect().position.y + lifted)
	if lift != lifted:
		w.offset_top += lifted - lift
		w.offset_bottom += lifted - lift
		w.set_meta("lifted", lift)


## Lets a finger drag a list up and down on a touch screen, even from a button in it.
static func touch_scroll(s: ScrollContainer) -> void:
	var t: Node = load("res://scripts/ui/touch_scroll.gd").new()
	t.scroll = s
	s.add_child(t)


## A chunky arrow pointing left for `dir` below zero and right otherwise, for the buttons a phone rows with.
static func arrow(dir: float) -> ImageTexture:
	var rows := ["....k.....", "...kk.....", "..kkkkkkkk", ".kkkkkkkkk", "kkkkkkkkkk", ".kkkkkkkkk", "..kkkkkkkk", "...kk.....", "....k....."]
	var img := Image.create(10, rows.size(), false, Image.FORMAT_RGBA8)
	var ink := UiTheme.INK if ResourceLoader.exists(UiTheme.DIR + "button.png") else UiTheme.CREAM
	for y in rows.size():
		for x in 10:
			if rows[y][x] == "k":
				img.set_pixel(x if dir < 0.0 else 9 - x, y, ink)
	img.resize(20, rows.size() * 2, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)


## A small pixel X used as the centered icon on every window's close button.
static func _close_texture() -> ImageTexture:
	if _close_icon == null:
		var img := Image.create(6, 6, false, Image.FORMAT_RGBA8)
		var ink := UiTheme.INK if ResourceLoader.exists(UiTheme.DIR + "button.png") else UiTheme.CREAM
		for i in 6:
			img.set_pixel(i, i, ink)
			img.set_pixel(5 - i, i, ink)
		_close_icon = ImageTexture.create_from_image(img)
	return _close_icon


## Draws a window too big for the interface at the most window pixels per pixel that fit it, about its middle, so a
## larger interface never pushes a window past the screen's edges.
static func fit_window(w: Control) -> void:
	if not is_instance_valid(w):
		return
	_grow_list(w)
	var room := Nav.ui_view() - Vector2(4, 4)
	var px := Nav.ui_zoom
	while px > 1 and (w.size.x * px / Nav.ui_zoom > room.x or w.size.y * px / Nav.ui_zoom > room.y):
		px -= 1
	w.pivot_offset = (w.size / 2.0).round()
	w.scale = Vector2.ONE * px / Nav.ui_zoom


## On a phone a window's list grows to show all it holds, as far as the short screen allows, so its last buttons are not
## left out of sight below the fold.
static func _grow_list(w: Control) -> void:
	if not Windowing.phone or not w.has_meta("list"):
		return
	var s: ScrollContainer = w.get_meta("list")
	var lists := s.get_children().filter(func(c: Node) -> bool: return c is Control) if is_instance_valid(s) else []
	if lists.is_empty():
		return
	if not s.has_meta("base"):
		s.set_meta("base", s.custom_minimum_size.y)
	var room := Nav.ui_view().y - 6.0 - (w.size.y - s.size.y)
	var tall := clampf((lists[0] as Control).get_combined_minimum_size().y, float(s.get_meta("base")), maxf(float(s.get_meta("base")), room))
	if tall != s.custom_minimum_size.y:
		s.custom_minimum_size.y = tall


static func close_window() -> void:
	if Nav.ui and Nav.ui.has_node("Window"):
		var w := Nav.ui.get_node("Window")
		w.name = "Closing"
		w.queue_free()


## Has the open window's X, Escape and a click beside it run `action`, such as stepping back to its list.
static func closes_with(action: Callable) -> void:
	if window_open():
		Nav.ui.get_node("Window").set_meta("close", action)


## Closes the open window, its own way when it has one; false when no window is open.
static func close_top() -> bool:
	if not window_open():
		return false
	var w := Nav.ui.get_node("Window")
	if w.has_meta("close"):
		(w.get_meta("close") as Callable).call()
	else:
		close_window()
	return true


## How wide a name drawn by `draw_tag` is, in the pixels it is drawn in.
static func tag_width(text: String) -> float:
	return UiTheme.title_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _tag_size()).x


## A name drawn over the scene in cream on a dark strip, its baseline starting at `at`, as the town, the pond and the
## bay map name what the pointer is on.
static func draw_tag(canvas: CanvasItem, at: Vector2, text: String) -> void:
	var size := _tag_size()
	canvas.draw_rect(Rect2(at + Vector2(-3, -size), Vector2(tag_width(text) + 6, size + 3)), Color(UiTheme.INK, 0.85))
	canvas.draw_string(UiTheme.title_font(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UiTheme.CREAM)


static func _tag_size() -> int:
	return UiTheme.heading_size()


## Gives a control a tip shown when the pointer rests on it, drawn by the Tips autoload at the interface's size.
static func tip_on(c: Control, text: String) -> Control:
	c.set_meta("tip", text)
	if c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		c.mouse_filter = Control.MOUSE_FILTER_PASS
	return c


static func window_open() -> bool:
	return Nav.ui != null and Nav.ui.has_node("Window")


## Any window covers a phone's short screen except one hung beside a control, as the tackle is above the boat's bar.
static func window_covers() -> bool:
	return Windowing.phone and window_open() and not Nav.ui.get_node("Window").has_meta("hung")


## Puts the money in the open window's heading on a phone, where the window hides the bar that shows it.
static func purse() -> void:
	if not Windowing.phone or not window_open():
		return
	var close: Control = Nav.ui.get_node("Window").find_child("Close", true, false)
	var money := label(close.get_parent(), "", "MutedLabel")
	money.name = "Purse"
	close.get_parent().move_child(money, close.get_index())
	var show := func(): money.text = coins_text(int(Game.state["denarii"]))
	show.call()
	Game.changed.connect(show)
	money.tree_exiting.connect(func(): Game.changed.disconnect(show))


## One line of a list: text on the left, and a button on the right when there is something to do.
static func row(list: Control, text: String, action_text := "", action := Callable(), enabled := true) -> HBoxContainer:
	var r := HBoxContainer.new()
	list.add_child(r)
	var l := label(r, text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if action_text != "":
		var b := button(r, action_text, action)
		b.disabled = not enabled
	return r


## A line of a window naming something on the left, wrapped if long, with a short button for it on the right: On or
## Off, or the choice it is at, which a click steps on.
static func setting(parent: Node, text: String, value: String, action: Callable, width := 270.0) -> Button:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	parent.add_child(r)
	var l := label(r, text)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width - 76.0
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var b := button(r, value, action)
	b.custom_minimum_size.x = 70
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


## A setting that is on or off, shown as a button reading On or Off.
static func on_off(parent: Node, text: String, on: bool, action: Callable, width := 270.0) -> Button:
	return setting(parent, text, TranslationServer.translate("On") if on else TranslationServer.translate("Off"), action, width)


## A row of paper tabs over a page, with a rule along its foot that the open tab stands on.
static func tab_row(parent: Node) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 1)
	r.draw.connect(func(): r.draw_rect(Rect2(0, r.size.y - 1, r.size.x, 1), TAB_EDGE))
	parent.add_child(r)
	var indent := Control.new()
	indent.custom_minimum_size = Vector2(3, 0)
	r.add_child(indent)
	return r


## A paper tab in a `tab_row`: the open one is taller and the colour of the page, the others shorter and darker.
static func tab_button(parent: Node, text: String, open: bool, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.set_pressed_no_signal(open)
	b.size_flags_vertical = Control.SIZE_SHRINK_END
	# On a phone the closed tabs grow to a fingertip's height, and the open one stands as much taller as before.
	var grow := maxi(0, ceili((Windowing.touch_px() - UiTheme.body_font().get_height(UiTheme.text_size()) - 4.0) / 2.0))
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var shown: bool = state.ends_with("pressed")
		var box := StyleBoxFlat.new()
		box.anti_aliasing = false
		box.bg_color = TAB_OPEN if shown else (TAB_SHUT.lightened(0.12) if state == "hover" else TAB_SHUT)
		box.border_color = TAB_EDGE
		box.border_width_left = 1
		box.border_width_right = 1
		box.border_width_top = 1
		box.border_width_bottom = 0 if shown else 1
		box.corner_radius_top_left = 2
		box.corner_radius_top_right = 2
		box.content_margin_left = 7
		box.content_margin_right = 7
		box.content_margin_top = (4 if shown else 2) + grow
		box.content_margin_bottom = (3 if shown else 2) + grow
		b.add_theme_stylebox_override(state, box)
	for c in ["font_color", "font_hover_color"]:
		b.add_theme_color_override(c, UiTheme.MUTED)
	for c in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, UiTheme.INK)
	b.pressed.connect(Audio.play.bind("tab", -4.0))
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## A button showing a picture with a tip on hover, for the shops, the tackle and the boat's bar: `caption` (a price or
## a count) sits under the picture, and a chosen tile is ringed in gold.
static func tile(parent: Node, picture: Texture2D, caption: String, tip: String, action: Callable, enabled := true,
		chosen := false, size := Vector2(40, 40)) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = size
	tip_on(b, tip)
	b.disabled = not enabled
	b.pressed.connect(Audio.play.bind("click", -6.0))
	b.pressed.connect(action)
	parent.add_child(b)
	var under := 11.0 if caption != "" else 0.0
	var pic := TextureRect.new()
	pic.name = "Picture"
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = 3
	pic.offset_top = 3
	pic.offset_right = -3
	pic.offset_bottom = -3 - under
	if picture:
		pic.texture = ItemArt.fitted(picture, Vector2(size.x - 6.0, size.y - 6.0 - under))
	pic.modulate.a = 1.0 if enabled else 0.4
	b.add_child(pic)
	if caption != "":
		var l := Label.new()
		l.name = "Caption"
		l.text = caption
		l.theme_type_variation = "Heading"
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_top = -under - 4
		l.offset_bottom = -4
		b.add_child(l)
	var ring := Panel.new()
	ring.name = "Ring"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var gold := StyleBoxFlat.new()
	gold.draw_center = false
	gold.set_border_width_all(1)
	gold.border_color = UiTheme.GOLD
	ring.add_theme_stylebox_override("panel", gold)
	b.add_child(ring)
	choose(b, chosen)
	return b


## A tile with its price under the picture, after a small gold coin.
static func price_tile(parent: Node, picture: Texture2D, price: int, tip: String, action: Callable, enabled := true,
		size := Vector2(40, 40)) -> Button:
	var t := tile(parent, picture, str(price), tip, action, enabled, false, size)
	var words := UiTheme.title_font().get_string_size(str(price), HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.heading_size()).x
	var coin := TextureRect.new()
	coin.texture = COIN
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.position = Vector2(roundf((size.x - words) / 2.0) - 4.0, size.y - 12.0)
	t.add_child(coin)
	t.get_node("Caption").offset_left += 3
	t.get_node("Caption").offset_right += 3
	return t


## Rings a tile in gold, or takes the ring away.
static func choose(t: Button, on: bool) -> void:
	t.set_meta("chosen", on)
	t.get_node("Ring").visible = on


## A speech bubble over someone's head, as in Farmus Maximus: a small parchment note with a tail pointing down at them
## that fades after a few seconds; a new one replaces any still showing. `at`, and `follow` that keeps it over a
## speaker who moves, are in view pixels, where the world is drawn on the screen.
static func speech(at: Vector2, text: String, follow := Callable()) -> PanelContainer:
	for old in Nav.ui.get_children():
		if old.has_meta("speech"):
			old.free()
	var paper := Color(0.99, 0.95, 0.86)
	var bubble := PanelContainer.new()
	bubble.set_meta("speech", true)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = paper
	box.border_color = UiTheme.INK
	box.set_border_width_all(1)
	box.set_content_margin_all(4)
	bubble.add_theme_stylebox_override("panel", box)
	Nav.ui.add_child(bubble)
	var words := label(bubble, text)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size.x = 140
	var tail := Control.new()
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tail.draw.connect(func():
		for k in 4:
			tail.draw_rect(Rect2(-3 + k, k, 7 - k * 2, 1), UiTheme.INK if k == 3 else paper)
			tail.draw_rect(Rect2(-4 + k, k, 1, 1), UiTheme.INK)
			tail.draw_rect(Rect2(3 - k, k, 1, 1), UiTheme.INK))
	bubble.add_child(tail)
	var place := func(_t := 0.0) -> void:
		if not is_instance_valid(bubble):
			return
		var spot := Nav.to_ui(follow.call() if follow.is_valid() else at)
		bubble.reset_size()
		var room := Nav.ui_view()
		var pos := (spot - Vector2(bubble.size.x / 2.0, bubble.size.y + 4.0)).round()
		bubble.position = pos.clamp(Vector2(2, 2), room - bubble.size - Vector2(2, 2))
		tail.position = Vector2(roundf(spot.x - bubble.position.x), bubble.size.y - 1.0)
	place.call()
	var tween := bubble.create_tween()
	tween.tween_property(bubble, "modulate:a", 1.0, 0.15).from(0.0)
	tween.parallel().tween_method(place, 0.0, 1.0, 4.0)
	tween.tween_property(bubble, "modulate:a", 0.0, 0.5)
	tween.tween_callback(bubble.queue_free)
	return bubble


static func fish_text(f: Dictionary) -> String:
	var name := Data.fish_name(f["fish"])
	var lb := Units.weight(float(f["pounds"]))
	if f.get("salted", false):
		return TranslationServer.translate("%s, %s, salted") % [name, lb]
	if f.get("live", false):
		return TranslationServer.translate("%s, %s, alive") % [name, lb]
	return TranslationServer.translate("%s, %s, %d%% fresh") % [name, lb, int(roundf(float(f.get("fresh", 1.0)) * 100.0))]
