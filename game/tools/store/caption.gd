extends Node
## A Google Play screenshot's caption band, drawn by the game in its own font on its own panel: --store-caption=TEXT
## with --caption-scale=K, the screen pixels to one interface pixel, --caption-size=N, how many times the text's size
## the words are drawn at, and --window and --shot. tools/phone/make_store_art.py sets it above a screenshot.


func _ready() -> void:
	var k := int(Dev.num("caption-scale", 3.0))
	var size := (get_viewport().get_visible_rect().size / k).floor()
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var root := Control.new()
	root.theme = UiTheme.build()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	root.scale = Vector2.ONE * k
	root.size = size
	layer.add_child(root)
	var band := PanelContainer.new()
	var paper: StyleBoxTexture = UiTheme._art_or_box("panel", 8, 8, UiTheme.PARCHMENT, UiTheme.WOOD).duplicate()
	# Tiled at its own size rather than stretched, so the wood and the paper keep whole pixels across the band.
	paper.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	paper.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	band.add_theme_stylebox_override("panel", paper)
	band.size = size
	root.add_child(band)
	var words := Label.new()
	words.text = Dev.get_arg("store-caption")
	words.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	words.add_theme_font_override("font", UiTheme.body_font("en"))
	words.add_theme_font_size_override("font_size", UiTheme.text_size("en") * int(Dev.num("caption-size", 3.0)))
	words.add_theme_color_override("font_color", UiTheme.INK)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	band.add_child(words)
