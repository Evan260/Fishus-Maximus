extends Node
## The trailer's scripted shots: each makes up a game that is never saved, opens its screen and plays it, so
## tools/trailer/make_trailer.py records it the same way every time. Started by main.gd with --trailer-shot=NAME.

const INK := Color(0.29, 0.18, 0.14)
const CREAM := Color(0.99, 0.95, 0.86)
## The fish the first cast brings in, and its weight in pounds.
const FIRST_FISH := "dentex"
const FIRST_POUNDS := 8.2
## Window pixels to the game pixel in the shorts' tall frame, closer than the game would choose for a phone's shape.
const TALL_ZOOM := 6
## How deep the line is held for the legend, and the Senator's weight.
const LEGEND_DEPTH := 230.0
const LEGEND_POUNDS := 172.0
## How deep the bait waits in the storm, the swordfish's weight, and how near the surface it makes its last run.
const STORM_DEPTH := 420.0
const STORM_POUNDS := 560.0
const STORM_LEAP_DEPTH := 70.0
## The calm loop: seconds from one cast to the next, how far he casts, how far ahead of the boat the view looks so the
## float stays in it, how long the float bobs before the first nibble, the fish that takes it, and the wait before
## each pat of the dog once it is in.
const LOOP_SECONDS := 10.0
const LOOP_CAST := 0.08
const LOOP_AHEAD := 30.0
const LOOP_BOB := 2.0
const LOOP_FISH := "mullet"
const LOOP_PET := 0.7
## The moray shots: how deep the moray swims past the boat, where the view looks into Capri's deep cave and how far
## down the view the great moray comes out, how deep the bait waits for a moray, and when the pond's bell is rung.
const MORAY_Y := 70.0
const CAPRI_CAVE_AT := "1500,250"
const CAPRI_MORAY_Y := 190.0
const MORAY_HOOK := 120.0
const POND_BELL_AT := 9.0
## Where a thumb rests on the water to cast and reel with the phone's interface, in window pixels, clear of the buttons.
const WATER_TOUCH := Vector2(1560, 930)

var shot := ""
var _pointer: Sprite2D
var _ring: Sprite2D
## A phone has no mouse pointer, so with the phone's interface each tap shows as a fingertip on the glass instead.
var _touch := false
## The ring spreading from a tap on a phone, one picture for each whole pixel it grows.
var _ripples: Array[Texture2D] = []
var _fade: Tween
## Whether the finger follows the fight, held on the water while the fish rests and lifted while it runs.
var _reeling := false
var _held := false
## The fish sent to the bait, and every other fish kept from taking it first.
var _biter := {}
## Which way the boat is rowed or sailed each frame, as a player holding the key would.
var _row := 0.0
## How fast the view is carried along, in game pixels a second, for a shot that pans over the seabed.
var _pan := Vector2.ZERO
## How deep a downward pan stops.
var _pan_to := INF


func _ready() -> void:
	shot = Dev.get_arg("trailer-shot")
	# A store still shows the game alone, so only the Google Play video's shots show a finger.
	_touch = Windowing.phone and shot != "store"
	Saves.enabled = false
	Tips.process_mode = Node.PROCESS_MODE_DISABLED
	# A made-up game meets achievements at once, and their cards would slide in on screen.
	Awards.process_mode = Node.PROCESS_MODE_DISABLED
	# The edit lays the trailer's own music over the shots, so the game's is left out of the recording.
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	# The dog barks at a bite and yips when petted, which the trailer leaves out.
	Audio._sounds.erase("dog")
	var layer := CanvasLayer.new()
	layer.layer = 128
	add_child(layer)
	_pointer = Sprite2D.new()
	_pointer.texture = _fingertip() if _touch else _arrow()
	_pointer.centered = _touch
	_pointer.visible = false
	layer.add_child(_pointer)
	_ring = Sprite2D.new()
	_ring.texture = _ring_texture()
	_ring.modulate.a = 0.0
	layer.add_child(_ring)
	for radius in range(6, 12):
		_ripples.append(_ripple_texture(radius))
	if _touch:
		_pointer.modulate.a = 0.0
	# The real mouse plays no part: wherever it rests would light up what it is over.
	get_tree().root.set_disable_input(true)
	# The shots run after the screens and the sound after the shots, so the shots have the last word on the ambience.
	process_priority = 100
	Audio.process_priority = 200
	_fit_tall()
	call("_shot_" + shot)


func _process(delta: float) -> void:
	_fit_tall()
	_without_cicadas()
	# Passing messages would cover the captions of the shorts and the Google Play video, and a store still's scene.
	if (_tall() or _touch or shot == "store") and is_instance_valid(Toast._box):
		Toast._box.visible = false
	if _reeling:
		_follow_fight()
	if _row != 0.0 and Nav.current and Nav.current.has_method("row"):
		Nav.current.row(_row, delta)
	if _pan != Vector2.ZERO and Nav.current and "camera" in Nav.current:
		Nav.current.camera.cam += _pan * delta
		if Nav.current.camera.cam.y >= _pan_to:
			Nav.current.camera.cam.y = _pan_to
			_pan = Vector2.ZERO
	if _biter.is_empty() or not Nav.current or not "swimmers" in Nav.current:
		return
	for f in Nav.current.swimmers.fish:
		if f != _biter and f["state"] in ["curious", "approach"]:
			f["state"] = "swim"


## A game some way in, in the first boat with old Rufus's lessons done, at a fixed seed.
func _early_game() -> void:
	Game.demo_state()
	Game.state["boat"] = "skiff"
	Game.state["seed"] = 7


## The best of everything, with a logbook full of fish and a pond full of named ones.
func _late_game() -> void:
	Game.max_state()
	Game.state["seed"] = 7
	Game.state["denarii"] = 3180
	var rng := RandomNumberGenerator.new()
	rng.seed = 72
	for id in Data.fish:
		if not Data.fish[id]["legend"] or id in ["tiberius_mullet", "orata_bream", "claudius_parrotfish"]:
			var lb: Array = Data.fish[id]["pounds"]
			Game.state["logbook"][id] = {"count": rng.randi_range(1, 30), "best": snappedf(lerpf(float(lb[0]), float(lb[1]), rng.randf_range(0.5, 0.9)), 0.1)}
	var pond: Dictionary = Game.state["pond"]
	pond["features"] = ["rocks", "caves", "weed", "sand", "spring", "shade"]
	pond["fish"] = []
	for f in [["bream", 6.1, "Aurata", "gold_ring"], ["bream", 4.4, "", ""], ["bream", 3.2, "", ""], ["moray", 18.0, "Hortensia", "earrings"],
			["mullet", 2.1, "Rufa", ""], ["mullet", 1.6, "", ""], ["white_bream", 2.2, "", ""], ["parrotfish", 2.6, "Claudia", ""],
			["grey_mullet", 4.0, "", ""], ["sea_bass", 9.5, "Lupus", ""], ["sea_bass", 6.0, "", ""], ["scorpionfish", 2.0, "", ""],
			["dentex", 12.0, "", ""], ["golden_mullet", 1.4, "", ""]]:
		if Data.fish[f[0]].has("pond"):
			pond["fish"].append({"fish": f[0], "pounds": f[1], "name": f[2], "finery": f[3], "age_days": 40, "fed": true})
	# What this made-up game has met is earned quietly, so no achievement is told of on screen.
	Game.state["achievements"] = Data.achievements.map(func(a): return a["id"]).filter(func(id): return Achievements.met(id, Game.state))


func _open(screen: String, flags: Dictionary) -> void:
	if shot == "store":
		_for_the_store(flags)
	Dev.args.merge(flags, true)
	# The window takes its size in the first frames, and the screen lays itself out for the view it opens in.
	for i in 3:
		await get_tree().process_frame
		_fit_tall()
	Nav.go(screen, Dev.args)
	while Nav.current_name != screen or Nav.current == null:
		await get_tree().process_frame
	if _tall() and "camera" in Nav.current:
		var coast: Node = Nav.current
		coast.camera.view = Nav.view()
		coast.camera.jump(Vector2(coast.boat_x + 52.0 - Nav.view().x / 2.0, coast.camera.cam.y))


# Shots -------------------------------------------------------------------

## The harbour at first light: the skiff waits by the jetty with the dog in the bow, then rows out into the bay.
func _shot_dawn() -> void:
	_early_game()
	await _open("coast", {"place": "harbour", "hour": "6.1", "weather": "clear", "no-hud": "", "at": "120"})
	await _wait(3.5)
	_row = 1.0


## The first cast of the morning off the rocky shore: the float flies out, a dentex comes to look, nibbles and takes
## it, the dog barks, the fight runs and leaps, and the fish comes up onto the catch banner.
func _shot_cast() -> void:
	_early_game()
	# The best rod reels the dentex in at the game's own pace soon enough for the whole catch to fit one take.
	Game.state["gear"]["rod"] = "masters_rod"
	var flags := {"place": "rocky_shore", "hour": "8.2", "weather": "clear", "no-hud": "", "at": "260", "demo-cast": "", "leap": ""}
	# The Google Play video shows the phone's own panel and buttons around the catch, with no achievement card over it.
	if _touch:
		flags.erase("no-hud")
		Game.state["achievements"] = Data.achievements.map(func(a): return a["id"])
		Game.state["weather"] = "clear"
	await _open("coast", flags)
	var coast: Node = Nav.current
	coast._time = -0.2
	# The dentex swims in from past the right of the view before the part of the shot that is used.
	_biter = coast.swimmers.bring_in(FIRST_FISH, FIRST_POUNDS, 70.0, 1.0)
	# On a phone a thumb held on the water casts as it lifts.
	if _touch:
		_touch_down(WATER_TOUCH, true)
		while coast.line_state() == "reeled":
			await get_tree().process_frame
		_lift()
	while coast.line_state() != "sinking" or coast.flight > 0.0:
		await get_tree().process_frame
	# The line is held near the surface, as a player holding reel-up does, so the fight runs where the fish can leap.
	while coast.hook.y < 48.0:
		await get_tree().process_frame
	coast._state = "waiting"
	await _wait(0.8)
	_biter["state"] = "approach"
	while coast.fight == null:
		await get_tree().process_frame
	# A tap strikes, and the thumb is then held to reel while the fish rests.
	if _touch:
		_touch_down(WATER_TOUCH)
		_reeling = true
	# The trailer has a few seconds for the fight, so this dentex runs and leaps once and then tires.
	coast.fight._energy = coast.fight._full_energy * 0.15


## Capri's cliffs and caves at noon, sailing past in the sailing boat.
func _shot_capri() -> void:
	_late_game()
	Game.state["boat"] = "sailing_boat"
	await _open("coast", {"place": "capri", "hour": "11.5", "weather": "clear", "no-hud": "", "at": "300"})
	_row = 1.0


## The rocky shore in the morning, rowing along under the cliffs in the fishing boat.
func _shot_rocky() -> void:
	_early_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "rocky_shore", "hour": "9.5", "weather": "clear", "no-hud": "", "at": "500"})
	_row = -1.0


## Misenum's headland at dusk, the big boat's lantern lit.
func _shot_misenum() -> void:
	_late_game()
	await _open("coast", {"place": "misenum", "hour": "18.6", "weather": "clear", "no-hud": "", "at": "400"})
	_row = 1.0


## The open bay's seabed in the early afternoon: the view passes slowly over the sunken fishing boat as fish swim by.
func _shot_wreck() -> void:
	_late_game()
	await _open("coast", {"place": "open_bay", "hour": "13.5", "weather": "clear", "no-hud": "", "at": "150,70"})
	var coast: Node = Nav.current
	coast.camera.cam = Vector2(90.0, 30.0)
	coast._update_swimmer_world()
	var sw: Swimmers = coast.swimmers
	var kinds: Array = sw.kinds_at(170.0, 240.0).filter(func(k): return not Data.fish[k].get("shoal", false) and not Data.fish[k]["legend"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in mini(2, kinds.size()):
		sw.bring_in(kinds[k], Catalog.roll_pounds(kinds[k], rng), 165.0 + 30.0 * k, 1.0)
	_pan = Vector2(22.0, 0.0)


## Deep water off Misenum at night under the northern lights: the line goes down into the dark after the big fish.
func _shot_night() -> void:
	_late_game()
	await _open("coast", {"place": "misenum", "hour": "23.2", "weather": "clear", "no-hud": "", "at": "980", "aurora": ""})
	# On a phone a thumb is held on the water for a full cast and lifted.
	if _touch:
		await _wait(2.0)
		_touch_down(WATER_TOUCH, true)
		await _wait(1.5)
		_lift()
	else:
		await _wait(3.5)
	Nav.current.cast(1.0)


## The logbook, its pages turning from place to place, every fish drawn with its best weight.
func _shot_logbook() -> void:
	_late_game()
	await _open("coast", {"place": "harbour", "hour": "10", "weather": "clear", "no-hud": "", "at": "300"})
	await _wait(0.6)
	LogbookPanel.open(0)
	for k in 6:
		await _wait(1.5)
		var mark := _bookmark(LogbookPanel.section + 1) if _touch else null
		if mark:
			await _press(mark)
		else:
			LogbookPanel._bookmark_turn(LogbookPanel.section + 1)


## The harbour town's covered street in the morning, the townsfolk walking and talking.
func _shot_town() -> void:
	_early_game()
	await _open("town", {"hour": "9.5", "weather": "clear", "no-hud": "", "talk": ""})
	# The Google Play video's caption sits where the top bar would be, so the bar and buttons are put away.
	if _touch:
		for c in Nav.ui.get_children():
			if not c.has_meta("speech"):
				c.visible = false


## The boatwright's yard: the big boat is bought.
func _shot_boatwright() -> void:
	_late_game()
	Game.state["boat"] = "sailing_boat"
	await _open("town", {"hour": "11", "weather": "clear", "no-hud": ""})
	await _wait(0.5)
	ShopPanel.boatwright()
	await get_tree().process_frame
	var tile := _tile_for("big_boat")
	_pointer.scale = Vector2.ONE * Nav.ui_zoom
	_pointer.position = Nav.ui_to_window(Nav.ui_view() * Vector2(0.75, 0.85))
	_pointer.visible = true
	await _wait(0.6)
	if tile:
		await _press(tile)
	await _wait(0.5)
	_pointer.visible = false


## The big boat under sail across the open bay in the golden hour, its sail full and its flag flying.
func _shot_sail() -> void:
	_late_game()
	await _open("coast", {"place": "open_bay", "hour": "17.8", "weather": "clear", "no-hud": "", "at": "200"})
	_row = 1.0


## The dog in the bow is petted, wags and sends up hearts.
func _shot_dog() -> void:
	_early_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "harbour", "hour": "16.5", "weather": "clear", "no-hud": "", "at": "420"})
	await _wait(1.2)
	_pet_dog()
	await _wait(1.6)
	_pet_dog()


## The dog is petted, on a phone with a tap on it.
func _pet_dog() -> void:
	var dog: DogView = Nav.current.dog
	if _touch:
		_touch_down(_on_window(dog, Vector2(0, -16)))
	dog.pet()


## The estate's pond in the late afternoon, its fish fed, and the sea washing up the beach beyond.
func _shot_pond() -> void:
	_late_game()
	await _open("shore", {"hour": "16.8", "weather": "clear", "no-hud": ""})
	if _tall() or _touch:
		_hide_shore_hud()
	await _wait(2.0)
	Nav.current.pond.feed()


## The boat fishing on its own in a strip along the bottom of the desktop.
func _shot_strip() -> void:
	_late_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "harbour", "hour": "10", "weather": "clear", "at": "520", "idle": ""})
	Windowing.set_strip(true)


## The harbour at sunset behind the logo at the end.
func _shot_endcard() -> void:
	_late_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "harbour", "hour": "19.0", "weather": "clear", "no-hud": "", "no-front": "", "at": "330"})


# The shorts' shots, recorded in the tall frame -----------------------------

## Night off Misenum under the northern lights: the Senator comes out of the dark to the bait and is fought up.
func _shot_legend() -> void:
	_late_game()
	Game.state["logbook"].erase("senator_grouper")
	await _open("coast", {"place": "misenum", "hour": "22.6", "weather": "clear", "no-hud": "", "at": "980", "aurora": "", "demo-cast": ""})
	var coast: Node = Nav.current
	coast._time = 0.2
	while coast.line_state() != "sinking" or coast.flight > 0.0:
		await get_tree().process_frame
	while coast.hook.y < LEGEND_DEPTH:
		await get_tree().process_frame
	coast._state = "waiting"
	_biter = coast.swimmers.bring_in("senator_grouper", LEGEND_POUNDS, coast.hook.y + 6.0, 1.0)
	await _wait(1.6)
	_biter["state"] = "approach"
	while coast.fight == null:
		await get_tree().process_frame
	coast.fight._energy = coast.fight._full_energy * 0.45


## The skiff in the harbour; the rowing boats wait at rest, since rowing lifts the view off the waterline all four share.
func _shot_boat_skiff() -> void:
	_early_game()
	await _open("coast", {"place": "harbour", "hour": "7.4", "weather": "clear", "no-hud": "", "at": "300"})


## The fishing boat along the rocky shore.
func _shot_boat_fishing() -> void:
	_early_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "rocky_shore", "hour": "10", "weather": "clear", "no-hud": "", "at": "600"})


## The sailing boat past the cliffs of Capri.
func _shot_boat_sailing() -> void:
	_late_game()
	Game.state["boat"] = "sailing_boat"
	await _open("coast", {"place": "capri", "hour": "13", "weather": "clear", "no-hud": "", "at": "500"})
	_row = 1.0


## The big boat under full sail in the golden hour.
func _shot_boat_big() -> void:
	_late_game()
	await _open("coast", {"place": "open_bay", "hour": "17.8", "weather": "clear", "no-hud": "", "at": "400"})
	_row = 1.0


## Each dog in the bow, petted twice.
func _shot_pet_hound() -> void:
	await _pet("hound")


func _shot_pet_molossian() -> void:
	await _pet("molossian")


func _shot_pet_sighthound() -> void:
	await _pet("sighthound")


func _shot_pet_sheepdog() -> void:
	await _pet("sheepdog")


func _pet(breed: String) -> void:
	_early_game()
	Game.state["boat"] = "fishing_boat"
	Game.state["dog"] = breed
	await _open("coast", {"place": "harbour", "hour": "16.5", "weather": "clear", "no-hud": "", "at": "420"})
	await _wait(1.6)
	Nav.current.dog.pet()
	await _wait(1.4)
	Nav.current.dog.pet()


## The boat fishing on its own in the strip, at the shorts' width.
func _shot_desk() -> void:
	_late_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "harbour", "hour": "10", "weather": "clear", "at": "520", "idle": "", "idle-speed": "12"})
	Windowing.set_strip(true)


## Close up on the boat fishing on its own and bringing in a bream, with the dog asleep in the bow.
func _shot_idle() -> void:
	_late_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "harbour", "hour": "10.5", "weather": "clear", "no-hud": "", "no-front": "", "at": "520", "idle": ""})
	_hold_on_boat()
	# A bream takes his bait at a set moment, as one he catches on his own would.
	await _wait(1.6)
	Nav.current.idle_catch("bream")


## The dog asleep while the boat fishes on its own, petted anyway.
func _shot_idle_dog() -> void:
	_late_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "harbour", "hour": "14", "weather": "clear", "no-hud": "", "no-front": "", "at": "520", "idle": ""})
	_hold_on_boat()
	await _wait(1.8)
	Nav.current.dog.pet()
	await _wait(1.6)
	Nav.current.dog.pet()


## From the boat on the surface the view goes slowly down to the old wreck off the rocky shore, where a conger lives.
func _shot_wreck_dive() -> void:
	_late_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "rocky_shore", "hour": "12.5", "weather": "clear", "no-hud": "", "no-front": "", "at": "1348,-160"})
	var coast: Node = Nav.current
	await _wait(1.5)
	_pan = Vector2(0.0, 34.0)
	_pan_to = 175.0
	await _wait(6.8)
	coast.swimmers.bring_in("conger", 22.0, 335.0, 1.0)


## The estate's pond: the bell is rung and the named fish come to the front, their names over them.
func _shot_pond_bell() -> void:
	_late_game()
	Game.state["pond"]["fish"] = Game.state["pond"]["fish"].filter(func(f): return f["name"] in ["", "Hortensia", "Aurata", "Lupus"])
	await _open("shore", {"hour": "9.5", "weather": "clear", "no-hud": ""})
	_hide_shore_hud()
	await _wait(1.0)
	Nav.current.pond.feed()
	await _wait(3.0)
	Nav.current.pond.ring()


## Rain on the rocky shore, rowing slowly under the cliffs.
func _shot_rain() -> void:
	_early_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "rocky_shore", "hour": "15", "weather": "rain", "no-hud": "", "at": "700"})
	await _wait(2.5)
	_row = 0.6


## The harbour at night, the lamps of the town lit and the crickets out.
func _shot_night_harbour() -> void:
	_late_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "harbour", "hour": "21.5", "weather": "clear", "no-hud": "", "at": "330", "aurora": ""})


## A moray eel swimming slowly past under the boat off the rocky shore in the afternoon.
func _shot_moray_swim() -> void:
	_late_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "rocky_shore", "hour": "15.5", "weather": "clear", "no-hud": "", "no-front": "", "at": "520"})
	_hold_on_boat()
	Nav.current.swimmers.bring_in("moray", 16.0, MORAY_Y, 1.0)


## Capri's deepest cave at dusk: the great moray of the Hortensius legend comes out of the dark.
func _shot_capri_moray() -> void:
	_late_game()
	Game.state["boat"] = "sailing_boat"
	await _open("coast", {"place": "capri", "hour": "18.4", "weather": "clear", "no-hud": "", "no-front": "", "at": CAPRI_CAVE_AT})
	var coast: Node = Nav.current
	coast.swimmers.bring_in("hortensius_moray", 46.0, coast.camera.cam.y + CAPRI_MORAY_Y, 1.0)


## The harbour town's covered street in the morning, busy with townsfolk walking and talking, in the tall frame.
func _shot_town_street() -> void:
	_late_game()
	await _open("town", {"hour": "10.5", "weather": "clear", "no-hud": "", "talk": ""})


## A moray takes the bait off the rocky shore, is fought up and comes onto the catch banner, new in the logbook.
func _shot_moray_catch() -> void:
	_late_game()
	Game.state["boat"] = "fishing_boat"
	Game.state["logbook"].erase("moray")
	await _open("coast", {"place": "rocky_shore", "hour": "16.2", "weather": "clear", "no-hud": "", "at": "520", "demo-cast": ""})
	var coast: Node = Nav.current
	coast._time = 0.2
	while coast.line_state() != "sinking" or coast.flight > 0.0:
		await get_tree().process_frame
	while coast.hook.y < MORAY_HOOK:
		await get_tree().process_frame
	coast._state = "waiting"
	_biter = coast.swimmers.bring_in("moray", 14.0, coast.hook.y + 4.0, 1.0)
	await _wait(1.0)
	_biter["state"] = "approach"
	while coast.fight == null:
		await get_tree().process_frame
	coast.fight._energy = coast.fight._full_energy * 0.15


## The estate's pond: Hortensia the moray, in her earrings, swims among the other fish, then the bell is rung and she
## comes to the front with her name over her.
func _shot_pond_moray() -> void:
	_late_game()
	await _open("shore", {"hour": "10.0", "weather": "clear", "no-hud": ""})
	_hide_shore_hud()
	# The pond sets its fish out at random, so they are set out again from a seed, with Hortensia in the middle.
	var pond: PondView = Nav.current.pond
	for one in pond.fish():
		one["sprite"].queue_free()
	pond.fish().clear()
	pond._rng.seed = 72
	pond.sync()
	for one in pond.fish():
		if one["data"]["name"] == "Hortensia":
			one["pos"] = Vector2((pond.left + pond.right) / 2.0 - 30.0, 40.0)
			one["heading"] = 1.0
			one["face"] = 1.0
	await _wait(POND_BELL_AT)
	pond.ring()
	Audio.play("pond_bell")


## A calm morning on the open bay, the view held still on the boat: he casts close, the float bobs, a fish nibbles
## and takes it and comes in on the line, the dog cheers and is petted, and he casts again every LOOP_SECONDS, for a
## short that loops.
func _shot_calm_loop() -> void:
	_late_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "open_bay", "hour": "8.4", "weather": "clear", "no-hud": "", "no-front": "", "at": "400"})
	var coast: Node = Nav.current
	_hold_on_boat()
	coast.camera.jump(coast.camera.cam + Vector2(coast._boat.facing * LOOP_AHEAD, 0.0))
	# No fish swimming by may take the bait, so each cast ends the same way.
	_biter = {"id": ""}
	await _wait(1.0)
	for k in 4:
		var cast_at := Dev.time
		coast.cast(LOOP_CAST)
		await _wait(LOOP_BOB)
		# The nibbles are timed here rather than left to chance, so every cast plays out alike.
		coast._state = "nibble"
		for nibble in 2:
			coast._nibble_in = 99.0
			coast.twitch = coast.TWITCH
			Audio.play("cork", -16.0, 1.5)
			await _wait(1.1)
		coast.idle_catch(LOOP_FISH)
		while coast.line_state() != "reeled":
			await get_tree().process_frame
		for pet in 2:
			await _wait(LOOP_PET)
			coast.dog.pet()
		await _wait(cast_at + LOOP_SECONDS - Dev.time)


## A storm off Misenum at dusk, the view held on the boat: the float goes under and the rod bends to something unseen.
func _shot_storm_boat() -> void:
	await _storm(false)


## The same storm, the view following the line down into the dark to the fight, then up to the leap and the banner.
func _shot_storm_deep() -> void:
	await _storm(true)


## Something huge takes the bait deep down in a storm and fights, and the swordfish that only rises in a storm leaps
## clear of the sea before it is landed. The two views are recorded apart, so the edit can cut between them.
func _storm(follow: bool) -> void:
	_late_game()
	Game.state["logbook"].erase("misenum_swordfish")
	await _open("coast", {"place": "misenum", "hour": "19.0", "weather": "storm", "no-hud": "", "at": "980", "demo-cast": ""})
	var coast: Node = Nav.current
	coast._time = 0.2
	if not follow:
		_hold_on_boat()
	while coast.line_state() != "sinking" or coast.flight > 0.0:
		await get_tree().process_frame
	# The bait would take half a minute to sink this deep, so it is let down at once, before the part that is used.
	coast.hook.y = STORM_DEPTH
	coast._state = "waiting"
	_biter = coast.swimmers.bring_in("misenum_swordfish", STORM_POUNDS, STORM_DEPTH + 6.0, 1.0)
	await _wait(2.0)
	_biter["state"] = "approach"
	while coast.fight == null:
		await get_tree().process_frame
	coast.fight._energy = coast.fight._full_energy * 0.5
	# Near the surface the swordfish makes one last run, and leaps.
	while coast.fight != null and coast.hook.y > STORM_LEAP_DEPTH:
		await get_tree().process_frame
	if coast.fight != null:
		coast.fight._running = true
		coast.fight._phase_left = 1.4
		coast.fight._energy = coast.fight._full_energy * 0.08
		Dev.args["leap"] = ""
		await _wait(1.0)
		Dev.args.erase("leap")


# The dev logs --------------------------------------------------------------
# Each opens the coast and hands it to its episode's script, which acts on the narrator's words; tools/trailer/
# make_devlog.py records them with --voice and --episode.

func _shot_dev_day1() -> void:
	_early_game()
	await _open("coast", {"place": "harbour", "hour": "9", "weather": "clear", "no-hud": "", "at": "300"})
	_dev_act("day_one")


func _shot_dev_antony() -> void:
	_early_game()
	await _open("coast", {"place": "rocky_shore", "hour": "10", "weather": "clear", "no-hud": "", "at": "300"})
	_dev_act("antony")


func _shot_dev_nero() -> void:
	_late_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "open_bay", "hour": "11", "weather": "clear", "no-hud": "", "at": "300"})
	_dev_act("nero")


func _shot_dev_ray() -> void:
	_late_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "open_bay", "hour": "17.2", "weather": "clear", "no-hud": "", "at": "500"})
	_dev_act("ray")


func _shot_dev_orata() -> void:
	_late_game()
	Game.state["boat"] = "fishing_boat"
	await _open("coast", {"place": "lucrine", "hour": "11", "weather": "clear", "no-hud": "", "at": "620"})
	_dev_act("orata")


func _dev_act(episode: String) -> void:
	_hide_shore_hud()
	_hold_on_boat()
	add_child(load("res://tools/trailer/dev_%s.gd" % episode).new())


# The phone stores' screenshots ---------------------------------------------

## A still for tools/phone/make_store_art.py, with the interface: the late game opened on the screen and place the
## command line names, or with --like=NAME that trailer shot. In town --folk=X,X,... stands the townsfolk where the
## street is clear of the buttons, and --clear=N waits for a clear view of N fish.
func _shot_store() -> void:
	# The picture is taken here rather than by Dev, so fish cut off at its edges can be left out first.
	Dev._shots.clear()
	if Dev.has("like"):
		call("_shot_" + Dev.get_arg("like"))
		_shoot_when_clear()
		return
	_late_game()
	for f in [["mullet", 1.9], ["bream", 3.4], ["sardine", 0.2], ["octopus", 4.1], ["sea_bass", 6.8]]:
		Catches.record(Game.state, f[0], f[1])
	# One fish of each kind, or of the first --pond-fish=N kinds, keeps the pond's fish from crowding each other.
	var kinds := {}
	for f in Game.state["pond"]["fish"].duplicate():
		if kinds.has(f["fish"]) or kinds.size() >= int(Dev.get_arg("pond-fish", "99")):
			Game.state["pond"]["fish"].erase(f)
		else:
			kinds[f["fish"]] = true
	await _open(Dev.get_arg("screen", "coast"), {})
	if Dev.has("folk"):
		_place_folk(Dev.get_arg("folk").split(","))
	if "pond" in Nav.current:
		# The pond sets its fish out at random, so they are set out again from the seed for the same picture each time.
		var pond: PondView = Nav.current.pond
		for one in pond.fish():
			one["sprite"].queue_free()
		pond.fish().clear()
		pond._rng.seed = int(Game.state["seed"])
		pond.sync()
	_shoot_when_clear()


## Takes the picture at --shot-at seconds, or after --clear-from seconds at the first moment the view is clear (see
## `_clear_view`). A fish cut off by the picture's edge, behind a button, a window or the banner, or crossing a larger
## one is left out of it.
func _shoot_when_clear() -> void:
	while Dev.time < Dev.num("shot-at", 4.0):
		await get_tree().process_frame
		if Dev.has("clear") and Dev.time >= Dev.num("clear-from", 2.5) and _clear_view(int(Dev.get_arg("clear"))):
			break
	var frame := Rect2(Vector2.ZERO, Nav.ui_view()).grow(-6.0)
	var kept := []
	var shown := _fish_in_view()
	shown.sort_custom(func(a, b): return a[1].get_area() > b[1].get_area())
	for one in shown:
		if not frame.encloses(one[1]) or _behind_a_button(one[1]) or kept.any(func(o): return _crossing(one, o)):
			one[0]["sprite"].visible = false
		else:
			kept.append(one)
	await get_tree().process_frame
	Dev._take_shot(Dev.get_arg("shot"), true)


## Whether the view is clear for a picture: no plant in front caught breaking away, and with --leaping the fish on the
## line high in its leap, or else at least `wanted` fish wholly in view with none turning (drawn narrowed, a crumpled
## shape in a still) or crossing another.
func _clear_view(wanted: int) -> bool:
	var layers = Nav.current.get("_layers")
	if layers is ParallaxLayers and layers._fronts.any(func(f): return f["progress"] > 0.0 and f["progress"] < 1.0):
		return false
	if Dev.has("leaping"):
		return Nav.current._line._leap > 0.4 and Nav.current._line._leap < 0.6
	var frame := Rect2(Vector2.ZERO, Nav.ui_view()).grow(-6.0)
	var whole: Array = _fish_in_view().filter(func(one): return frame.encloses(one[1]) and not _behind_a_button(one[1]))
	for i in whole.size():
		if float(whole[i][0].get("width", 1.0)) < 0.99 or whole.slice(0, i).any(func(o): return _crossing(whole[i], o)):
			return false
	return whole.size() >= wanted


## Whether two fish in view cross or touch each other, which small fish of one shoal may.
func _crossing(a: Array, b: Array) -> bool:
	var kind := str(a[0]["id"])
	# Small fish swim packed in a shoal, but two large ones touching read as one shape.
	var packed: bool = Data.fish[kind].get("shoal", false) and b[0]["id"] == kind and a[1].size.x < 32.0 * Nav.ui_zoom / float(Nav.zoom)
	return a[1].grow(2.0).intersects(b[1]) and not packed


## The fish of the coast or the pond that show in the picture, each with where it is in interface pixels.
func _fish_in_view() -> Array:
	var fish: Array = Nav.current.pond.fish() if "pond" in Nav.current else (Nav.current.swimmers.fish if "swimmers" in Nav.current else [])
	var frame := Rect2(Vector2.ZERO, Nav.ui_view())
	var out := []
	for one in fish:
		var s: Sprite2D = one["sprite"]
		if is_instance_valid(s) and s.is_visible_in_tree():
			var r := Nav.rect_to_ui(s.get_global_transform_with_canvas() * s.get_rect())
			if r.intersects(frame):
				out.append([one, r])
	return out


## Whether a fish is partly hidden behind a button, a window or the catch banner.
func _behind_a_button(r: Rect2) -> bool:
	if CatchCard.is_open() and r.intersects(CatchCard._open.get_global_rect()):
		return true
	var over := Nav.ui.find_children("*", "BaseButton", true, false) + Nav.ui.find_children("*", "PanelContainer", true, false)
	return over.any(func(b): return b.is_visible_in_tree() and r.intersects(b.get_global_rect()))


## Stands the first townsfolk at these places along the street, in game pixels, and leaves the rest out of the picture.
func _place_folk(xs: PackedStringArray) -> void:
	var folk: Array = Nav.current._folk
	for i in folk.size():
		folk[i]["sprite"].visible = i < xs.size()
		if i < xs.size():
			folk[i]["x"] = float(xs[i])
			folk[i]["pause"] = 600.0


## A store still's game, some weeks in: on day --day in the weather the scene shows, with --seed laying out other fish
## and townsfolk, --boat another boat and --clients=N only N clients still to visit, and every achievement already
## earned, so no card slides in over the picture.
func _for_the_store(flags: Dictionary) -> void:
	flags.erase("no-hud")
	Game.state["achievements"] = Data.achievements.map(func(a): return a["id"])
	Game.state["time"] = Dev.num("day", 0.0) * Clock.minutes_per_day()
	Game.state["weather"] = str(flags.get("weather", Dev.get_arg("weather", "clear")))
	if Dev.has("seed"):
		Game.state["seed"] = int(Dev.get_arg("seed"))
	# The townsfolk are chosen with the engine's own random numbers, so they are seeded too for the same picture each time.
	seed(int(Game.state["seed"]))
	if Dev.has("boat"):
		Game.state["boat"] = Dev.get_arg("boat")
	if Dev.has("clients"):
		for c in Data.clients.keys().slice(int(Dev.get_arg("clients"))):
			Game.state["clients"][c] = (Data.clients[c]["steps"] as Array).size()


# Helpers -----------------------------------------------------------------

## Leaves the late afternoon's cicadas out of the recordings, keeping the gulls softly where nothing else would play.
func _without_cicadas() -> void:
	if float(Audio.wanted.get("cicadas", 0.0)) <= 0.0:
		return
	var calm: Dictionary = Audio.wanted.duplicate()
	calm.erase("cicadas")
	if calm.values().all(func(v): return float(v) <= 0.0):
		calm["gulls"] = 0.2
	Audio.wanted = calm


## Hides the shore's top bar and button back to town, which a short cuts off or a caption covers, but keeps the names.
func _hide_shore_hud() -> void:
	for c in Nav.ui.get_children():
		if c != Nav.current._names:
			c.visible = false


## Keeps the view on the boat, where it would follow the line out of the narrow frame.
func _hold_on_boat() -> void:
	var coast: Node = Nav.current
	coast._pinned = true
	coast.camera.jump(Vector2(coast.boat_x + 52.0 - coast.camera.view.x / 2.0, CoastCamera.HOME_Y))


func _tall() -> bool:
	return get_window().size.y > get_window().size.x


## A tall window for the shorts is drawn closer than the game draws it, so the boat fills a phone's width.
func _fit_tall() -> void:
	var size := get_window().size
	if not _tall():
		return
	var view := Vector2i(ceili(size.x / float(TALL_ZOOM)), ceili(size.y / float(TALL_ZOOM)))
	if Nav.zoom == TALL_ZOOM and Vector2i(Nav.view()) == view:
		return
	Windowing._fitted = size
	Nav.fit(view, TALL_ZOOM)
	Windowing.view_changed.emit()


## The shop tile selling this item, found by the price written under it.
func _tile_for(id: String) -> Control:
	for b in Nav.ui.find_children("*", "Button", true, false):
		var caption := b.get_node_or_null("Caption")
		if caption is Label and (caption as Label).text == str(Shop.price(id)) and b.is_visible_in_tree():
			return b
	return null


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## The middle of a control, in window pixels.
func _centre(c: Control) -> Vector2:
	return Nav.ui_to_window(c.get_global_rect().get_center()).round()


func _glide(to: Vector2, seconds := 0.7) -> void:
	var from := _pointer.position
	var tw := create_tween()
	tw.tween_method(func(u: float) -> void: _pointer.position = from.lerp(to, u * u * (3.0 - 2.0 * u)).round(), 0.0, 1.0, seconds)
	await tw.finished


## Moves the pointer onto a button and presses it, as a player would, or on a phone taps it with a finger.
func _press(button: BaseButton) -> void:
	if _touch:
		await _wait(0.3)
		_touch_down(_centre(button))
		await _wait(0.08)
		button.pressed.emit()
		return
	await _glide(_centre(button))
	await _wait(0.3)
	_tap()
	button.pressed.emit()


## The logbook's bookmark for a section, while it shows beside the book.
func _bookmark(section: int) -> Button:
	var marks := Nav.ui.find_child("Bookmarks", true, false)
	if marks == null or section + 1 >= marks.get_child_count():
		return null
	var mark: Button = marks.get_child(section + 1)
	var shown: Control = marks.get_parent() if marks.get_parent() is ScrollContainer else marks
	return mark if shown.get_global_rect().encloses(mark.get_global_rect()) else null


## A point on the scene, given in a node's own pixels, in window pixels.
func _on_window(node: CanvasItem, at: Vector2) -> Vector2:
	return (Nav._frame.position + (node.get_global_transform_with_canvas() * at) * float(Nav.zoom)).round()


## A fingertip where the screen is touched, a ring spreading from it a pixel at a time; a held one stays until `_lift`.
func _touch_down(at: Vector2, held := false) -> void:
	if _fade:
		_fade.kill()
	_pointer.scale = Vector2.ONE * Nav.zoom
	_pointer.position = at
	_pointer.visible = true
	_pointer.modulate.a = 1.0
	_ring.position = at
	_ring.scale = _pointer.scale
	var spread := create_tween()
	for k in _ripples.size():
		spread.tween_callback(func() -> void:
			_ring.texture = _ripples[k]
			_ring.modulate.a = 1.0 - float(k) / _ripples.size())
		spread.tween_interval(0.05)
	spread.tween_callback(func() -> void: _ring.modulate.a = 0.0)
	if not held:
		_lift(0.15)


func _lift(after := 0.0) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_pointer, "modulate:a", 0.0, 0.2).set_delay(after)


## The thumb is held on the water while the fish on the line rests and the reel turns, and lifts while it runs.
func _follow_fight() -> void:
	var fight: LineFight = Nav.current.get("fight")
	var down := fight != null and fight.resting()
	if down != _held:
		_held = down
		if down:
			_touch_down(WATER_TOUCH, true)
		else:
			_lift()
	if fight == null:
		_reeling = false


## A small ring spreads from the pointer's tip, so a click reads on screen.
func _tap() -> void:
	_ring.position = _pointer.position
	_ring.scale = _pointer.scale * 0.5
	_ring.modulate.a = 1.0
	var t := create_tween().set_parallel()
	t.tween_property(_ring, "scale", _pointer.scale * 1.2, 0.3)
	t.tween_property(_ring, "modulate:a", 0.0, 0.3)


## The familiar arrow pointer, drawn in the interface's ink and parchment.
static func _arrow() -> Texture2D:
	var rows := [
		"X.........",
		"XX........",
		"XoX.......",
		"XooX......",
		"XoooX.....",
		"XooooX....",
		"XoooooX...",
		"XooooooX..",
		"XoooooooX.",
		"XooooooooX",
		"XoooooXXXX",
		"XooXooX...",
		"XoX.XooX..",
		"XX..XooX..",
		"X....XooX.",
		".....XooX.",
		"......XX..",
	]
	var img := Image.create(10, rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in 10:
			var c: String = rows[y][x]
			if c == "X":
				img.set_pixel(x, y, INK)
			elif c == "o":
				img.set_pixel(x, y, CREAM)
	return ImageTexture.create_from_image(img)


## A fingertip pressed on the glass: a pale disc ringed in cream and then ink, so it shows on light and dark alike.
static func _fingertip() -> Texture2D:
	var img := Image.create(11, 11, false, Image.FORMAT_RGBA8)
	for y in 11:
		for x in 11:
			var d := Vector2(x - 5, y - 5).length()
			if d < 3.5:
				img.set_pixel(x, y, Color(CREAM, 0.45))
			elif d < 4.5:
				img.set_pixel(x, y, Color(CREAM, 0.95))
			elif d < 5.5:
				img.set_pixel(x, y, Color(INK, 0.6))
	return ImageTexture.create_from_image(img)


static func _ripple_texture(radius: int) -> Texture2D:
	var side := radius * 2 + 3
	var img := Image.create(side, side, false, Image.FORMAT_RGBA8)
	var middle := float(radius + 1)
	for y in side:
		for x in side:
			var d := Vector2(x - middle, y - middle).length()
			if absf(d - radius) < 0.5:
				img.set_pixel(x, y, Color(CREAM, 0.9))
			elif absf(d - radius - 1.0) < 0.5:
				img.set_pixel(x, y, Color(INK, 0.45))
	return ImageTexture.create_from_image(img)


static func _ring_texture() -> Texture2D:
	var img := Image.create(11, 11, false, Image.FORMAT_RGBA8)
	for y in 11:
		for x in 11:
			var d := Vector2(x - 5, y - 5).length()
			if d > 3.6 and d < 4.8:
				img.set_pixel(x, y, Color(CREAM, 0.9))
	return ImageTexture.create_from_image(img)
