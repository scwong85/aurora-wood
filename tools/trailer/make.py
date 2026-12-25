#!/usr/bin/env python3
"""Films and cuts the trailer: tools/trailer/make.py OUT_DIR [--size 1280x720] [--jobs 3] [shot ...]

Every shot is filmed by its own run of the game (director.gd) and kept in OUT_DIR, so one shot can be filmed again without
the others. The cut follows the beat of the music; shots.json says how many beats each shot lasts.
Needs ffmpeg, xvfb-run and Godot (GODOT=... or `godot`). A size that is taller than wide makes the vertical version."""
import argparse, json, os, re, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
MUSIC = ROOT / "assets/audio/music"
SONG_FROM = 4 * 60 / 175  # one bar in, so that the last cut meets the end of a phrase
TAIL = 0.35

def timeline(plan):
    beat = 60 / plan["bpm"]
    drop, now, rows = plan["drop"], 0.0, []
    for i, shot in enumerate(plan["shots"]):
        length = shot["beats"] * beat if shot["beats"] else (drop if i == 0 else plan["length"] - now)
        first, last = round(now * 60), round((now + length) * 60)
        rows.append({"shot": shot, "start": first / 60, "frames": last - first, "length": (last - first) / 60})
        now += length
    return rows

def run(command, **more):
    done = subprocess.run([str(c) for c in command], capture_output=True, text=True, **more)
    if done.returncode:
        sys.exit(f"{command[0]} failed:\n{done.stderr[-3000:]}")
    return done

def stage(out, size):
    """The movie writer films in the window size of the project, so the game runs from a folder of links with another project file."""
    place = out / f"stage_{size}"
    shutil.rmtree(place, ignore_errors=True)
    place.mkdir(parents=True)
    for item in ROOT.iterdir():
        if item.name not in ("project.godot", ".git"):
            (place / item.name).symlink_to(item)
    text = (ROOT / "project.godot").read_text()
    for name, value in zip(("width", "height"), size.split("x")):
        text, times = re.subn(rf"(window/size/viewport_{name}=)\d+", rf"\g<1>{value}", text)
        assert times == 1
    (place / "project.godot").write_text(text)
    return place

def film(row, plan, out, place, size, quality):
    name = row["shot"]["id"]
    raw = out / f"raw_{name}"
    shutil.rmtree(raw, ignore_errors=True)
    raw.mkdir(parents=True)
    order = json.dumps({**row, "captions": plan["captions"], "size": size.split("x")})
    done = subprocess.run(["xvfb-run", "-a", "-s", f"-screen 0 {size}x24", os.environ.get("GODOT", "godot"), "--path", str(place), "--rendering-driver", "opengl3",
        "--resolution", size, "--fixed-fps", "60", "--write-movie", str(raw / "f.png"), "res://tools/trailer/director.tscn", "--", order],
        capture_output=True, text=True, timeout=1500)
    text = done.stdout + done.stderr
    for problem in re.findall(r"(?:SCRIPT ERROR|Parse Error).*(?:\n.*){0,3}", text)[:4]:
        print(f"[{name}] {problem}", flush=True)
    found = re.search(r"ACTION (\d+)", text)
    if not found:
        sys.exit(f"{name}: no ACTION\n{text[-1500:]}")
    first = int(found.group(1))
    run(["ffmpeg", "-v", "error", "-y", "-framerate", "60", "-start_number", first, "-i", raw / "f%08d.png", "-frames:v", row["frames"],
        "-c:v", "libx264", "-preset", "veryfast", "-crf", quality, "-pix_fmt", "yuv420p", out / f"{name}.mp4"])
    run(["ffmpeg", "-v", "error", "-y", "-ss", first / 60, "-t", row["length"] + TAIL, "-i", raw / "f.wav", "-af",
        f"apad=whole_dur={row['length'] + TAIL},afade=t=out:st={row['length']}:d={TAIL}", out / f"{name}.wav"])
    shutil.rmtree(raw)
    print(f"filmed {name}", flush=True)

def cut(rows, plan, out, target, quality):
    (out / "list.txt").write_text("".join(f"file '{row['shot']['id']}.mp4'\n" for row in rows))
    inputs, parts, names = ["-f", "concat", "-safe", "0", "-i", out / "list.txt"], [], []
    for i, row in enumerate(rows):
        inputs += ["-i", out / f"{row['shot']['id']}.wav"]
        ms = round(row["start"] * 1000)
        parts.append(f"[{i + 1}:a]aresample=48000,volume=0.6,adelay={ms}|{ms}[s{i}]")
        names.append(f"[s{i}]")
    n, drop = len(rows) + 1, plan["drop"]
    home = rows[-1]["start"]
    inputs += ["-i", MUSIC / "title.ogg", "-i", MUSIC / "dreamer.ogg", "-i", MUSIC / "title.ogg"]
    parts += [f"[{n}:a]aresample=48000,atrim=0:3.6,afade=t=in:d=0.3,afade=t=out:st=3.15:d=0.45,volume=0.75[m0]",
        f"[{n + 1}:a]aresample=48000,atrim={SONG_FROM}:{SONG_FROM + home - drop + 0.5},asetpts=PTS-STARTPTS,afade=t=out:st={home - drop}:d=0.5,volume=0.85,adelay={round(drop * 1000)}|{round(drop * 1000)}[m1]",
        f"[{n + 2}:a]aresample=48000,atrim=0:{plan['length'] - home},afade=t=in:d=0.4,afade=t=out:st={plan['length'] - home - 1.2}:d=1.2,volume=0.8,adelay={round(home * 1000)}|{round(home * 1000)}[m2]"]
    mix = "".join(names) + "[m0][m1][m2]" + f"amix=inputs={len(names) + 3}:normalize=0,alimiter=limit=0.89:level=0,atrim=0:{plan['length']}[a]"
    run(["ffmpeg", "-v", "error", "-y", *inputs, "-filter_complex", ";".join(parts + [mix]), "-map", "0:v", "-map", "[a]", "-vf",
        f"fade=t=in:d=0.5,fade=t=out:st={plan['length'] - 0.5}:d=0.5", "-c:v", "libx264", "-preset", "slow", "-crf", quality, "-pix_fmt", "yuv420p",
        "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", target])

def main():
    options = argparse.ArgumentParser()
    options.add_argument("out", type=Path)
    options.add_argument("--size", default="1280x720")
    options.add_argument("--jobs", type=int, default=3)
    options.add_argument("--quality", type=int, default=20)
    options.add_argument("shots", nargs="*")
    args = options.parse_args()
    plan = json.loads((HERE / "shots.json").read_text())
    rows = timeline(plan)
    args.out.mkdir(parents=True, exist_ok=True)
    wanted = [row for row in rows if (row["shot"]["id"] in args.shots if args.shots else True)]
    place = stage(args.out.resolve(), args.size)
    with ThreadPoolExecutor(args.jobs) as pool:
        list(pool.map(lambda row: film(row, plan, args.out.resolve(), place, args.size, 12), wanted))
    shutil.rmtree(place)
    if all((args.out / f"{row['shot']['id']}.mp4").exists() for row in rows):
        cut(rows, plan, args.out, args.out / f"AuroraWood-trailer-{args.size}.mp4", args.quality)
        print("cut", args.out / f"AuroraWood-trailer-{args.size}.mp4")

main()
