extends "res://tools/trailer/devlog_act.gd"
## Day 37: the view goes down to the Lucrine Lake's bed as oysters appear on it, comes back up to the boat, then oysters
## pile up on the cabin roof one by one until the boat settles lower in the water.

const OYSTER := "oyster"
## How far down the view goes to show the bed, above the bed's depth, and how long the moves take.
const BED_VIEW := 205.0
const PAN_SECONDS := 0.9
## The oysters on the bed, from the boat's left edge, and how quickly they appear.
const BED := [Vector2(40, 0), Vector2(58, -1), Vector2(76, 0), Vector2(94, -1), Vector2(112, 0), Vector2(49, -6),
	Vector2(67, -7), Vector2(85, -6), Vector2(103, -7), Vector2(130, 0)]
const BED_EVERY := 0.09
## The pile on the cabin roof, on the boat's picture, bottom row first, and how quickly it grows.
const ROOF := [Vector2(6, -3), Vector2(19, -3), Vector2(32, -3), Vector2(12, -9), Vector2(26, -9), Vector2(5, -15),
	Vector2(19, -15), Vector2(32, -15), Vector2(12, -21), Vector2(26, -21), Vector2(19, -27)]
const ROOF_EVERY := 0.14
## How much lower the boat sits under the pile, and how long it takes to settle.
const SETTLE := 8.0
const SETTLE_SECONDS := 1.4

var _bed: Array[Sprite2D] = []
var _roof: Array[Sprite2D] = []
var _home_y := 0.0
var _ride := 0.0


func setup() -> void:
	_home_y = coast.camera.cam.y
	_ride = coast._boat.ride
	for spot in BED:
		var s := water_fish(OYSTER)
		s.visible = false
		_bed.append(s)
	for i in ROOF.size():
		var s := prop("res://assets/art/fish/%s.png" % OYSTER, 0)
		s.flip_h = i % 3 == 1
		s.visible = false
		_roof.append(s)


func step(t: float, _delta: float) -> void:
	keep_fish_away()
	var origin := Vector2(coast.boat_x, 0)
	var floor_y: float = coast.seabed.depth_at(origin.x + 80.0)
	var down := ease_out(since("down", t) / PAN_SECONDS) if since("down", t) >= 0.0 else 0.0
	var up := ease_out(since("up", t) / PAN_SECONDS) if since("up", t) >= 0.0 else 0.0
	coast.camera.cam.y = roundf(lerpf(_home_y, floor_y - BED_VIEW, down * (1.0 - up)))
	var beds := since("beds", t)
	for i in _bed.size():
		var local := beds - i * BED_EVERY
		_bed[i].visible = local >= 0.0
		var spot: Vector2 = BED[i]
		var x := origin.x + spot.x
		var s := pop(local / 0.2)
		_bed[i].scale = Vector2(s, s)
		at(_bed[i], Vector2(x, coast.seabed.depth_at(x) - 4.0 + spot.y))
		if local >= 0.0 and once("bed%d" % i):
			sfx("click_%d" % (i % 3 + 1), -8.0, 1.2 + i * 0.03)
	var lower := since("lower", t)
	var sink := SETTLE * smoothstep(0.0, 1.0, lower / SETTLE_SECONDS) if lower >= 0.0 else 0.0
	coast._boat.ride = _ride - sink
	if lower >= 0.0 and once("lower"):
		sfx("water_fill", -6.0, 0.7)
	var grow := since("grow", t)
	var corner := boat_corner()
	for i in _roof.size():
		var local := grow - i * ROOF_EVERY
		_roof[i].visible = local >= 0.0
		var s := pop(local / 0.18)
		_roof[i].scale = Vector2(s, s)
		at(_roof[i], corner + ROOF[i] + Vector2(0, -5.0 * (1.0 - s)))
		if local >= 0.0 and once("roof%d" % i):
			sfx("click_%d" % (i % 3 + 1), -6.0, 0.9 + i * 0.04)
