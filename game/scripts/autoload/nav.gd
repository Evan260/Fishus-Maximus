extends Node
## Switches between screens with a short fade. The game is laid out for 480 by 270 game pixels and drawn in `port` at
## the window's resolution, each game pixel a whole number of window pixels; the view grows a little past that to fill
## a window of another shape, so screens centre their scenery with `offset()` and the interface hangs from the view's
## edges.

signal screen_changed(screen: String)

const SIZE := Vector2(480, 270)
## The least room, in interface pixels, a larger interface needs for the boat's bars along the top and the bottom.
const UI_LEAST := Vector2(360, 200)
## The same in the desktop strip, where its controls widen the strip to fit them.
const STRIP_UI_LEAST := Vector2(0, 60)
## The game's zoom at and under which every interface size is drawn a step larger: a window about 800 pixels tall or
## less, such as 1280 by 720 or the Steam Deck's 1280 by 800, where a step under the game's zoom is one window pixel.
const SMALL_ZOOM := 2
## The share of the rows `cover` crops from a screen's picture that comes off its top, the sky, rather than its ground.
const CROP_TOP := 0.85
const SCREENS := {
	"title": "res://scripts/screens/title.gd",
	"coast": "res://scripts/coast/coast_screen.gd",
	"town": "res://scripts/town/town_screen.gd",
	"shore": "res://scripts/shore/shore_screen.gd",
	"map": "res://scripts/map/bay_map.gd",
}

## Every screen, its interface and the fade, laid out in game pixels and drawn at the window's resolution, so a picture
## stays crisp while it moves by fractions of a game pixel.
var port: SubViewport
## Drawn behind the game at the window's own resolution, so clouds there drift by fractions of a game pixel.
var sky: CanvasLayer
var world: Node2D
var ui_layer: CanvasLayer
## Window pixels per game pixel.
var zoom := 1
## Window pixels per interface pixel: a step under the game's zoom at Normal, more or less as the settings choose.
var ui_zoom := 1
var _frame: SubViewportContainer
var ui: Control
var current: Node
var current_name := ""
var _args := {}
var _fade: ColorRect
var _busy := false
## When the last back gesture was answered, in milliseconds since the game started.
var _back_at := -1000


func _ready() -> void:
	sky = CanvasLayer.new()
	sky.layer = -1
	add_child(sky)
	_frame = SubViewportContainer.new()
	_frame.name = "Game"
	_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_frame)
	port = SubViewport.new()
	port.size = SIZE
	port.size_2d_override = SIZE
	port.size_2d_override_stretch = true
	# Every corner lands on a whole window pixel, so a picture's texels stay whole wherever between game pixels it is.
	port.snap_2d_vertices_to_pixel = true
	# Text is drawn at the font's own size and scaled up with everything else, so the pixel fonts keep their pixels.
	port.oversampling = false
	port.transparent_bg = true
	port.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_frame.add_child(port)
	world = Node2D.new()
	world.name = "World"
	port.add_child(world)
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 5
	port.add_child(ui_layer)
	ui = Control.new()
	ui.name = "UI"
	ui.size = SIZE
	ui.theme = UiTheme.build()
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(ui)
	var top := CanvasLayer.new()
	top.layer = 50
	port.add_child(top)
	_fade = ColorRect.new()
	_fade.color = Color(0.06, 0.05, 0.06, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_fade)


func _process(_delta: float) -> void:
	if ui.has_node("Bars"):
		# A window fills a phone's short screen, so the bars round it would only peek out from behind it.
		ui.get_node("Bars").visible = not Ui.window_covers()


## The screen's panels and buttons round the view's edges, kept apart from `ui` so a phone can hide them behind a window.
func bars() -> Control:
	var b := ui.get_node_or_null("Bars") as Control
	if b == null or b.is_queued_for_deletion():
		if b:
			b.name = "Going"
		b = Control.new()
		b.name = "Bars"
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(b)
		b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return b


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("close_panel") and not SettingsPanel.waiting_for_key():
		if back_out():
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	# Android reports each back gesture twice, so a second report straight after the first is ignored.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and Windowing.phone and Time.get_ticks_msec() - _back_at > 300:
		_back_at = Time.get_ticks_msec()
		back_gesture()


## A phone's back gesture steps back one place at a time: it closes what is open, then leaves the town, the pond or the
## bay map, goes from the boat to the title, and on the title asks whether to quit. Returns what it did.
func back_gesture() -> String:
	if _busy:
		return "busy"
	var open := Ui.window_open() or CatchCard.is_open() or AchievementCard.on_screen() != null
	var fighting: bool = current_name == "coast" and current != null and current.line_state() == "fighting"
	var step := Touch.back_step(open, current_name, fighting)
	match step:
		"close":
			if not Ui.close_top() and not CatchCard.close():
				AchievementCard.dismiss()
		"leave":
			if current != null and current.has_method("go_back"):
				current.go_back()
		"title":
			Saves.save()
			go("title")
		"ask":
			if current != null and current.has_method("ask_quit"):
				current.ask_quit()
	return step


## Escape and the pad's B close the open window, or else step back out of the screen, never out of the game.
func back_out() -> bool:
	if _busy:
		return false
	return Ui.close_top() or (current != null and current.has_method("go_back") and current.go_back())


## Where a tip of `size` goes for a pointer at `at`, both in interface pixels, kept inside `room`: the tooltip
## gap below and right of the pointer, or above or left of it where it would run out of the room.
func tip_at(at: Vector2, size: Vector2, room: Rect2) -> Vector2:
	var gap := Vector2(ProjectSettings.get_setting("display/mouse_cursor/tooltip_position_offset", Vector2(10, 10)))
	var to := at + gap
	if to.x + size.x > room.end.x:
		to.x = at.x - gap.x - size.x
	if to.y + size.y > room.end.y:
		to.y = at.y - gap.y - size.y
	return to.clamp(room.position, (room.end - size).max(room.position))


## Where a tip goes for a finger at `at` on a phone: centred above it, since a finger hides what is under it and below,
## or under it where there is no room above.
func tip_above(at: Vector2, size: Vector2, room: Rect2) -> Vector2:
	var to := Vector2(at.x - size.x / 2.0, at.y - size.y - 16.0)
	if to.y < room.position.y + 2.0:
		to.y = at.y + 20.0
	return to.clamp(room.position + Vector2(2, 2), (room.end - size - Vector2(2, 2)).max(room.position))

## The view's size in game pixels: at least 480 by 270 tall, and as wide or tall as the window's shape allows.
func view() -> Vector2:
	return Vector2(port.size_2d_override) if port else SIZE


## Shows the game at `size` game pixels, each `scale` window pixels wide, in the middle of the window, with the sky
## layer scaled to match.
func fit(size: Vector2i, scale: int) -> void:
	zoom = scale
	port.size_2d_override = size
	port.size = size * scale
	_frame.size = Vector2(size * scale)
	var room := Vector2(get_window().size) - Vector2(size * scale)
	_frame.position = (room / 2.0).floor()
	sky.transform = Transform2D(0.0, Vector2(scale, scale), 0.0, _frame.position)
	_fit_ui()


## Lays the interface over the part of the window the game covers, from the window's top left corner, each interface
## pixel `ui_zoom` window pixels, so its fonts and painted frames stay crisp at any size the settings choose.
func _fit_ui() -> void:
	var start := (-_frame.position).max(Vector2.ZERO)
	var shown := (Vector2(port.size) - start).min(Vector2(get_window().size))
	# A window too small for the least view crops the game, and the interface then covers all of the game instead.
	if start.x >= zoom or start.y >= zoom:
		start = Vector2.ZERO
		shown = Vector2(port.size)
	ui_zoom = ui_zoom_for(shown, zoom)
	ui_layer.transform = Transform2D(0.0, Vector2.ONE * ui_zoom / zoom, 0.0, start / zoom)
	ui.size = (shown / ui_zoom).floor()


## Window pixels per interface pixel for `shown` window pixels at `scale`: the settings' step from the game's zoom, a
## step larger on a small screen, never under one, and a larger interface only while it keeps the room its bars need.
## A window smaller than the screen keeps the interface as large as the whole screen would draw it, as far as it fits,
## so shrinking the window, or a window on a dense screen such as a Mac's, never shrinks the words and buttons.
func ui_zoom_for(shown: Vector2, scale: int, screen: Vector2i = Vector2i.ZERO) -> int:
	if Windowing.phone:
		return Windowing.phone_ui_zoom(Vector2i(shown), Settings.ui_scale_step)
	var least := STRIP_UI_LEAST if Windowing.strip else UI_LEAST
	var lift := 1 if scale <= SMALL_ZOOM and not Windowing.strip else 0
	var z := maxi(1, scale - 1 + lift)
	if not Windowing.strip:
		if screen == Vector2i.ZERO:
			screen = DisplayServer.screen_get_size(get_window().current_screen)
		var full := Windowing.zoom_for(screen)
		z = maxi(z, full - 1 + (1 if full <= SMALL_ZOOM else 0))
		# As large as the whole screen draws it only as far as it fits, and the player's interface size steps from there.
		while z > scale and (shown.x / z < least.x or shown.y / z < least.y):
			z -= 1
	z = maxi(1, z + Settings.ui_scale_step)
	while z > scale and (shown.x / z < least.x or shown.y / z < least.y):
		z -= 1
	return z


## The interface's size in interface pixels.
func ui_view() -> Vector2:
	return ui.size if ui else SIZE


## A point in view pixels, where the world is drawn on the screen, in interface pixels.
func to_ui(p: Vector2) -> Vector2:
	return ui_layer.transform.affine_inverse() * p


## A point in interface pixels in window pixels.
func ui_to_window(p: Vector2) -> Vector2:
	return _frame.position + (ui_layer.transform * p) * float(zoom)


## A point in window pixels in interface pixels.
func window_to_ui(p: Vector2) -> Vector2:
	return to_ui((p - _frame.position) / float(zoom))


## A rect in interface pixels in view pixels.
func from_ui(r: Rect2) -> Rect2:
	return Rect2(ui_layer.transform * r.position, r.size * ui_layer.transform.get_scale())


## A rect in view pixels in interface pixels.
func rect_to_ui(r: Rect2) -> Rect2:
	return Rect2(to_ui(r.position), r.size / ui_layer.transform.get_scale())


## Where a screen laid out for 480 by 270 sits so that it is centred in the view.
func offset() -> Vector2:
	return ((view() - SIZE) / 2.0).round()


## How a screen's picture is laid over the whole view, its 480 by 270 scene centred: each of its pixels is a whole number
## of window pixels, the most that keep the scene in view when the picture is painted `margin` pixels past the scene on
## every side and still reaches the view's edges, or else the fewest that cover the view, cropping the scene evenly
## across and mostly from the top, so a window as wide as a phone's keeps the ground where people walk.
func cover(margin := Vector2.ZERO) -> Transform2D:
	var shown := view() * zoom
	var px := maxf(1.0, floorf(minf(shown.x / SIZE.x, shown.y / SIZE.y)))
	var painted := SIZE + margin * 2.0
	if painted.x * px < shown.x or painted.y * px < shown.y:
		px = ceilf(maxf(shown.x / painted.x, shown.y / painted.y))
	var spare := shown - SIZE * px
	var at := Vector2(spare.x / 2.0, spare.y * (CROP_TOP if spare.y < 0.0 else 0.5)).round() / zoom
	return Transform2D(0.0, Vector2(px, px) / zoom, 0.0, at)


func go(screen: String, args: Dictionary = {}) -> void:
	if _busy or not SCREENS.has(screen):
		return
	_busy = true
	# The fade takes the clicks while one screen gives way to the next, so none acts on a screen coming or going.
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	if Saves.slot > 0 and not Game.state.is_empty():
		Saves.save()
	if current:
		var out := create_tween()
		out.tween_property(_fade, "color:a", 1.0, 0.14)
		await out.finished
		current.queue_free()
		current = null
	for c in world.get_children():
		c.queue_free()
	for c in ui.get_children():
		c.queue_free()
	for c in sky.get_children():
		c.queue_free()
	await get_tree().process_frame
	var s: Node = load(SCREENS[screen]).new()
	s.name = screen
	port.add_child(s)
	current = s
	current_name = screen
	_args = args
	if not Game.state.is_empty():
		Game.state["_ashore"] = ashore_on(screen)
	if s.has_method("enter"):
		s.enter(args)
	screen_changed.emit(screen)
	var back := create_tween()
	back.tween_property(_fade, "color:a", 0.0, 0.2)
	await back.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


## Builds the current screen again, as after a change of language, with the settings open where they were.
func reopen() -> void:
	var args := _args.duplicate()
	# The screen is built again in place, so nothing that happens on arriving there happens twice.
	for once in ["first", "slept"]:
		args.erase(once)
	await go(current_name, args)
	SettingsPanel.open()


## Whether a screen is ashore, where the second fisherman fishes for you: not at sea and not sailing on the bay map.
static func ashore_on(screen: String) -> bool:
	return not screen in ["coast", "map"]
