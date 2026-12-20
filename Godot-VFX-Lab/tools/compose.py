#!/usr/bin/env python3
"""Build VFX Lab proof sheets and H.264 clips from tools/capture.gd image sequences.

macOS, python3, Swift/AppKit, ffmpeg with libx264. No game project access.
Use --stills to iterate on chosen frames, --only 1 2 6 to rebuild a subset.
"""
import argparse
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

LAB = Path(__file__).resolve().parents[1]
DEFAULT_SOURCE = LAB.parent / "work/vfx_phase1/frames"
FPS = 30
# Zero-based 30 Hz timeline, matching the numbers in the JPEG filenames.
# Edit these two tables after viewing the first proof sheets.
PEAK = {1: 11, 2: 21, 3: 7, 4: 7, 5: 42, 6: 17, 7: 45, 8: 32, 9: 75, 10: 48}
STRIP = {
    1: [5, 8, 11, 14, 17],
    2: [9, 16, 21, 26, 36],
    3: [4, 6, 8, 10, 12],
    4: [4, 6, 8, 11, 15],
    5: [6, 22, 42, 66, 89],
    6: [3, 10, 16, 23, 30],
    7: [5, 25, 45, 84, 114],
    8: [9, 23, 29, 37, 56],
    9: [12, 46, 75, 112, 155],
    10: [6, 22, 48, 79, 114],
}
# D is the alternate camera on design B. Others replay from the main camera.
REPLAY = {1: 4, 2: 2, 3: 4, 4: 4, 6: 2}
ABC = (1, 2, 6)
DATA = {
    1: ("Axe Slash", "MELEE"),
    2: ("Heavy Ground Slam", "HEAVY ATTACK"),
    3: ("Hit Impact", "IMPACT"),
    4: ("Critical Hit", "CRITICAL"),
    5: ("Berserk Aura", "BUFF"),
    6: ("Monster Dissolve", "DEATH"),
    7: ("Poison Spore", "HAZARD"),
    8: ("Corrupted Roots", "BOSS ATTACK"),
    9: ("Dark Forest Atmosphere", "AMBIENCE"),
    10: ("Rare Loot Drop", "REWARD"),
}
ENCODE = [
    "-c:v", "libx264", "-preset", "veryfast", "-crf", "15", "-threads", "4",
    "-pix_fmt", "yuv420p", "-r", str(FPS), "-colorspace", "bt709",
    "-color_primaries", "bt709", "-color_trc", "bt709", "-movflags", "+faststart",
    "-movie_timescale", "30000", "-video_track_timescale", "30000",
]


def ffmpeg(*args):
    subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error",
                    "-filter_complex_threads", "2", "-y", *args], check=True)


def concatenate(tmp, clips, target):
    if len(clips) == 1:
        shutil.copyfile(clips[0], target)
        return
    # All segments use the same HD format and a constant 30 fps.
    listing = tmp / "cuts.txt"
    listing.write_text("".join(f"file '{p.name}'\n" for p in clips))
    ffmpeg("-f", "concat", "-safe", "1", "-i", listing, "-c", "copy",
           "-movie_timescale", "30000", "-video_track_timescale", "30000",
           "-movflags", "+faststart", target)


def encode(inputs, count, rate, artwork, dest):
    """Each input is one directory of numbered JPEGs. Change display time only."""
    args = []
    for d in inputs:
        args.extend(["-framerate", f"{FPS}/{rate}", "-start_number", "0",
                     "-i", d / "%04d.jpg"])
    triple = len(inputs) == 3
    if triple:
        args.extend(["-loop", "1", "-framerate", str(FPS)])
    args.extend(["-i", artwork])
    size = "616:348" if triple else "1920:1080"
    filters = [
        f"[{k}:v]scale={size}:in_range=full:out_range=limited:out_color_matrix=bt709:"
        f"flags=lanczos,setsar=1,format=yuv420p,fps={FPS}[v{k}]"
        for k in range(len(inputs))
    ]
    if triple:
        filters.append("[3:v]scale=1920:1080:out_color_matrix=bt709,format=yuv420p[page0]")
        for k in range(3):
            filters.append(f"[page{k}][v{k}]overlay={24 + 628*k}:316[page{k+1}]")
        dest_label = "page3"
    else:
        filters.append("[v0][1:v]overlay=0:0[out]")
        dest_label = "out"
    ffmpeg(*args, "-filter_complex", ";".join(filters), "-map", f"[{dest_label}]",
           "-frames:v", str(count*rate), *ENCODE, dest)


def render(args, tmp):
    whole = set(args.only) == DATA.keys()
    pages, jobs, files, reel = [], [], [], []
    all_peaks = []
    # Keep all intermediates and partially rendered files out of the preview folder.
    final = tmp / "deliver"
    final.mkdir()

    def output(name):
        files.append(final / name)
        return files[-1]

    def plate(kind, file, shots, speed=""):
        pages.append(dict(kind=kind, file=str(file), shots=shots, speed=speed))
        return file

    def job(key, inputs, count, factor, shots, label):
        kind = "comparison" if len(inputs) == 3 else "overlay"
        artwork = plate(kind, tmp / (key+".png"), shots, label)
        clip = tmp / (key+".mp4")
        jobs.append((inputs, count, factor, artwork, clip))
        return clip

    groups = []
    for i in sorted(set(args.only)):
        name, tag = DATA[i]
        num = f"{i:02}"
        base = f"{num}_{name.replace(' ', '_')}"
        variants = "ABC" if i in ABC else "B"
        if not args.stills and i in ABC and (args.source / f"{num}D/0000.jpg").is_file():
            variants += "D"
        dirs = {v: args.source / (num + v) for v in variants}
        count = len(list(dirs["B"].glob("[0-9][0-9][0-9][0-9].jpg")))
        if not count:
            raise SystemExit(f"No captures under {dirs['B']}")
        for path in dirs.values():
            frames = sorted(f.name for f in path.glob("[0-9][0-9][0-9][0-9].jpg"))
            if frames != [f"{j:04}.jpg" for j in range(count)]:
                raise SystemExit(f"Missing or unequal frames in {path}. Expected {count} from 0000.")

        def shot(frame, v="B"):
            n = min(max(0, frame), count-1)
            return dict(number=num, name=name, tag=tag, path=str(dirs[v]/f"{n:04}.jpg"),
                        time=f"{n/FPS:.3f} s")

        peak = shot(PEAK[i])
        # Optional equal-framing second pass for comparison pages.
        fixed = args.source / "uniform" / (num+"B") / f"{PEAK[i]:04d}.jpg"
        all_peaks.append(dict(peak,path=str(fixed)) if fixed.is_file() else peak)
        plate("detail", output(base+".png"), [peak])
        plate("strip", output(base+"_strip.png"), [shot(n) for n in STRIP[i]])
        if i in ABC:
            comparison = [shot(PEAK[i], v) for v in "ABC"]
            plate("comparison", output(num+"_ABC.png"), comparison, peak["time"])
        if args.stills:
            continue
        primary = job(num+"B", [dirs["B"]], count, 1, [peak], "1×    /    REAL TIME")
        single = [primary]
        reel.append(primary)
        if i in REPLAY:
            factor = REPLAY[i]
            slow_label = f"{1/factor:g}×    /    REPLAY"
            secondary = job(num+"slow", [dirs["B"]], count, factor, [peak], slow_label)
            single.append(secondary)
            if "D" in dirs:
                secondary = job(num+"D", [dirs["D"]], count, factor, [peak],
                                f"{1/factor:g}×    /    ALT. VIEW")
            reel.append(secondary)
        groups.append((single, output(base+".mp4")))
        if i in ABC:
            clips = [
                job(num+"abc"+str(f), [dirs[v] for v in "ABC"], count, f, comparison,
                    "1×    /    REAL TIME" if f == 1 else slow_label)
                for f in (1, factor)
            ]
            groups.append((clips, output(num+"_ABC.mp4")))

    if whole:
        plate("overview", output("VFX_Overview.png"), all_peaks)
        if not args.stills:
            plate("intro", tmp / "intro.png", [all_peaks[8]])
    print(f"Typesetting {len(pages)} pages from Godot captures …", flush=True)
    (tmp / "pages.json").write_text(json.dumps(pages, ensure_ascii=False))
    subprocess.run(["swiftc", LAB / "tools/Plates.swift", "-o", tmp / "plates"], check=True)
    subprocess.run([tmp / "plates", tmp / "pages.json"], check=True)
    for num, parameters in enumerate(jobs, 1):
        print(f"Encoding {num}/{len(jobs)}  {parameters[-1].name}", flush=True)
        encode(*parameters)
    for cuts, path in groups:
        concatenate(tmp, cuts, path)
    if whole and not args.stills:
        ffmpeg("-loop", "1", "-framerate", str(FPS), "-i", tmp / "intro.png",
               "-vf", "scale=1920:1080:out_color_matrix=bt709", "-frames:v", "48",
               *ENCODE, tmp / "intro.mp4")
        concatenate(tmp, [tmp/"intro.mp4", *reel], output("VFX_Reel.mp4"))
    args.output.mkdir(parents=True, exist_ok=True)
    for path in files:
        shutil.move(path, args.output / path.name)
    print(f"{len(files)} files written to {args.output}", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=DEFAULT_SOURCE)
    parser.add_argument("--output", type=Path, default=LAB / "previews")
    parser.add_argument("--only", type=int, nargs="+", choices=list(DATA), default=list(DATA))
    parser.add_argument("--stills", action="store_true", help="PNG only")
    args = parser.parse_args()
    args.source = args.source.expanduser().resolve()
    args.output = args.output.expanduser().resolve()
    with tempfile.TemporaryDirectory(prefix="duskkeep-plates-") as folder:
        render(args, Path(folder))


if __name__ == "__main__":
    main()
