"""Make a narrated dev log short for YouTube Shorts, Reels and TikTok: the narration is spoken by ElevenLabs, the coast
is recorded in movie mode acting on the narrator's words, and game/tools/trailer/devlog.gd lays the captions, pictures,
music and end card over it.

Usage:
  python tools/trailer/make_devlog.py nero          voices and records whatever is missing, then renders
  python tools/trailer/make_devlog.py nero voice    speaks the narration again
  python tools/trailer/make_devlog.py nero shots    records the shot again
  python tools/trailer/make_devlog.py nero render   renders from the voice and shot already made

The narration needs ELEVENLABS_API_KEY in the environment. Each episode renders into its own folder in
marketing/recordings/videos/dev_logs/, with music. An ad (a narrated short that is not a dev log) is cut from shots
recorded by make_trailer.py into recordings/content/short_shots/, its takes are spoken beforehand by the local voice
into recordings/content/devlog/<name>/, and it renders to marketing/recordings/videos/ads/<folder>/.
"""
import base64
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_trailer as trailer  # noqa: E402

VOICE_ID = "iP95p4xoKVk53GoZ742B"
MODEL = "eleven_v4"
VOICE_LUFS = -22.0
SIZE = (1080, 1920)
DEV_LOGS = trailer.VIDEOS / "dev_logs"
ADS = trailer.VIDEOS / "ads"
# The shot quits itself when the narration ends; this only stops one whose script failed from running on.
MOST_SECONDS = 60
LINK = "https://slowsundaygames.com/fishus-maximus/"
TAGS = "#cozygames #indiegame #pixelart #fishing #gamedev #shorts"
MUSIC_CREDIT = 'Music: "Bard\'s Tales: Peaceful Harp Music Pack" (LITE edition) by Amos Cháb (Mythago Music)'
EPISODES = {
    "day_1": {
        "folder": "dev_day_1",
        # Each take is spoken in one go, so its sentences keep their natural rhythm; the pauses between takes are timed.
        "takes": [
            "Day 1 of making a cozy Roman fishing game. Here's everything I have so far... Today I added a sky. The "
            "coast. A boat. And a dog. Then I read that Romans believed one tiny fish could stop a warship. One even "
            "stopped the emperor's ship. So I added the fish.",
            "He's been rowing for three days.",
            "Follow for day 2.",
        ],
        "shot": "dev_day1",
        "title": "Day 1 of making a cozy Roman fishing game",
        "description": "Pliny the Elder wrote that a tiny fish, the remora, could hold a warship still, and that one "
                       "stopped the emperor Caligula's ship in AD 41. So I added one.",
    },
    "antony": {
        "folder": "dev_day_2",
        "takes": [
            "Day 2 of making a cozy Roman fishing game. Today I made the fish bite. Before, I just stuck them on the "
            "hook. Like Mark Antony, the Roman general. He had divers put fish on his hook, to impress Cleopatra. She "
            "noticed. So the next day, her diver put one on first...",
            "An already salted one. Follow for day 3.",
        ],
        "shot": "dev_antony",
        "title": "Day 2 of making a cozy Roman fishing game",
        "description": "Plutarch tells how Mark Antony had divers hang fish on his hook to impress Cleopatra, and how "
                       "the next day her diver hung a salted fish on it first.",
    },
    "nero": {
        "folder": "dev_day_3",
        "takes": [
            "Day 3 of making a cozy Roman fishing game. Today I added nets. You throw them over a shoal. Then I read "
            "that the emperor Nero fished with a golden net, pulled with purple and scarlet ropes. So I made the net "
            "gold.",
            "It sank. Follow for day 4.",
        ],
        "shot": "dev_nero",
        "title": "Day 3 of making a cozy Roman fishing game",
        "description": "Suetonius writes that the emperor Nero fished with a golden net drawn by purple and scarlet "
                       "cords. So I made the net gold.",
    },
    "ray": {
        "folder": "dev_day_4",
        "takes": [
            "Day 4 of making a cozy Roman fishing game. Today I added the numbing ray. It's a real fish, and it gives "
            "you an electric shock. A Roman doctor prescribed it for headaches. You put the live ray on your head, "
            "until your head goes numb.",
            "He says it's working. Follow for day 5.",
        ],
        "shot": "dev_ray",
        "title": "Day 4 of making a cozy Roman fishing game",
        "description": "In AD 47 the Roman doctor Scribonius Largus wrote that a live electric ray, laid on the head "
                       "until it goes numb, cures a headache.",
    },
    "orata": {
        "folder": "dev_day_5",
        "takes": [
            "Day 5 of making a cozy Roman fishing game. Today I added oyster beds. Oyster farming was invented right "
            "here, by a Roman called Orata. He was so good at it, people joked he could grow oysters on his roof. So "
            "I grew oysters on the roof.",
            "The boat sits a bit lower now. Follow for day 6.",
        ],
        "shot": "dev_orata",
        "title": "Day 5 of making a cozy Roman fishing game",
        "description": "Sergius Orata laid the first oyster beds in the Lucrine Lake by Naples, and the orator Crassus "
                       "joked that he could grow oysters on his roof tiles.",
    },
    "roman_eel_fact": {
        "folder": "short_roman_eel_fact",
        "ad": True,
        "takes": [
            "A Roman lady once put earrings on her pet eel. Rich Romans kept eels as pets, in fish ponds right "
            "here on the Bay of Naples. One famous Roman even cried when his eel died. And her eel was so famous, "
            "people came just to see it. So I put it in my fishing game. You catch a moray... keep it in your pond... "
            "and give it earrings.",
            "Meet Hortensia.",
        ],
        "shots": ["capri_moray", "pond_moray", "moray_swim", "town_street", "moray_catch"],
    },
}


def characters_left(key):
    req = urllib.request.Request("https://api.elevenlabs.io/v1/user/subscription", headers={"xi-api-key": key})
    with urllib.request.urlopen(req) as r:
        sub = json.load(r)
    return int(sub["character_limit"]) - int(sub["character_count"])


def speak(key, text):
    """One take with the time of each character, waiting and trying again while the account is busy."""
    req = urllib.request.Request(
        f"https://api.elevenlabs.io/v1/text-to-speech/{VOICE_ID}/with-timestamps",
        data=json.dumps({"text": text, "model_id": MODEL}).encode(),
        headers={"xi-api-key": key, "Content-Type": "application/json"})
    for wait in (20, 40, 60, 60):
        try:
            with urllib.request.urlopen(req) as r:
                return json.load(r)
        except urllib.error.HTTPError as e:
            if e.code != 429:
                raise
            print(f"busy; trying again in {wait} s")
            time.sleep(wait)
    sys.exit("ElevenLabs stayed busy")


def voice(episode, out):
    """Speaks each take and saves it as a .wav with a list of its words and when each is said."""
    key = os.environ.get("ELEVENLABS_API_KEY")
    if not key:
        sys.exit("set ELEVENLABS_API_KEY to speak the narration")
    needed = sum(len(t) for t in episode["takes"])
    left = characters_left(key)
    if left < needed:
        sys.exit(f"the narration needs {needed} characters and the account has {left} left")
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("take_*"):
        old.unlink()
    for i, text in enumerate(episode["takes"]):
        result = speak(key, text)
        mp3 = out / f"take_{i}.mp3"
        mp3.write_bytes(base64.b64decode(result["audio_base64"]))
        to_wav(mp3, out / f"take_{i}.wav")
        (out / f"take_{i}.json").write_text(json.dumps(words(result["alignment"]), indent=1))
    print(f"spoke {needed} characters")


def to_wav(mp3, wav):
    """Saves a take at the same loudness as the others, since each is spoken separately and comes back a little louder
    or quieter."""
    probe = subprocess.run([str(trailer.FFMPEG), "-hide_banner", "-nostats", "-i", str(mp3), "-af", "ebur128", "-f", "null",
                            "-"], capture_output=True, text=True, check=True).stderr
    loudness = float(probe[probe.rindex("I:"):].split()[1])
    subprocess.run([str(trailer.FFMPEG), "-y", "-loglevel", "error", "-i", str(mp3), "-af", f"volume={VOICE_LUFS - loudness}dB",
                    "-ar", "44100", "-ac", "1", str(wav)], check=True)


def words(alignment):
    """Groups the characters ElevenLabs timed into words, each with its text, start and end in seconds."""
    found = []
    current = None
    for ch, start, end in zip(alignment["characters"], alignment["character_start_times_seconds"],
                              alignment["character_end_times_seconds"]):
        if ch.isspace():
            current = None
            continue
        if current is None:
            current = {"text": "", "start": start, "end": end}
            found.append(current)
        current["text"] += ch
        current["end"] = end
    return found


def record(name, episode, voice_dir):
    """Records the coast acting on the narration's words, as numbered frames with its sound beside them."""
    folder = voice_dir / "shot"
    if folder.exists():
        shutil.rmtree(folder)
    folder.mkdir(parents=True)
    trailer.godot(["--write-movie", str(folder / "f.png"), "--fixed-fps", str(trailer.FPS), "--quit-after",
                   str(MOST_SECONDS * trailer.FPS), "--", f"--window={SIZE[0]}x{SIZE[1]}", "--no-save",
                   f"--trailer-shot={episode['shot']}", f"--voice={voice_dir}", f"--episode={name}"], SIZE)
    frames = len(list(folder.glob("f*.png")))
    expected = int((voice_dir / "length.txt").read_text())
    # The movie writer can stall under a busy graphics card, which leaves the shot short and its sound out of step.
    if frames < expected:
        sys.exit(f"the shot has {frames} frames of the {expected} it should")
    print(f"recorded {frames} frames")


def render(name, episode, voice_dir, music):
    ad = episode.get("ad", False)
    folder = (ADS if ad else DEV_LOGS) / episode["folder"]
    folder.mkdir(parents=True, exist_ok=True)
    stem = episode["folder"] + ("" if music else "_no_music")
    avi = trailer.WORK / f"{stem}.avi"
    cover = folder / ("thumbnail.png" if ad else "cover.png")
    trailer.godot(["--write-movie", str(avi), "--fixed-fps", str(trailer.FPS), "--quit-after", str(MOST_SECONDS * trailer.FPS),
                   "res://tools/trailer/devlog.tscn", "--", f"--window={SIZE[0]}x{SIZE[1]}", "--no-save",
                   f"--shots={voice_dir}", f"--voice={voice_dir}", f"--episode={name}",
                   f"--cut-shots={trailer.WORK / 'short_shots'}",
                   *([f"--cover={cover}"] if music else ["--no-music"])], SIZE)
    mp4 = folder / f"{stem}.mp4"
    # The ads are levelled like the trailer's shorts, which they sit beside.
    encode(avi, mp4, "I=-16:TP=-3:LRA=11" if ad else "I=-14:TP=-1.5:LRA=11")
    avi.unlink()
    print(f"ready: {mp4}")


def encode(avi, mp4, target):
    """H.264 in the standard HD colours for the phone apps, the sound brought to the target loudness in two passes, so
    the level is set once for the whole video rather than pumped from moment to moment."""
    # The first frame goes, picture and sound together, since the overlay's layer is only drawn from the second.
    source = ["-ss", f"{1 / trailer.FPS:.6f}", "-i", str(avi)]
    probe = subprocess.run([str(trailer.FFMPEG), "-hide_banner", *source, "-af", f"loudnorm={target}:print_format=json",
                            "-f", "null", "-"], capture_output=True, text=True, check=True).stderr
    m = json.loads(probe[probe.rindex("{"):probe.rindex("}") + 1])
    second = (f"loudnorm={target}:measured_I={m['input_i']}:measured_TP={m['input_tp']}:measured_LRA={m['input_lra']}:"
              f"measured_thresh={m['input_thresh']}:offset={m['target_offset']}:linear=true")
    subprocess.run([str(trailer.FFMPEG), "-y", "-loglevel", "error", *source, "-af", second, "-ar", "48000",
                    "-vf", "zscale=rangein=full:range=limited:matrixin=470bg:matrix=709,setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=tv,format=yuv420p",
                    "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv",
                    "-c:v", "libx264", "-preset", "slow", "-crf", "16", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k",
                    "-movflags", "+faststart", str(mp4)], check=True)


def write_text(episode, folder):
    day = episode["title"].split()[1]
    following = int(day) + 1
    (folder / "title.txt").write_text(episode["title"] + "\n", encoding="utf-8")
    (folder / "description.txt").write_text(
        f"{episode['description']} Fishus Maximus is a cozy Roman fishing game, out now and free to try at "
        f"slowsundaygames.com. Follow for day {following}.\n\n{LINK}\n\n{MUSIC_CREDIT}\n\n{TAGS}\n", encoding="utf-8")


def main():
    if len(sys.argv) < 2 or sys.argv[1] not in EPISODES:
        sys.exit(f"name an episode: {', '.join(EPISODES)}")
    name = sys.argv[1]
    step = sys.argv[2] if len(sys.argv) > 2 else ""
    episode = EPISODES[name]
    voice_dir = trailer.WORK / "devlog" / name
    if episode.get("ad"):
        if not (voice_dir / "take_0.json").exists():
            sys.exit(f"speak the takes with the local voice into {voice_dir} first")
        cut = {"dir": trailer.WORK / "short_shots", "size": SIZE}
        for shot in episode["shots"]:
            if step == "shots" or not (cut["dir"] / shot / "f.wav").exists():
                trailer.record(shot, cut)
        if step in ("", "render"):
            render(name, episode, voice_dir, True)
        return
    voiced = step == "voice" or (step == "" and not (voice_dir / "take_0.json").exists())
    if voiced:
        voice(episode, voice_dir)
    # The shot acts on the narrator's words, so it is recorded again whenever the narration is.
    if step == "shots" or voiced or (step == "" and not (voice_dir / "shot" / "f.wav").exists()):
        record(name, episode, voice_dir)
    if step in ("", "render"):
        folder = DEV_LOGS / episode["folder"]
        folder.mkdir(parents=True, exist_ok=True)
        write_text(episode, folder)
        render(name, episode, voice_dir, True)


if __name__ == "__main__":
    main()
