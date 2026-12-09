extends RefCounted
## A dev log episode and its timeline: when each take of the narration starts and when each word is said, so the edit and
## the shot that acts on the narrator's words find the same moment for a cue.

## Seconds of quiet before the first take, between a take and the gap after it, between a gap and the next take, and
## after the last word.
const LEAD_IN := 0.25
const GAP_LEAD := 0.25
const GAP_TAIL := 0.15
const END_HOLD := 1.9
## Seconds of the shot recorded before the edit starts, so the coast has settled by its first frame.
const FROM := 1.0

## One episode. Times are given as cues: "start", "gap:0" for the pause after the first take, or a take and a word, such
## as "0:fish#2" for the second "fish" in the first take. `gaps` are the pauses after each take but the last; `pops` are
## the pictures and name cards laid over the shot, each shown from `at` until `until`; `cues` are the moments the shot
## acts on; `cover` is the moment saved as the thumbnail; the end card comes in at `end`.
const DAY_1 := {
	"day": 1,
	"follow": "Follow for day 2",
	"gaps": [1.7, 1.5],
	"place": "harbour",
	"pops": [
		{"kind": "picture", "picture": "res://assets/art/fish_banner/goby.png", "label": "REMORA", "sound": "tab_1", "at": "0:fish", "until": "0:One#2"},
		{"kind": "card", "name": "EMPEROR CALIGULA", "note": "AD 41", "sound": "tab_2", "at": "0:even", "until": "0:added#2"},
	],
	"cues": {"sky": "0:sky", "coast": "0:coast", "boat": "0:boat", "dog": "0:dog", "fish": "0:So#2", "stick": "0:fish#2",
		"row": "1:He's", "days": "1:rowing"},
	"cover": "gap:1",
	"end": "2:Follow",
}
const ANTONY := {
	"day": 6,
	"follow": "Follow for day 7",
	"gaps": [1.9],
	"place": "harbour",
	"pops": [
		{"kind": "card", "name": "MARK ANTONY", "note": "Roman general", "sound": "tab_1", "at": "0:Antony", "until": "0:impress"},
		{"kind": "card", "name": "CLEOPATRA", "note": "Queen of Egypt", "sound": "tab_2", "at": "0:Cleopatra", "until": "0:So"},
		{"kind": "card", "name": "SALTED FISH", "note": "From the Black Sea", "sound": "tab_1", "at": "1:salted", "until": "1:Follow"},
	],
	"cues": {"bite": "0:bite", "stuck": "0:stuck", "gone": "0:So", "take": "0:first", "up": "gap:0"},
	"cover": "1:one",
	"end": "1:Follow",
}
const NERO := {
	"day": 13,
	"follow": "Follow for day 14",
	"gaps": [1.6],
	"place": "open_bay",
	"pops": [
		{"kind": "card", "name": "EMPEROR NERO", "note": "AD 54 to 68", "sound": "tab_1", "at": "0:Nero", "until": "0:So"},
	],
	"cues": {"throw": "0:throw", "haul": "0:Then", "gold": "0:gold", "sank": "1:It"},
	"cover": "gap:0",
	"end": "1:Follow",
}
const RAY := {
	"day": 24,
	"follow": "Follow for day 25",
	"gaps": [1.6],
	"place": "open_bay",
	"pops": [
		{"kind": "card", "name": "SCRIBONIUS LARGUS", "note": "Roman doctor, AD 47", "sound": "tab_1", "at": "0:doctor", "until": "0:put"},
	],
	"cues": {"ray": "0:numbing", "zap": "0:electric", "zap2": "0:shock", "leap": "0:ray#2", "numb": "0:numb", "calm": "1:He",
		"working": "1:working"},
	"cover": "gap:0",
	"end": "1:Follow",
}
const ORATA := {
	"day": 37,
	"follow": "Follow for day 38",
	"gaps": [1.8],
	"place": "lucrine",
	"pops": [
		{"kind": "card", "name": "LUCRINE LAKE", "note": "Near Naples", "sound": "tab_1", "at": "0:here", "until": "0:Orata"},
		{"kind": "card", "name": "SERGIUS ORATA", "note": "About 95 BC", "sound": "tab_2", "at": "0:Orata", "until": "0:roof"},
	],
	"cues": {"down": "0:added", "beds": "0:oyster", "up": "0:farming", "grow": "0:grew", "lower": "1:sits"},
	"cover": "1:now",
	"end": "1:Follow",
}
const EPISODES := {"day_1": DAY_1, "antony": ANTONY, "nero": NERO, "ray": RAY, "orata": ORATA}

var ep: Dictionary
## Each take's words, with their times in the take.
var words: Array = []
var take_start: Array[float] = []
var gap_start: Array[float] = []
var total := 0.0
var _cues := {}


func _init(name: String, voice_dir: String) -> void:
	ep = EPISODES[name]
	while FileAccess.file_exists(voice_dir.path_join("take_%d.json" % words.size())):
		words.append(JSON.parse_string(FileAccess.get_file_as_string(voice_dir.path_join("take_%d.json" % words.size()))))
	var at := LEAD_IN
	for i in words.size():
		take_start.append(at)
		var end := at + float(words[i][-1]["end"])
		if i < words.size() - 1:
			gap_start.append(end + GAP_LEAD)
			at = gap_start[-1] + float(ep["gaps"][i]) + GAP_TAIL
		else:
			total = end + END_HOLD


## When a cue falls, in seconds into the video.
func cue(c: String) -> float:
	if not _cues.has(c):
		_cues[c] = _find(c)
	return _cues[c]


func _find(c: String) -> float:
	if c == "start":
		return 0.0
	if c.begins_with("gap:"):
		return gap_start[int(c.trim_prefix("gap:"))]
	var take := int(c.get_slice(":", 0))
	var word := c.get_slice(":", 1)
	var nth := int(word.get_slice("#", 1)) if word.contains("#") else 1
	word = word.get_slice("#", 0).to_lower()
	for w in words[take]:
		if bare(String(w["text"])).to_lower() == word:
			nth -= 1
			if nth == 0:
				return take_start[take] + float(w["start"])
	push_error("devlog: no cue %s" % c)
	return 0.0


static func bare(text: String) -> String:
	return text.rstrip(".,!?")
