extends "res://tools/trailer/devlog_act.gd"
## Day 2: a bream swims up and takes the bait, then hangs stiff on the hook as if somebody had put it there. After the
## story of Antony and Cleopatra the float goes under again, and the line comes up with a salted fish on it.

const FISH := "bream"
## Where the hook hangs and where the bream swims in from, from the boat's left edge at the waterline.
const HOOK := Vector2(134, 40)
const SWIM_FROM := Vector2(20, 76)
const SWIM_SECONDS := 1.8
## How far the view looks past the bow, so the line hangs clear of it.
const LOOK_AHEAD := 32.0
## Where the line lifts the salted fish to, above the water, and how long the reel takes.
const LIFTED := Vector2(134, -26)
const LIFT_SECONDS := 1.5

var _fish: Sprite2D
var _salted: Sprite2D
var _mouth := Vector2.ZERO
var _wet := true


func setup() -> void:
	coast.camera.cam.x += LOOK_AHEAD
	_fish = water_fish(FISH)
	_fish.visible = false
	_mouth = Swimmers.mouth_of(_fish.texture)
	# Shaded under the water like the fish, though stiff as a board.
	_salted = Sprite2D.new()
	_salted.texture = load("res://assets/art/items/salted_fish.png")
	_salted.rotation = -PI / 2.0
	_salted.visible = false
	coast.swimmers.add_child(_salted)


func step(t: float, _delta: float) -> void:
	keep_fish_away()
	var origin := Vector2(coast.boat_x, 0)
	var up := since("up", t)
	var hook := origin + HOOK
	if up >= 0.0:
		hook = hook.lerp(origin + LIFTED, ease_out(up / LIFT_SECONDS))
	coast.hook = hook
	var bite := since("bite", t)
	var stuck := since("stuck", t)
	var take := since("take", t)
	if take >= 0.0:
		coast._state = "taken" if up < 0.0 else "waiting"
		coast._taken_left = 9.0
		Game.state["current_bait"] = ""
	elif bite >= 0.0 and stuck < 0.0:
		coast._state = "bite"
		coast.bite_left = maxf(0.3, Bite.window() - bite)
	else:
		coast._state = "waiting"
	_step_fish(t, hook, bite, stuck)
	_salted.visible = take >= 0.0
	if _salted.visible:
		_salted.rotation = -PI / 2.0 + (sin(t * 2.4) * 0.08 if hook.y < 0.0 else 0.0)
		at(_salted, hook + Vector2(0, 16).rotated(_salted.rotation + PI / 2.0))
	if bite >= 0.0 and once("bite"):
		sfx("cork", -12.0)
	if stuck >= 0.0 and once("stuck"):
		sfx("click_2", -2.0)
	if take >= 0.0 and once("take"):
		sfx("cork", -12.0)
	if up >= 0.0 and once("reel"):
		sfx("reel", -2.0)
	if _wet and hook.y < 0.0:
		_wet = false
		sfx("splash_small", -4.0)


## The bream swims in and bites, then from its cue hangs by its mouth from the hook, as still as if it were stuck there.
func _step_fish(t: float, hook: Vector2, bite: float, stuck: float) -> void:
	var swim := bite + SWIM_SECONDS
	_fish.visible = swim >= 0.0 and since("gone", t) < 0.0
	if not _fish.visible:
		return
	if stuck >= 0.0:
		_fish.rotation = -PI / 2.0
		at(_fish, hook - _mouth.rotated(_fish.rotation))
		Pixels.set_swim(_fish, 0.0)
		return
	var to := hook - _mouth
	var u := ease_out(swim / SWIM_SECONDS)
	at(_fish, (Vector2(coast.boat_x, 0) + SWIM_FROM).lerp(to, u))
	# It beats its tail as it swims, and tugs at the bait once it has it.
	Pixels.set_swim(_fish, t * (8.0 if bite < 0.0 else 14.0))
