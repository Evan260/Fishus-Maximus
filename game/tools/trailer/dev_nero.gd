extends "res://tools/trailer/devlog_act.gd"
## Day 13: a net thrown over a shoal of sardines and hauled in, then Nero's golden net on its purple and scarlet ropes,
## which lands with a glint and on its cue sinks like the gold it is.

const NET := "res://assets/art/props/net.png"
## Gold over the net's own rope colour, brighter than white so the pale cords turn yellow rather than brown.
const GOLD := Color(1.55, 1.2, 0.42)
const PURPLE := Color8(112, 40, 120)
const SCARLET := Color8(196, 44, 44)
const SPARKLE := Color(1.0, 0.97, 0.8)
const BUBBLE := Color(0.82, 0.93, 0.95, 0.8)
## Where the nets land and the shoal swims, from the boat's left edge at the waterline, and how the throw flies.
const SHOAL := Vector2(116, 12)
const THROW_SECONDS := 0.55
const ARC := 36.0
const HAUL_SECONDS := 0.6
## How fast the golden net falls once it goes, in pixels a second each second, and how long it trails bubbles.
const SINK := 150.0
const BUBBLING := 1.0
## How long before the narrator's last line the net goes down, so its splash is over before he says it sank.
const SINK_LEAD := 1.1

var _net: Sprite2D
var _gold: Sprite2D
var _shoal: Array[Sprite2D] = []
var _marks: Node2D
var _bubbles: Array = []
var _rng := RandomNumberGenerator.new()
var _sparkles: Array = []


func setup() -> void:
	_rng.seed = 13
	_net = _new_net()
	_gold = _new_net()
	_gold.modulate = GOLD
	for i in 7:
		var s := water_fish("sardine")
		s.flip_h = i % 2 == 0
		_shoal.append(s)
	_marks = Node2D.new()
	_marks.z_index = 1
	_marks.draw.connect(_draw_marks)
	coast._lit.add_child(_marks)


func _new_net() -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(NET)
	s.visible = false
	coast._lit.add_child(s)
	s.z_index = 1
	return s


func step(t: float, delta: float) -> void:
	keep_fish_away()
	var land := Vector2(coast.boat_x, 0) + SHOAL
	var haul := since("haul", t)
	_throw(_net, since("throw", t), land, "net")
	if haul >= 0.0:
		var u := clampf(haul / HAUL_SECONDS, 0.0, 1.0)
		_net.position.y -= roundf(ARC * u)
		_net.modulate.a = 1.0 - u
	_step_shoal(t, land, haul)
	var sank := since("sank", t) + SINK_LEAD
	_throw(_gold, since("gold", t), land, "gold")
	if _gold.visible and sank < 0.0:
		_twinkle(t, land)
	if sank >= 0.0:
		var fall := 0.5 * SINK * sank * sank
		at(_gold, land + Vector2(0, 8.0 + fall))
		_gold.rotation = minf(0.25, sank * 0.4)
		if sank < BUBBLING:
			for k in 2:
				_bubbles.append({"at": land + Vector2(_rng.randf_range(-16, 16), fall + _rng.randf_range(0, 6)), "life": 1.0})
		if once("sank"):
			sfx("splash_small", -2.0, 0.6)
	for b in _bubbles:
		b["at"].y -= 18.0 * delta
		b["life"] -= delta
	_bubbles = _bubbles.filter(func(b): return b["life"] > 0.0 and b["at"].y > 1.0)
	_marks.queue_redraw()


## A net flies from his hands over the shoal, opening as it goes, and settles just under the surface where it lands.
func _throw(net: Sprite2D, local: float, land: Vector2, key: String) -> void:
	net.visible = local >= 0.0
	if not net.visible:
		return
	var hands: Vector2 = coast._boat._hands_at(coast.boat_x)
	var u := clampf(local / THROW_SECONDS, 0.0, 1.0)
	var settled := land + Vector2(0, 8.0 + sin(local * 2.0) * 0.6)
	var flying := hands.lerp(land + Vector2(0, 8.0), u) + Vector2(0, -ARC * 4.0 * u * (1.0 - u))
	at(net, flying if u < 1.0 else settled)
	net.scale = Vector2.ONE * (lerpf(0.4, 1.0, u) if u < 1.0 else 1.0)
	net.rotation = -1.0 * (1.0 - u)
	if u >= 1.0 and once(key):
		# In the water it is shaded with the fish, darker the deeper it goes.
		net.reparent(coast.swimmers, false)
		net.z_index = 0
		sfx("splash_small", -2.0)
		if key == "gold":
			sfx("coins_1", -6.0)


## The sardines mill under where the net lands and go up with it when it is hauled in.
func _step_shoal(t: float, land: Vector2, haul: float) -> void:
	var lift := ARC * clampf(haul / HAUL_SECONDS, 0.0, 1.0) if haul >= 0.0 else 0.0
	for i in _shoal.size():
		var s := _shoal[i]
		s.visible = haul < HAUL_SECONDS
		var spot := Vector2((i % 4) * 8.0 - 12.0, 6.0 + (i / 4) * 7.0 + (i % 2) * 2.0)
		var drift := Vector2(sin(t * 1.3 + i) * 3.0, sin(t * 0.9 + i * 2.0) * 1.5)
		at(s, land + spot + drift - Vector2(0, lift))
		Pixels.set_swim(s, t * 7.0 + i)


## Now and then a glint on the golden net while it floats.
func _twinkle(t: float, land: Vector2) -> void:
	if int(t * 5.0) != int((t - 1.0 / FPS) * 5.0):
		_sparkles.append({"at": land + Vector2(_rng.randf_range(-18, 18), _rng.randf_range(1, 9)), "life": 0.3})
	for s in _sparkles:
		s["life"] -= 1.0 / FPS
	_sparkles = _sparkles.filter(func(s): return s["life"] > 0.0)


## The two ropes from his hands to the golden net, its glints and the bubbles it leaves as it sinks.
func _draw_marks() -> void:
	var cam: Vector2 = coast.camera.cam
	if _gold.visible:
		var hands: Vector2 = coast._boat._hands_at(coast.boat_x) - cam
		var end := _gold.position + Vector2(-17, -7).rotated(_gold.rotation) * _gold.scale
		Pixels.line(_marks, hands, end, PURPLE)
		Pixels.line(_marks, hands + Vector2(1, 0), end + Vector2(1, 0), SCARLET)
	for s in _sparkles:
		var c: Vector2 = (s["at"] - cam).round()
		_marks.draw_rect(Rect2(c, Vector2.ONE), SPARKLE)
		if s["life"] > 0.15:
			for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
				_marks.draw_rect(Rect2(c + d, Vector2.ONE), Color(SPARKLE, 0.7))
	for b in _bubbles:
		_marks.draw_rect(Rect2((b["at"] - cam).round(), Vector2.ONE), Color(BUBBLE, minf(1.0, b["life"] * 2.0)))
