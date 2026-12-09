extends "res://tools/trailer/devlog_act.gd"
## Day 24: a numbing ray glides in under the boat and crackles, then leaps out of the water onto the fisherman's head,
## where it goes on shocking him while he sits there, perfectly still, saying it works.

const RAY := "numbing_ray"
const SPARK := Color(1.0, 0.95, 0.55)
const SPARK_LIGHT := Color(1.0, 1.0, 0.9)
## Where the ray rests under the boat, from the boat's left edge at the waterline, where it glides in from, and how long
## it takes.
const REST := Vector2(96, 52)
const GLIDE_FROM := Vector2(210, 64)
const GLIDE_SECONDS := 2.0
## How long the leap onto his head takes and how high it goes.
const LEAP_SECONDS := 0.6
const LEAP_ARC := 40.0
## How long a shock lasts, and how often the ray shocks him while he says nothing.
const ZAP_SECONDS := 0.3
const ZAP_EVERY := 0.7
## How long the narrator takes to say "numb", which the shocks on his head wait for so they never cover the word.
const NUMB_WORD := 0.5

var _swimming: Sprite2D
var _on_head: Sprite2D
var _sparks: Node2D
var _zap_at := -10.0
var _zap_centre := Vector2.ZERO
var _zap_size := Vector2.ZERO
var _rng := RandomNumberGenerator.new()


func setup() -> void:
	_rng.seed = 24
	_swimming = water_fish(RAY)
	_swimming.visible = false
	_on_head = prop("res://assets/art/fish/%s.png" % RAY, 2)
	_on_head.visible = false
	_sparks = Node2D.new()
	_sparks.z_index = 3
	_sparks.draw.connect(_draw_sparks)
	coast._lit.add_child(_sparks)


func step(t: float, _delta: float) -> void:
	keep_fish_away()
	var origin := Vector2(coast.boat_x, 0)
	var glide := since("ray", t)
	var leap := since("leap", t)
	var rest := origin + REST
	_swimming.visible = glide >= 0.0 and leap < 0.0
	if _swimming.visible:
		var u := ease_out(glide / GLIDE_SECONDS)
		at(_swimming, (origin + GLIDE_FROM).lerp(rest, u) + Vector2(0, sin(t * 1.4) * 1.5))
		_swimming.flip_h = true
		Pixels.set_swim(_swimming, t * (3.0 if u < 1.0 else 1.5))
	for cue in ["zap", "zap2"]:
		if since(cue, t) >= 0.0 and once(cue):
			_zap(t, rest, _swimming.texture.get_size())
	if leap >= 0.0:
		_step_leap(t, leap, rest)
	_shake(t)
	_sparks.queue_redraw()


## The ray comes up out of the water and lands flat on his hat, then shocks him on its cues and every so often after.
func _step_leap(t: float, leap: float, from: Vector2) -> void:
	var u := clampf(leap / LEAP_SECONDS, 0.0, 1.0)
	var size := _on_head.texture.get_size()
	var on_hat := head() - Vector2(0, size.y / 2.0 - 3.0)
	_on_head.visible = true
	if u < 1.0:
		at(_on_head, from.lerp(on_hat, u) + Vector2(0, -LEAP_ARC * 4.0 * u * (1.0 - u)))
		_on_head.rotation = TAU * u * 0.5 - PI * 0.5 * (1.0 - u)
		_on_head.flip_h = true
		if once("out"):
			sfx("splash_small", -2.0)
		return
	_on_head.rotation = 0.0
	at(_on_head, on_hat)
	# It squashes a little as it lands.
	_on_head.scale = Vector2(1.0 + 0.12 * clampf(1.0 - (leap - LEAP_SECONDS) / 0.12, 0.0, 1.0), 1.0)
	if once("landed"):
		sfx("splash_small", 0.0, 1.5)
	var numb := since("numb", t) - NUMB_WORD
	var calm := since("calm", t)
	var working := since("working", t)
	var due := numb >= 0.0 and (calm < 0.0 and fmod(numb, ZAP_EVERY) < 1.0 / FPS)
	if due or (working >= 0.45 and once("working")):
		_zap(t, on_hat + Vector2(0, 8), size + Vector2(10, 18))


## A shock: sparks crackle round the ray and whatever it is touching, with a buzz.
func _zap(t: float, centre: Vector2, size: Vector2) -> void:
	_zap_at = t
	_zap_centre = centre
	_zap_size = size
	for k in 4:
		sfx("click_%d" % (k % 3 + 1), -9.0 + k, 1.8 + 0.25 * k)
	sfx("reel", -13.0, 2.6)


## He jolts while the shock lasts.
func _shake(t: float) -> void:
	var p: Sprite2D = coast._boat.person
	if t - _zap_at < ZAP_SECONDS:
		p.position += Vector2(_rng.randi_range(-1, 1), _rng.randi_range(-1, 0))


func _draw_sparks() -> void:
	var t := now()
	if t - _zap_at >= ZAP_SECONDS:
		return
	var cam: Vector2 = coast.camera.cam
	var rng := RandomNumberGenerator.new()
	rng.seed = int(t * FPS)
	for k in 5:
		var side := rng.randf() * TAU
		var p := _zap_centre - cam + Vector2(cos(side) * _zap_size.x / 2.0, sin(side) * _zap_size.y / 2.0)
		var out := Vector2(cos(side), sin(side))
		var last := p.round()
		for j in 3:
			var next := (last + out * 3.0 + out.orthogonal() * rng.randf_range(-3.0, 3.0)).round()
			Pixels.line(_sparks, last, next, SPARK_LIGHT if j == 0 else SPARK)
			last = next
