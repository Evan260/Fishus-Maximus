extends "res://tools/trailer/devlog_act.gd"
## Day 1: the sea alone on an empty grey screen, then the sky, the coast, the boat and the dog arrive on the narrator's
## words. A remora swims up and holds on under the stern, and he rows hard for three days without moving.

## The grey an empty Godot project shows.
const EMPTY := Color(0.3, 0.3, 0.3)
## How far above their places the boat and the dog fall from, and how long they take.
const FALL := 150.0
const DROP := 0.3
## How far below its place the coast starts as it rises.
const RISE := 24.0
## Where the remora holds on, as a share of the boat's length from the stern, and where it swims in from.
const STERN := 0.24
const SWIM_IN := Vector2(130, 30)
const SWIM_SECONDS := 1.3
## Three days and nights go by while he rows.
const DAYS := 3.0
const LAPSE_SECONDS := 3.2

var _remora: Sprite2D
var _ambience := 0
var _ambience_db := 0.0
var _lantern: Node2D
var _time_from := 0.0


func setup() -> void:
	RenderingServer.set_default_clear_color(EMPTY)
	_ambience = AudioServer.get_bus_index("Ambience")
	_ambience_db = AudioServer.get_bus_volume_db(_ambience)
	_remora = water_fish("goby")
	_remora.flip_h = true
	_remora.visible = false
	for c in coast.get_children():
		if c is BoatLantern:
			_lantern = c


func step(t: float, delta: float) -> void:
	for f in coast.swimmers.fish:
		f["sprite"].visible = false
	var sky := since("sky", t)
	coast._sky.modulate.a = clampf(sky / 0.4, 0.0, 1.0)
	AudioServer.set_bus_volume_db(_ambience, _ambience_db + linear_to_db(clampf(sky / 0.8, 0.0001, 1.0)))
	var land := since("coast", t)
	coast._layers.visible = land >= 0.0
	coast._layers.modulate.a = clampf(land / 0.2, 0.0, 1.0)
	coast._layers.position.y = roundf(RISE * (1.0 - pop(land / DROP)))
	_drop(coast._boat, since("boat", t), "boat")
	if _lantern:
		_lantern.visible = since("boat", t) >= DROP
	var dog := since("dog", t)
	coast.dog.visible = dog >= 0.0
	coast.dog.position.y += _fall(dog)
	if dog >= DROP and once("dog"):
		sfx("dog_1", -4.0)
		sfx("splash_small", -10.0, 1.3)
	_step_remora(t)
	_step_rowing(t, delta)


## Drops the boat from above into its place, with a splash at each end as it lands.
func _drop(node: Node2D, local: float, key: String) -> void:
	node.visible = local >= 0.0
	node.position.y = _fall(local)
	if local >= DROP and once(key):
		sfx("splash_big", -2.0)
		var boat: BoatView = coast._boat
		for x in [coast.boat_x + 8.0, coast.boat_x + boat.width() - 8.0]:
			boat._splash.append({"kind": "ring", "at": Vector2(x, 0.0), "vel": Vector2.ZERO, "life": BoatView.RING_SECONDS})
			for k in 5:
				boat._splash.append({"kind": "drop", "at": Vector2(x + k - 2.0, -1.0), "vel": Vector2((k - 2.0) * 14.0, -60.0 - 8.0 * (k % 3)), "life": 1.2})


func _fall(local: float) -> float:
	var u := clampf(local / DROP, 0.0, 1.0)
	return roundf(-FALL * (1.0 - u * u))


## The remora swims in under the boat and holds on below the stern, its tail still beating.
func _step_remora(t: float) -> void:
	var local := since("fish", t)
	_remora.visible = local >= 0.0
	if not _remora.visible:
		return
	var boat: BoatView = coast._boat
	var col := int(boat.width() * STERN)
	var hold := Vector2(coast.boat_x + col, boat_corner().y + hull_bottom(col))
	var from := Vector2(coast.boat_x, 0) + SWIM_IN
	var u := ease_out(local / SWIM_SECONDS)
	at(_remora, from.lerp(hold, u))
	Pixels.set_swim(_remora, t * (9.0 if u < 1.0 else 4.0))


## He rows as hard as he can from his cue, and the days go by over him while the boat stays where it is.
func _step_rowing(t: float, delta: float) -> void:
	var row := since("row", t)
	if row < 0.0:
		return
	var boat: BoatView = coast._boat
	boat.facing = 1.0
	boat.rowing = 0.15
	boat._row_t += delta * 0.8
	var lapse := since("days", t)
	if lapse < 0.0:
		_time_from = float(Game.state["time"])
		return
	var u := clampf(lapse / LAPSE_SECONDS, 0.0, 1.0)
	Game.state["time"] = _time_from + DAYS * Clock.minutes_per_day() * smoothstep(0.0, 1.0, u)
