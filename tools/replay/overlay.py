"""The duel story in the simulator-replay view, with the windows recorded in game.

Every client's duel window and on-screen counter are taken from a recording
of the JumpsDuelReplay dev addon (build.py --ingame), which plays the same
simulated duel in the game client, in JumpCounter's own windows, on a black
panel. The rest (card frames, chat lines, message arcs and log) is the
simulator view as before. Writes duel-real.gif, duel-real.mp4 and duel-real.png.

Usage: python tools/replay/build.py --overlay <recording.mp4>
The recording: /jdr (speed 3), the snip around the black panel.
"""
import json
import os
import shutil
import subprocess
import tempfile

from PIL import Image, ImageDraw

REC_SPEED = 3        # /jdr plays the duel at 3x
APPEAR = 0.5         # story time when the duel windows first show
SPEED = 3            # these animations, like the other replays
FPS = 30
GIF_FPS = 8
START, END = 3.0, None          # story times for the MP4 (END None: to the last step)
GIF_START, GIF_END = 14.0, 48.5  # the GIF: shorter, to stay about 1 MB
HOLD_START, HOLD_END = 1.0, 2.5
STILL_AT = 31.0
CORNER = 4           # the windows' rounded corners, in recording pixels
BLACK = 12           # brightness below which a pixel counts as the black panel


def ffmpeg(*args):
    r = subprocess.run(["ffmpeg", "-v", "error", "-y", *args], capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit("ffmpeg failed:\n" + r.stderr)


def runs(values, min_len, gap):
    """Runs of True in a list, merging gaps up to `gap`; only runs of min_len or more."""
    out, start, last = [], None, None
    for i, v in enumerate(values):
        if v:
            if start is None:
                start = i
            elif i - last > gap + 1:
                out.append((start, last + 1))
                start = i
            last = i
    if start is not None:
        out.append((start, last + 1))
    return [r for r in out if r[1] - r[0] >= min_len]


def find_windows(img):
    """The windows on the black panel: [(client 0 duel, client 0 counter), (client 1 ...)] as boxes."""
    g = img.convert("L")
    w, h = g.size
    px = g.load()
    dark = [[px[x, y] < BLACK for x in range(w)] for y in range(h)]
    # The panel: the longest stretch of rows (and of columns) with black in them.
    rows = runs([sum(r) >= 15 for r in dark], 40, 0)
    cols = runs([sum(dark[y][x] for y in range(h)) >= 15 for x in range(w)], 40, 0)
    (py0, py1), (px0, px1) = max(rows, key=lambda r: r[1] - r[0]), max(cols, key=lambda r: r[1] - r[0])
    py0, py1, px0, px1 = py0 + 2, py1 - 2, px0 + 2, px1 - 2
    lit = lambda x, y: not dark[y][x]
    colruns = runs([sum(lit(x, y) for y in range(py0, py1)) > 3 for x in range(px0, px1)], 60, 6)
    found = []
    for a, b in colruns:
        rowruns = runs([sum(lit(x, y) for x in range(px0 + a, px0 + b)) > 3 for y in range(py0, py1)], 30, 4)
        boxes = []
        for c, d in rowruns:
            xs = [x for x in range(px0 + a, px0 + b) if any(lit(x, y) for y in range(py0 + c, py0 + d))]
            boxes.append((xs[0], py0 + c, xs[-1] + 1, py0 + d))
        found.append(boxes)
    if len(found) != 2 or any(len(b) != 2 for b in found):
        raise SystemExit(f"expected 2 columns of 2 windows on the black panel, found {[len(b) for b in found]}")
    return found


def build(run_story, standalone, capture, out, scale, video):
    st = run_story("duel")
    steps = st["steps"]
    t0 = st.get("t0", steps[0]["t"])
    rel = [s["t"] - t0 for s in steps]
    tmp = tempfile.mkdtemp(prefix="jumps-overlay-")
    try:
        page_path = os.path.join(tmp, "player.html")
        with open(page_path, "w", encoding="utf-8", newline="\n") as f:
            f.write(standalone([st]))
        shots = [{"story": "duel", "i": i, "out": os.path.join(tmp, f"s{i:04d}.png")} for i in range(len(steps))]
        log = capture(page_path, shots, scale, "&real=all")
        bgs = [Image.open(s["out"]).convert("RGB") for s in shots]
        slots = []
        for s in shots:
            p = s["out"] + ".json"
            slots.append(json.load(open(p)) if os.path.exists(p) else {})

        ffmpeg("-i", video, "-an", "-vf", f"fps={FPS}", os.path.join(tmp, "v%05d.png"))
        rec = sorted(n for n in os.listdir(tmp) if n.startswith("v"))
        load = lambda n: Image.open(os.path.join(tmp, rec[n])).convert("RGB")
        windows = find_windows(load(len(rec) // 2))          # mid-duel: all four show
        print("windows found:", windows)
        # Sync: the first duel window that opens or closes inside the clip, matched
        # with when it opens or closes in the story. `appear` is then the frame
        # where story time APPEAR falls (it may lie outside the clip).
        # Opening (black panel -> window) is preferred: before /jdr the clip may
        # show the game world, which a "closing" test would mistake for a window.
        appear = None
        level = {}
        for c in range(len(windows)):
            x0, y0, x1, y1 = windows[c][0]
            level[c] = [sum(load(n).crop((x0, y0, x1, y1)).convert("L").getdata()) / ((x1 - x0) * (y1 - y0))
                        for n in range(len(rec))]
        for opening in (True, False):
            for c in range(len(windows)):
                lv = level[c]
                if opening:
                    n = next((n for n in range(1, len(rec)) if lv[n - 1] < BLACK and lv[n] > BLACK * 2), None)
                else:
                    n = next((n for n in range(len(rec) - 1, 0, -1) if lv[n - 1] > BLACK * 2 and lv[n] < BLACK), None)
                if n is None:
                    continue
                shown = [f"{c}-duel" in s for s in slots]
                if opening:
                    k = next(k for k in range(len(rel)) if shown[k])
                else:
                    k = max(k for k in range(1, len(rel)) if shown[k - 1] and not shown[k])
                appear = n - round((rel[k] - APPEAR) / REC_SPEED * FPS)
                print(f"synced on client {c + 1}'s duel window {'opening' if opening else 'closing'} "
                      f"at {n / FPS:.2f} s in the clip (story {rel[k]} s)")
                break
            if appear is not None:
                break
        if appear is None:
            raise SystemExit("no duel window opens or closes in the clip: nothing to sync on")
        # The story times the clip covers.
        first = APPEAR + (0 - appear) / FPS * REC_SPEED
        last = APPEAR + (len(rec) - 1 - appear) / FPS * REC_SPEED
        print(f"the clip covers story time {first:.1f} to {last:.1f} s")

        masks = {}

        def mask(w, h):
            if (w, h) not in masks:
                big = Image.new("L", (w * 4, h * 4), 0)
                ImageDraw.Draw(big).rounded_rectangle((0, 0, w * 4 - 1, h * 4 - 1), radius=CORNER * 4, fill=255)
                masks[w, h] = big.resize((w, h), Image.LANCZOS)
            return masks[w, h]

        def frame_at(story_t, hold=False):
            i = max([k for k in range(len(rel)) if rel[k] <= story_t + 1e-6] or [0])
            img = bgs[i].copy()
            if hold:    # one recording frame per story step (the middle one): the GIF stays small
                story_t = (rel[i] + (rel[i + 1] if i + 1 < len(rel) else rel[i] + 1)) / 2
            n = min(len(rec) - 1, max(0, appear + round((story_t - APPEAR) / REC_SPEED * FPS)))
            src = None
            for key, (sx, sy, sw, sh) in slots[i].items():
                client, kind = key.split("-")
                box = windows[int(client)][0 if kind == "duel" else 1]
                src = src or load(n)
                win = src.crop(box)
                if win.width > sw * 1.05:          # a bigger UI scale than the picture's: fit the slot
                    win = win.resize((round(sw), round(win.height * sw / win.width)), Image.LANCZOS)
                img.paste(win, (round(sx + (sw - win.width) / 2), round(sy + (sh - win.height) / 2)), mask(*win.size))
            return img

        def sequence(prefix, a, b, fps, hold=False):
            count = int((b - a) * fps / SPEED) + 1
            for k in range(count):
                frame_at(a + k * SPEED / fps, hold).save(os.path.join(tmp, f"{prefix}{k:05d}.png"))

        a, b = max(START, first + 0.2), min(END or rel[-1], last)
        sequence("o", a, b, FPS)
        sequence("g", max(GIF_START, a), min(GIF_END, b), GIF_FPS, hold=True)
        frame_at(min(max(STILL_AT, a), b)).save(os.path.join(out, "duel-real.png"), optimize=True)

        pad = f"tpad=start_mode=clone:start_duration={HOLD_START}:stop_mode=clone:stop_duration={HOLD_END}"
        ffmpeg("-framerate", str(FPS), "-i", os.path.join(tmp, "o%05d.png"), "-vf", f"{pad},pad=ceil(iw/2)*2:ceil(ih/2)*2",
               "-c:v", "libx264", "-crf", "18", "-preset", "slow", "-pix_fmt", "yuv420p", "-movflags", "+faststart",
               os.path.join(out, "duel-real.mp4"))
        ffmpeg("-framerate", str(GIF_FPS), "-i", os.path.join(tmp, "g%05d.png"),
               "-vf", f"{pad},split[a][b];[a]palettegen=max_colors=64:stats_mode=diff[p];"
               "[b][p]paletteuse=dither=none:diff_mode=rectangle", "-loop", "0", os.path.join(out, "duel-real.gif"))
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    for line in sorted(set(l for l in log.splitlines() if l.startswith("page "))):
        print(line)
    for n in ("duel-real.gif", "duel-real.mp4", "duel-real.png"):
        print(n, os.path.getsize(os.path.join(out, n)))
