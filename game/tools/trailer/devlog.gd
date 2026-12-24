extends Node
## A narrated dev log short: the coast shot that acted on the narrator's words, or for an ad the recorded shorts' shots
## cut in on the narrator's words, captions that light up word by word, name cards and pictures that pop up as the
## narrator names them, and the end card. The episodes and their timing are in devlog_plan.gd. tools/trailer/make_devlog.py renders it in movie mode, so this runs once per frame.

const DevlogPlan := preload("res://tools/trailer/devlog_plan.gd")

const FPS := 30.0
const SIZE := Vector2(1080, 1920)
## Screen pixels to each pixel of the captions, cards and end card, which are drawn small and scaled up like the game.
const PIXEL := 3
const CREAM := Color(0.99, 0.95, 0.86)
const INK := Color(0.29, 0.18, 0.14)
const GOLD := Color(1.0, 0.8, 0.35)
const MUSIC := "res://assets/audio/music/solitary_expedition.ogg"
const VOICE_DB := 0.0
const MUSIC_DB := -15.0
## The shot's own sounds are recorded quieter than the game plays them.
const SOUND_DB := 2.0
const POP_DB := -8.0
## Where the title, the captions and the middle of the cards sit, in overlay pixels, all above the boat; the captions
## are drawn at three times the font's size, as the trailer's shorts are, to read on a phone at arm's length.
const TITLE_Y := 64
const CAPTION_Y := 104
const POP_Y := 190
const LOGO_Y := 150
const SCROLL_Y := 262
## Where the scroll's line of text sits, from the top of its picture, so it is centred on the sheet between the rolls.
const SCROLL_TEXT_TOP := -1
const SCROLL_TEXT_HEIGHT := 54
## The plate under the scroll names the website on solid ink, so it reads over any shot.
const WEB_LEAD := "Free to try at"
const WEB := "slowsundaygames.com"
const WEB_GAP := 3
## The plate's edge takes the scroll's dark outline and tan band, so it looks cut from the same sheet.
const PLATE_EDGE := Color8(58, 34, 26)
const PLATE_BAND := Color8(214, 186, 140)

var _plan: DevlogPlan
var _ep: Dictionary
var _shot_dir := ""
## Where an ad's shots were recorded, each in its own folder, and the one on screen.
var _cut_dir := ""
var _cut := -1
var _cuts: Array = []
var _music_on := true
var _cover := ""
var _frame := 0
var _takes: Array[AudioStreamPlayer] = []
var _chunks: Array = []
var _pops: Array = []

var _picture: TextureRect
var _texture: ImageTexture
var _overlay: SubViewport
var _shade: ColorRect
var _title: Label
var _caption: RichTextLabel
var _logo: TextureRect
var _scroll: TextureRect
var _line: Label
var _web: NinePatchRect
var _music: AudioStreamPlayer
var _sound: AudioStreamPlayer


func _ready() -> void:
	Saves.enabled = false
	RenderingServer.set_default_clear_color(Color.BLACK)
	for bus in ["Music", "Ambience", "Effects"]:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), true)
	var voice_dir := Dev.get_arg("voice")
	_shot_dir = Dev.get_arg("shots").path_join("shot")
	_cut_dir = Dev.get_arg("cut-shots")
	_music_on = not Dev.has("no-music")
	_cover = Dev.get_arg("cover")
	_plan = DevlogPlan.new(Dev.get_arg("episode"), voice_dir)
	_ep = _plan.ep
	for i in _plan.words.size():
		var p := AudioStreamPlayer.new()
		p.stream = AudioStreamWAV.load_from_file(voice_dir.path_join("take_%d.wav" % i))
		p.volume_db = VOICE_DB
		add_child(p)
		_takes.append(p)
	_build()
	_lay_out()
	_music = AudioStreamPlayer.new()
	_music.stream = load(MUSIC)
	_music.volume_db = float(_ep.get("music_db", MUSIC_DB))
	add_child(_music)
	if _music_on:
		_music.play()
	_sound = AudioStreamPlayer.new()
	_sound.volume_db = SOUND_DB
	add_child(_sound)
	var wav := _shot_dir.path_join("f.wav")
	if not _ep.has("cuts") and FileAccess.file_exists(wav):
		_sound.stream = AudioStreamWAV.load_from_file(wav)
		_sound.play(DevlogPlan.FROM)


## Turns the cues into times and the words into caption lines of a few words each.
func _lay_out() -> void:
	for cut in _ep.get("cuts", []):
		var c: Dictionary = cut.duplicate()
		c["time"] = _plan.cue(String(cut["at"]))
		_cuts.append(c)
	for pop in _ep["pops"]:
		var p: Dictionary = pop.duplicate()
		p["time"] = _plan.cue(String(pop["at"]))
		p["end"] = _plan.cue(String(pop["until"])) + float(pop.get("until_delay", 0.0))
		p["node"] = _pop_node(p)
		p["played"] = false
		_pops.append(p)
	for take in _plan.words.size():
		var chunk: Array = []
		for w in _plan.words[take]:
			chunk.append({"text": String(w["text"]), "start": _plan.take_start[take] + float(w["start"]),
				"end": _plan.take_start[take] + float(w["end"])})
			var text := String(w["text"])
			var length := 0
			for c in chunk:
				length += String(c["text"]).length() + 1
			if text.ends_with(".") or text.ends_with(",") or chunk.size() == 3 or length >= 14:
				_chunks.append(chunk)
				chunk = []
		if not chunk.is_empty():
			_chunks.append(chunk)
	# A line stays up until the next begins, through the narrator's pauses.
	for k in _chunks.size():
		var until := float(_chunks[k][-1]["end"]) + 0.5
		if k + 1 < _chunks.size():
			until = float(_chunks[k + 1][0]["start"])
		_chunks[k] = {"words": _chunks[k], "start": float(_chunks[k][0]["start"]), "end": until}
	# An ad's first line is up from the very first frame, so there are words on screen before anyone scrolls past.
	if not _cuts.is_empty():
		_chunks[0]["start"] = 0.0


# Building --------------------------------------------------------------------

func _build() -> void:
	_texture = ImageTexture.create_from_image(Image.create(int(SIZE.x), int(SIZE.y), false, Image.FORMAT_RGB8))
	_picture = TextureRect.new()
	_picture.texture = _texture
	_picture.size = SIZE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_picture)
	var area := SIZE / PIXEL
	_overlay = SubViewport.new()
	_overlay.size = Vector2i(area)
	_overlay.transparent_bg = true
	_overlay.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_overlay.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(_overlay)
	var shown := TextureRect.new()
	shown.texture = _overlay.get_texture()
	shown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shown.size = SIZE
	shown.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(shown)
	_shade = ColorRect.new()
	_shade.color = Color(0.05, 0.04, 0.06, 0.0)
	_shade.size = area
	_overlay.add_child(_shade)
	_title = _label("DAY %d" % int(_ep["day"]) if _ep.has("day") else "", UiTheme.name_font(), 32, Vector2(0, TITLE_Y), area.x)
	_caption = RichTextLabel.new()
	_caption.bbcode_enabled = true
	_caption.fit_content = true
	_caption.scroll_active = false
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_override("normal_font", UiTheme.body_font())
	_caption.add_theme_font_size_override("normal_font_size", 30)
	_caption.add_theme_color_override("default_color", CREAM)
	_caption.add_theme_color_override("font_outline_color", INK)
	_caption.add_theme_constant_override("outline_size", 6)
	_caption.add_theme_constant_override("line_separation", -4)
	_caption.position = Vector2(14, CAPTION_Y)
	_caption.size = Vector2(area.x - 28, 60)
	_overlay.add_child(_caption)
	_logo = TextureRect.new()
	_logo.texture = _outside("logo.png")
	_logo.position = Vector2(roundf((area.x - _logo.texture.get_width()) / 2.0), LOGO_Y)
	_overlay.add_child(_logo)
	_scroll = TextureRect.new()
	_scroll.texture = _outside("scroll.png")
	_scroll.position = Vector2(roundf((area.x - _scroll.texture.get_width()) / 2.0), SCROLL_Y)
	_overlay.add_child(_scroll)
	_line = _label(String(_ep["follow"]), UiTheme.body_font(), 20, _scroll.position + Vector2(0, SCROLL_TEXT_TOP),
		_scroll.texture.get_width(), SCROLL_TEXT_HEIGHT)
	_line.add_theme_color_override("font_color", INK)
	_line.add_theme_constant_override("outline_size", 0)
	_web = _plate(area)
	# An ad's end card has no line on the scroll, so the website sits right under the logo instead.
	if String(_ep["follow"]) == "":
		_web.position.y = SCROLL_Y


## The logo and the scroll live beside this script's folder outside the game, so the game never ships them.
static func _outside(name: String) -> Texture2D:
	var path := ProjectSettings.globalize_path("res://").path_join("../tools/trailer/" + name)
	return ImageTexture.create_from_image(Image.load_from_file(path))


func _label(text: String, font: Font, size: int, at: Vector2, width: float, height := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", CREAM)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = at
	l.size = Vector2(width, height if height > 0.0 else size + 8)
	_overlay.add_child(l)
	return l


## The website's plate: a small lead-in over the address, which is drawn at the follow line's size to read on a phone.
func _plate(area: Vector2) -> NinePatchRect:
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	img.fill(PLATE_EDGE)
	img.fill_rect(Rect2i(1, 1, 3, 3), PLATE_BAND)
	img.set_pixel(2, 2, INK)
	var plate := NinePatchRect.new()
	plate.texture = ImageTexture.create_from_image(img)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		plate.set_patch_margin(side, 2)
	var body := UiTheme.body_font()
	plate.size = Vector2(roundf(body.get_string_size(WEB, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x) + 20.0, 40)
	plate.position = Vector2(roundf((area.x - plate.size.x) / 2.0), SCROLL_Y + _scroll.texture.get_height() + WEB_GAP)
	_card_label(plate, WEB_LEAD, body, 10, 1, CREAM)
	_card_label(plate, WEB, body, 20, 9, CREAM)
	_overlay.add_child(plate)
	return plate


## The card each pop shows, on the game's own parchment panel, built hidden in the sky above the boat: a name with a
## line under it saying who or what it is, or a picture with its name.
func _pop_node(p: Dictionary) -> Control:
	var card := NinePatchRect.new()
	card.texture = load("res://assets/art/ui/panel.png")
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		card.set_patch_margin(side, 8)
	var name_font := UiTheme.name_font()
	var body := UiTheme.body_font()
	if String(p["kind"]) == "picture":
		var tex: Texture2D = load(String(p["picture"]))
		var label := String(p["label"])
		var w := maxf(tex.get_width(), name_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x) + 24.0
		card.size = Vector2(roundf(w), tex.get_height() + 44.0)
		var pic := TextureRect.new()
		pic.texture = tex
		pic.position = Vector2(roundf((card.size.x - tex.get_width()) / 2.0), 10)
		card.add_child(pic)
		_card_label(card, label, name_font, 16, tex.get_height() + 14.0)
	else:
		var name := String(p["name"])
		var note := String(p["note"])
		var w := maxf(name_font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x,
			body.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x) + 28.0
		card.size = Vector2(roundf(w), 58)
		_card_label(card, name, name_font, 16, 8)
		_card_label(card, note, body, 20, 28)
	var area := SIZE / PIXEL
	card.pivot_offset = card.size / 2.0
	card.position = (Vector2(area.x / 2.0, POP_Y) - card.size / 2.0).round()
	card.visible = false
	_overlay.add_child(card)
	return card


func _card_label(card: Control, text: String, font: Font, size: int, y: float, colour := INK) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, y)
	l.size = Vector2(card.size.x, size + 4)
	card.add_child(l)


# Each frame ------------------------------------------------------------------

func _process(_delta: float) -> void:
	var t := float(_frame) / FPS
	if t >= _plan.total:
		get_tree().quit()
		return
	for i in _takes.size():
		var at := _plan.take_start[i]
		if t >= at and t - 1.0 / FPS < at:
			_takes[i].play()
	_draw_shot(t)
	_draw_overlay(t)
	_mix(t)
	if _cover != "" and t >= _plan.cue(String(_ep["cover"])):
		# The frame on screen is the one drawn last, so the cover waits until this frame's overlay has been drawn too.
		var path := _cover
		_cover = ""
		RenderingServer.frame_post_draw.connect(func() -> void: get_viewport().get_texture().get_image().save_png(path), CONNECT_ONE_SHOT)
	_frame += 1


func _draw_shot(t: float) -> void:
	var folder := _shot_dir
	var index := int(round((DevlogPlan.FROM + t) * FPS))
	if not _cuts.is_empty():
		var k := 0
		while k + 1 < _cuts.size() and t >= float(_cuts[k + 1]["time"]):
			k += 1
		var cut: Dictionary = _cuts[k]
		folder = _cut_dir.path_join(String(cut["shot"]))
		index = int(round((float(cut["from"]) + t - float(cut["time"])) * FPS))
		if k != _cut:
			_cut = k
			_start_cut_sound(cut, folder)
		# A small moment is shown a whole number of times larger, so the pixels stay square.
		var zoom := float(cut.get("zoom", 1.0))
		var centre: Vector2 = cut.get("centre", SIZE / 2.0)
		_picture.scale = Vector2(zoom, zoom)
		_picture.position = (SIZE / 2.0 - centre * zoom).round().clamp(SIZE * (1.0 - zoom), Vector2.ZERO)
	# A shot shorter than the edit holds on its last frame.
	while index > 0 and not FileAccess.file_exists(folder.path_join("f%08d.png" % index)):
		index -= 1
	var img := Image.load_from_file(folder.path_join("f%08d.png" % index))
	if img:
		img.convert(Image.FORMAT_RGB8)
		_texture.update(img)


## The sound recorded with an ad's shot, played from the moment the cut shows.
func _start_cut_sound(cut: Dictionary, folder: String) -> void:
	_sound.stop()
	var wav := folder.path_join("f.wav")
	if FileAccess.file_exists(wav):
		_sound.stream = AudioStreamWAV.load_from_file(wav)
		_sound.play(float(cut["from"]))


func _end_at() -> float:
	return _plan.cue(String(_ep["end"])) + float(_ep.get("end_after", 0.0))


func _draw_overlay(t: float) -> void:
	var end_at := _end_at()
	var ending := t >= end_at
	_title.visible = not ending and _ep.has("day")
	var chunk := {}
	for c in _chunks:
		if t >= float(c["start"]) and t < float(c["end"]):
			chunk = c
	_caption.visible = not ending and not chunk.is_empty()
	if _caption.visible:
		var parts: Array[String] = []
		var lit := -1
		for i in chunk["words"].size():
			if t >= float(chunk["words"][i]["start"]):
				lit = i
		for i in chunk["words"].size():
			var text := String(chunk["words"][i]["text"])
			if not text.ends_with("..."):
				text = text.rstrip(".,")
			parts.append("[color=#%s]%s[/color]" % [(GOLD if i == lit else CREAM).to_html(false), text])
		_caption.text = "[center]%s[/center]" % " ".join(parts)
		var since := t - float(chunk["start"])
		_caption.pivot_offset = _caption.size / 2.0
		_caption.scale = Vector2.ONE * (1.0 + 0.12 * clampf(1.0 - since / 0.1, 0.0, 1.0))
	for p in _pops:
		_draw_pop(p, t)
	_logo.visible = ending
	_scroll.visible = ending and String(_ep["follow"]) != ""
	_line.visible = _scroll.visible
	_web.visible = ending
	_shade.color.a = 0.0
	if ending:
		var local := t - end_at
		# The coast darkens a little behind the logo, which settles in first, then the scroll unrolls beneath it.
		_shade.color.a = 0.35 * clampf(local / 0.5, 0.0, 1.0)
		_logo.modulate.a = clampf(local / 0.6, 0.0, 1.0)
		_logo.position.y = LOGO_Y + roundf(4.0 * (1.0 - _logo.modulate.a))
		var s := clampf((local - 0.5) / 0.5, 0.0, 1.0)
		_scroll.modulate.a = s
		_line.modulate.a = s
		_web.modulate.a = s


func _draw_pop(p: Dictionary, t: float) -> void:
	var node: Control = p["node"]
	var start := float(p["time"])
	var stop := float(p["end"])
	node.visible = t >= start and t < stop
	if not node.visible:
		return
	var local := t - start
	if not p["played"]:
		p["played"] = true
		_play_effect(String(p.get("sound", "tab_1")), POP_DB, 1.0)
	# Each card pops up past its size and settles, and fades as it goes.
	var grow := clampf(local / 0.16, 0.0, 1.0)
	var settle := clampf((local - 0.16) / 0.1, 0.0, 1.0)
	node.scale = Vector2.ONE * (lerpf(0.0, 1.15, grow) if grow < 1.0 else lerpf(1.15, 1.0, settle))
	node.modulate.a = clampf((stop - t) / 0.15, 0.0, 1.0)


func _play_effect(name: String, db: float, pitch: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://assets/audio/sfx/%s.ogg" % name)
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


## The music and the shot's sounds fade out together under the end card.
func _mix(t: float) -> void:
	var fade_out := clampf((_plan.total - t) / 2.5, 0.0001, 1.0)
	_music.volume_db = float(_ep.get("music_db", MUSIC_DB)) + linear_to_db(fade_out)
	var cut_edge := 1.0
	# An ad's shots each bring their own sound, faded quickly in and out at the cuts so they never click.
	if _cut >= 0:
		var until: float = _cuts[_cut + 1]["time"] if _cut + 1 < _cuts.size() else _plan.total
		cut_edge = clampf(minf((t - float(_cuts[_cut]["time"])) / 0.08, (until - t) / 0.08), 0.0001, 1.0)
	_sound.volume_db = float(_ep.get("sound_db", SOUND_DB)) + linear_to_db(fade_out * cut_edge)
