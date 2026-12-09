extends Node
## What every dev log shot shares: the episode's timeline, a clock counted in the frames the movie writer has drawn, a
## camera held still, and small helpers for putting things on the coast, in the water and on the fisherman's head. A
## shot in shots.gd opens the coast and adds one of the episode scripts that extend this.

const DevlogPlan := preload("res://tools/trailer/devlog_plan.gd")
const FPS := 30.0
const SFX := "res://assets/audio/sfx/"
## The top of the fisherman's hat on his picture, which a thing put on his head rests on.
const HAT := Vector2(31, 11)

var coast: Node
var plan: DevlogPlan
var _done := {}
var _hull_bottoms := PackedFloat32Array()


func _ready() -> void:
	# After the coast and the trailer's shots have moved everything for the frame, and before the sound is mixed.
	process_priority = 150
	coast = Nav.current
	plan = DevlogPlan.new(Dev.get_arg("episode"), Dev.get_arg("voice"))
	# make_devlog.py checks the recording has every frame this asks for, since the movie writer can stall.
	var f := FileAccess.open(Dev.get_arg("voice").path_join("length.txt"), FileAccess.WRITE)
	f.store_string(str(ceili((DevlogPlan.FROM + plan.total) * FPS)))
	f.close()
	coast._pinned = true
	setup()


func _process(delta: float) -> void:
	var t := now()
	if t > plan.total + 0.3:
		get_tree().quit()
		return
	step(t, delta)


## Sets the episode's scene up once the coast is open.
func setup() -> void:
	pass


## Moves the episode's scene on to a moment of the edit.
func step(_t: float, _delta: float) -> void:
	pass


## Seconds into the edit, which starts DevlogPlan.FROM seconds into the recording.
func now() -> float:
	return Engine.get_frames_drawn() / FPS - DevlogPlan.FROM


## Seconds since one of the episode's named cues, negative before it.
func since(name: String, t: float) -> float:
	return t - plan.cue(String(plan.ep["cues"][name]))


func once(key: String) -> bool:
	if _done.has(key):
		return false
	_done[key] = true
	return true


## Rises past 1 and settles back, for things that pop into place.
static func pop(u: float) -> float:
	if u <= 0.0:
		return 0.0
	if u >= 1.0:
		return 1.0
	var v := u - 1.0
	return 1.0 + 2.70158 * v * v * v + 1.70158 * v * v


static func ease_out(u: float) -> float:
	var v := 1.0 - clampf(u, 0.0, 1.0)
	return 1.0 - v * v


## Plays one of the game's sounds by its file name on the effects bus, so the recording keeps it, even one the trailer
## takes out of the game's own list such as the dog's bark.
func sfx(name: String, db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load(SFX + name + ".ogg")
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = "Effects"
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


## A picture on the coast in front of the boat, placed in the world with at().
func prop(path: String, z := 1) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(path)
	s.z_index = z
	coast._lit.add_child(s)
	return s


## A fish in the water, drawn and shaded under the surface like the fish that swim there.
func water_fish(id: String) -> Sprite2D:
	var s := Swimmers.sprite_for(id, coast.swimmers.texture_for(id))
	s.material.set_shader_parameter("keep", Murk.FISH_KEEP)
	coast.swimmers.add_child(s)
	return s


## Puts a sprite with its middle at a point in the world.
func at(s: Node2D, world: Vector2) -> void:
	s.position = (world - coast.camera.cam).round()


## The top of the fisherman's hat in the world, moving with the boat as it bobs.
func head() -> Vector2:
	var boat: BoatView = coast._boat
	var p: Sprite2D = boat.person
	var x := 63.0 - HAT.x if p.flip_h else HAT.x
	return p.position + coast.camera.cam + Vector2(x, HAT.y)


## Where the boat's picture has its top left corner in the world, as it bobs.
func boat_corner() -> Vector2:
	return coast._boat.boat.position + coast.camera.cam


## The lowest solid row of the boat's picture in a column, its keel there.
func hull_bottom(col: int) -> float:
	if _hull_bottoms.is_empty():
		var img: Image = coast._boat.boat.texture.get_image()
		if img.is_compressed():
			img.decompress()
		_hull_bottoms.resize(img.get_width())
		for x in img.get_width():
			for y in range(img.get_height() - 1, -1, -1):
				if img.get_pixel(x, y).a > 0.5:
					_hull_bottoms[x] = y
					break
	return _hull_bottoms[clampi(col, 0, _hull_bottoms.size() - 1)]


## Keeps the fish that swim by from coming to the bait, so only the episode's own fish takes it.
func keep_fish_away() -> void:
	for f in coast.swimmers.fish:
		if f["state"] in ["curious", "approach"]:
			f["state"] = "swim"

