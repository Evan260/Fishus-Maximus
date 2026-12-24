"""Make the Steam trailer, the Google Play listing's video and the vertical shorts for YouTube Shorts, Reels and TikTok:
record each scripted shot in movie mode, then cut them together with the cards, captions, the end card and the music,
all in Godot, and keep an .mp4 copy beside each .avi.

Usage:
  python tools/trailer/make_trailer.py              records any shot not yet recorded, then renders the trailer
  python tools/trailer/make_trailer.py shots cast   records just those shots again
  python tools/trailer/make_trailer.py render       renders from the shots already recorded
  python tools/trailer/make_trailer.py render 40    renders a preview from 40 seconds in, into recordings/content/
  Add --cut=NAME to any of these for one of the shorts named in SHORTS below, whose shots are recorded in a tall
  1080x1920 frame, the game drawn six screen pixels to the game pixel, or --cut=play_store for the Google Play video,
  recorded at 1920x1080 with the phone's interface (--phone), its taps shown as a fingertip, or --cut=app_store for
  the App Store listing's preview, the same shortened to Apple's half minute at the 1920x886 it takes, or --cut=website
  for the trailer with an end card for slowsundaygames.com.

Each finished video goes to its own folder in marketing/recordings/videos/, beside its title, description and
thumbnail; the shot frames it is cut from are kept in marketing/recordings/content/, the trailer's in trailer_shots/,
the Google Play video's in phone_shots/ and the shorts' in short_shots/, so a change to an edit renders again in a
minute or two. Both are kept out of git. The shots are scripted in game/tools/trailer/shots.gd and the edits, with their
cards, captions and music, in game/tools/trailer/edit.gd. Every shot plays a made-up game that is never saved.
"""
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
VIDEOS = ROOT / "marketing" / "recordings" / "videos"
WORK = ROOT / "marketing" / "recordings" / "content"
DESKTOP = ROOT / "marketing" / "desktop.png"
FPS = 30
# The strip runs the full width of the frame at three screen pixels to the game pixel, 90 game pixels tall.
STRIP_SCALE = 3
# Screen rows at the bottom of a tall frame that phone apps cover with a video's caption and buttons.
PHONE_BOTTOM = 420
# Evan's Mac renders these too, where Godot and ffmpeg live elsewhere; $GODOT and $FFMPEG name them there.
GODOT = Path(os.environ["GODOT"]) if os.environ.get("GODOT") else (
    Path.home() / "AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe"
    / "Godot_v4.7.2-stable_win64_console.exe")
FFMPEG = Path(os.environ["FFMPEG"]) if os.environ.get("FFMPEG") else (
    Path.home() / "AppData/Local/Microsoft/WinGet/Packages/Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe"
    / "ffmpeg-9.0.2-full_build/bin/ffmpeg.exe")
# name: seconds to record. The edit takes its part of each from edit.gd; a shot starts a moment early so its screen has
# opened and settled before the part that is used.
SHOTS = {
    "dawn": 12,
    "cast": 34,
    "rocky": 7,
    "capri": 7,
    "misenum": 7,
    "wreck": 10,
    "night": 14,
    "logbook": 12,
    "town": 9,
    "boatwright": 6,
    "sail": 10,
    "dog": 7,
    "pond": 10,
    "strip": 12,
    "endcard": 9,
    "legend": 30,
    "boat_skiff": 7,
    "boat_fishing": 7,
    "boat_sailing": 7,
    "boat_big": 8,
    "pet_hound": 6,
    "pet_molossian": 6,
    "pet_sighthound": 6,
    "pet_sheepdog": 6,
    "desk": 12,
    "idle": 7,
    "idle_dog": 6,
    "wreck_dive": 15,
    "pond_bell": 13,
    "rain": 9,
    "night_harbour": 8,
    "storm_boat": 40,
    "storm_deep": 40,
    "calm_loop": 34,
    "moray_swim": 14,
    "capri_moray": 16,
    "moray_catch": 30,
    "pond_moray": 20,
    "town_street": 10,
}
# Each cut's shots, its frame, where its shots are kept and where it is written.
CUTS = {
    "trailer": {"shots": ["dawn", "cast", "rocky", "capri", "misenum", "wreck", "night", "logbook", "town", "boatwright", "sail",
                          "dog", "pond", "strip", "endcard"],
                "size": (1920, 1080), "dir": WORK / "trailer_shots", "out": VIDEOS / "steam_trailer" / "steam_trailer.avi"},
    # The trailer again for slowsundaygames.com, whose end card sends people to the website instead of Steam.
    "website": {"size": (1920, 1080), "dir": WORK / "trailer_shots", "out": VIDEOS / "website_trailer" / "website_trailer.avi"},
    # The Google Play listing's video shows the game as a phone gives it, and nothing a phone does not have.
    "play_store": {"shots": ["cast", "capri", "night", "logbook", "town", "boatwright", "dog", "pond", "endcard"],
                   "size": (1920, 1080), "dir": WORK / "phone_shots", "flags": ["--phone"],
                   "out": VIDEOS / "play_store_trailer" / "play_store_trailer.avi"},
    # The App Store listing's preview: the Google Play video inside Apple's half minute. App Store Connect takes a
    # preview at 1920x886 whatever iPhone it is shown on, and 886 is not a whole number of game pixels, so the frame is
    # two rows taller and the encode crops them. It is kept as the frames Godot wrote rather than an .avi, so the one
    # encode it is given is the H.264 Apple takes; pixel art loses something to every encode it passes through.
    "app_store": {"shots": ["cast", "capri", "night", "logbook", "town", "boatwright", "dog", "pond", "endcard"],
                  "size": (1920, 888), "dir": WORK / "app_store_shots", "flags": ["--phone"],
                  "out": VIDEOS / "app_store_preview" / "app_store_preview.png"},
}
CUTS["website"]["shots"] = CUTS["trailer"]["shots"]
# The shorts are all recorded in the tall frame and share their shots: cut name, its folder and its shots.
SHORTS = {
    "legend": ("legend", ["legend", "endcard"]),
    "first_vs_last": ("first_boat_vs_last", ["boat_skiff", "boat_fishing", "boat_sailing", "boat_big", "endcard"]),
    "cozy_sounds": ("cozy_sounds", ["dawn", "cast", "rain", "pond", "night_harbour", "endcard"]),
    "pet_the_dog": ("pet_the_dog", ["pet_hound", "pet_molossian", "pet_sighthound", "pet_sheepdog", "endcard"]),
    "on_my_desktop": ("on_my_desktop", ["desk", "idle", "idle_dog", "endcard"]),
    "shipwreck": ("shipwreck", ["wreck_dive", "endcard"]),
    "fish_by_name": ("fish_by_name", ["pond_bell", "endcard"]),
    "what_did_i_catch": ("what_did_i_catch", ["storm_boat", "storm_deep", "endcard"]),
    "perfect_cast_loop": ("perfect_cast_loop", ["calm_loop"]),
}
for _cut, (_folder, _shots) in SHORTS.items():
    CUTS[_cut] = {"shots": _shots, "size": (1080, 1920), "dir": WORK / "short_shots",
                  "out": VIDEOS / "ads" / f"short_{_folder}" / f"short_{_folder}.avi"}
# A loop's edit runs LOOP_FADE seconds past its length, which the .mp4 fades into its opening so the end meets the start.
LOOP_FADE = 0.6
CUTS["perfect_cast_loop"]["loop"] = 10.0


def godot(args, size):
    """Runs Godot at the given window size, which movie mode takes from the project's window setting when it starts."""
    override = ROOT / "game" / "override.cfg"
    if override.exists():
        sys.exit(f"{override} already exists; move it aside first")
    override.write_text(f"[display]\n\nwindow/size/window_width_override={size[0]}\nwindow/size/window_height_override={size[1]}\n\n"
                        "[editor]\n\nmovie_writer/mjpeg_quality=0.95\n")
    try:
        subprocess.run([str(GODOT), "--path", str(ROOT / "game"), *args], check=True)
    finally:
        override.unlink()


def record(name, cut):
    folder = cut["dir"] / name
    if folder.exists():
        shutil.rmtree(folder)
    folder.mkdir(parents=True)
    strip = name in ("strip", "desk")
    size = (cut["size"][0], 90 * STRIP_SCALE) if strip else cut["size"]
    shape = [f"--strip-scale={STRIP_SCALE}", f"--strip-width={size[0] // STRIP_SCALE}"] if strip else [f"--window={size[0]}x{size[1]}"]
    # A .png movie is written as numbered frames with the sound beside them in a .wav of the same name.
    godot(["--write-movie", str(folder / "f.png"), "--fixed-fps", str(FPS), "--quit-after", str(SHOTS[name] * FPS),
           "--", *shape, *cut.get("flags", []), "--no-save", f"--trailer-shot={name}"], size)


def render(name, cut, start=0.0):
    """Renders the cut, or with a start time a preview from that moment on into the work folder."""
    out = WORK / "preview.avi" if start else cut["out"]
    out.parent.mkdir(parents=True, exist_ok=True)
    size = cut["size"]
    # Only the cuts with a strip shot are laid over a desktop; the phone's cuts show nothing a phone does not have.
    wants_desk = any(shot in ("strip", "desk") for shot in cut["shots"])
    desk = desktop_frame(size, WORK / f"desktop_{size[0]}x{size[1]}.png") if wants_desk else None
    desk_args = [f"--desktop={desk[0]}", f"--taskbar={desk[1]}"] if desk else []
    # The edit quits when it ends; the frame limit only stops a run whose script failed to load from going on forever.
    godot(["--write-movie", str(out), "--fixed-fps", str(FPS), "--quit-after", str(200 * FPS), "res://tools/trailer/edit.tscn",
           "--", f"--window={size[0]}x{size[1]}", "--no-save", f"--shots={cut['dir']}", f"--cut={name}", f"--from={start}",
           *desk_args], size)
    if start:
        print(f"ready: {out}")
    elif out.suffix == ".avi":
        mp4_copy(out, cut.get("loop", 0.0))
        print(f"ready: {out}")
    else:
        app_store_mp4(out)


def mp4_copy(avi, loop=0.0):
    """Writes an .mp4 beside the .avi: about a tenth of its size, and the format Steam and most upload pages want, with
    its sound brought to the loudness video sites play at. A loop's .mp4 is `loop` seconds long, starting LOOP_FADE in,
    its last LOOP_FADE seconds faded into the edit's first. Skipped without ffmpeg."""
    if not FFMPEG.exists():
        print("no ffmpeg, so no .mp4 copy")
        return
    # The AAC encoder overshoots sharp clicks by about 2 dB, so peaks are held at -3 dBTP to stay under 0 once encoded.
    level = "loudnorm=I=-16:TP=-3:LRA=11"
    if loop:
        f, end = LOOP_FADE, loop + LOOP_FADE
        # The reel's loud clicks are held down, then one fixed gain gives -16 and keeps both sides of the seam level.
        sound = (f"[0:a]asplit[a1][a2];[a1]atrim={f}:{end},asetpts=PTS-STARTPTS[aa];"
                 f"[a2]atrim=0:{f},asetpts=PTS-STARTPTS[ab];[aa][ab]acrossfade=d={f}:c1=tri:c2=tri,"
                 "aresample=192000,alimiter=limit=0.18:attack=0.5:release=5:level=false")
        probe = subprocess.run([str(FFMPEG), "-hide_banner", "-nostats", "-i", str(avi), "-filter_complex",
                                f"{sound},ebur128", "-f", "null", "-"], capture_output=True, text=True, check=True).stderr
        gain = -16.0 - float(probe[probe.rindex("I:"):].split()[1])
        joined = (f"[0:v]split[v1][v2];[v1]trim={f}:{end},setpts=PTS-STARTPTS[va];"
                  f"[v2]trim=0:{f},setpts=PTS-STARTPTS[vb];"
                  f"[va][vb]xfade=transition=fade:duration={f}:offset={loop - f}[v];"
                  f"{sound},volume={gain:.2f}dB,alimiter=limit=0.6:attack=0.5:release=5:level=false,aresample=48000[a]")
        sound = ["-filter_complex", joined, "-map", "[v]", "-map", "[a]"]
    else:
        sound = ["-af", level]
    subprocess.run([str(FFMPEG), "-y", "-loglevel", "error", "-i", str(avi), *sound, "-c:v", "libx264", "-preset", "slow", "-crf", "16",
                    "-pix_fmt", "yuv420p", "-ar", "48000", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", str(avi.with_suffix(".mp4"))],
                   check=True)


def app_store_mp4(frames):
    """Apple's app preview, encoded from the frames Godot wrote: cropped from the 1920x888 the game renders in whole
    pixels to the 1920x886 App Store Connect takes, then H.264 at 11 Mbps with AAC stereo at 48 kHz, inside Apple's
    limits of 10 to 12 Mbps, 30 frames a second and 15 to 30 seconds. Skipped without ffmpeg, as on a Mac, where
    tools/trailer/app_store_encode.swift makes the same file from the same frames."""
    out = frames.with_suffix(".mp4")
    if not FFMPEG.exists():
        print(f"no ffmpeg, so no {out.name}; encode {frames.parent} another way")
        return
    subprocess.run([str(FFMPEG), "-y", "-loglevel", "error", "-framerate", str(FPS), "-start_number", "0",
                    "-i", str(frames.parent / f"{frames.stem}%08d.png"), "-i", str(frames.with_suffix(".wav")),
                    "-filter:v", "crop=1920:886:0:1", "-c:v", "libx264", "-profile:v", "high", "-level", "4.0",
                    "-preset", "slow", "-b:v", "11M", "-maxrate", "12M", "-bufsize", "24M", "-pix_fmt", "yuv420p",
                    "-r", str(FPS), "-af", "loudnorm=I=-16:TP=-3:LRA=11", "-c:a", "aac", "-b:a", "256k",
                    "-ar", "48000", "-ac", "2", "-movflags", "+faststart", str(out)], check=True)
    print(f"ready: {out}")


def desktop_frame(size, out):
    """The desktop screenshot, marketing/desktop.png, cut to the frame's shape from its bottom, where the strip sits, or
    from its middle for a tall frame, and scaled to fit. A tall frame keeps its bottom rows clear for the captions phone
    apps lay over a video, so the desktop fills the frame above them and its taskbar's colour runs on below it. Returns
    the path and how far up from the frame's bottom the taskbar's top is, or None without a screenshot."""
    if not DESKTOP.exists():
        return None
    from PIL import Image
    shot = Image.open(DESKTOP).convert("RGB")
    below = PHONE_BOTTOM if size[1] > size[0] else 0
    shown = (size[0], size[1] - below)
    tall = round(shot.width * shown[1] / shown[0])
    if tall <= shot.height:
        shot = shot.crop((0, shot.height - tall, shot.width, shot.height))
    else:
        wide = round(shot.height * shown[0] / shown[1])
        shot = shot.crop(((shot.width - wide) // 2, 0, (shot.width - wide) // 2 + wide, shot.height))
    taskbar = taskbar_height(shot)
    factor = shown[0] / shot.width
    frame = Image.new("RGB", tuple(size), shot.getpixel((shot.width // 2, shot.height - 1)))
    frame.paste(shot if shot.size == shown else shot.resize(shown, Image.LANCZOS), (0, 0))
    out.parent.mkdir(parents=True, exist_ok=True)
    frame.save(out)
    return out, round(taskbar * factor) + below


def taskbar_height(shot):
    """How tall the taskbar along the screenshot's bottom is: the rows up from the bottom that keep the bottom row's
    dark, even colour. A row's median is used, so the app icons on the taskbar do not break it up."""
    import numpy as np
    rows = np.median(np.asarray(shot.convert("L"), dtype=float), axis=1)
    base = rows[-1]
    height = 0
    while height < len(rows) // 4 and abs(rows[-1 - height] - base) < 12:
        height += 1
    return height


def main():
    args = sys.argv[1:]
    name = "trailer"
    for a in args:
        if a.startswith("--cut="):
            name = a.split("=", 1)[1]
            if name not in CUTS:
                sys.exit(f"no cut named {name}; the cuts are {', '.join(CUTS)}")
    args = [a for a in args if not a.startswith("--cut=")]
    cut = CUTS[name]
    if args[:1] == ["shots"]:
        for shot in args[1:] or cut["shots"]:
            record(shot, cut)
        return
    if args[:1] != ["render"]:
        for shot in cut["shots"]:
            if not (cut["dir"] / shot / "f.wav").exists():
                record(shot, cut)
    render(name, cut, float(args[1]) if args[:1] == ["render"] and len(args) > 1 else 0.0)


if __name__ == "__main__":
    main()
