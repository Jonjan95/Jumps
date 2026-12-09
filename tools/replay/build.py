"""Builds the simulator replay pictures (docs/specs/sim-replay.md).

Runs each story in tools/replay/stories/ in the simulator (the real
JumpCounter.lua, Sim.record on), writes a standalone player page with the
snapshots, and captures PNG stills plus an animated GIF and WebP through
headless Edge. Usage, from the repo root or tools/:  python tools/replay/build.py
Output: docs/media/replay/
"""
import base64, json, os, re, shutil, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
REPO = os.path.dirname(TOOLS)
OUT = os.path.join(REPO, "docs", "media", "replay")
sys.path.insert(0, os.path.join(TOOLS, "pylib"))
import lupa.lua51 as l51          # noqa: E402
from PIL import Image              # noqa: E402

EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
# id, stills, animations ("gif", "webp"). A still is (file name, when): seconds from the first
# step (negative: from the end), or (text, seconds) = that long after the text
# first shows on any screen (window, chat or centre-screen message).
STORIES = [
    ("duel", [("duel-handshake", ("DG:", 0.4)), ("duel-live", 28), ("duel-close", 39.5),
              ("duel-result", ("Good fight!", 0.5))], ("gif", "webp")),
    ("tie", [("tie-level", ("22  -  22", 0.25)), ("tie-result", ("you got there first", 0.5))], ("webp",)),
    ("watchers", [("watchers-live", 26), ("watchers-result", ("beat Tarvik Moss", 0.5))], ("webp",)),
    ("crowd", [("crowd", 16)], ("webp",)),
    ("rank", [("rank-up", ("Duel rank up", 0.5))], ("webp",)),
]
SPEED = 3          # replay speed of the animations
STILL_SCALE = 2    # stills: 2 pixels per UI unit
ANIM_SCALE = 1.25  # animations: smaller files


def read(p):
    with open(p, encoding="utf-8") as f:
        return f.read()


def run_story(sid):
    rt = l51.LuaRuntime()
    load = rt.eval("function(src, name) local f, e = loadstring(src, name) if not f then error(e) end return f end")
    sim = load(read(os.path.join(TOOLS, "sim.lua")), "=sim.lua")(read(os.path.join(REPO, "JumpCounter.lua")))
    sim.record = True
    replay = load(read(os.path.join(HERE, "replay.lua")), "=replay.lua")(sim)
    data = json.loads(load(read(os.path.join(HERE, "stories", sid + ".lua")), "=" + sid + ".lua")(sim, replay))
    errors = data.get("errors") or []
    if isinstance(errors, dict):
        errors = list(errors.values())
    if errors:
        raise SystemExit(f"story {sid}: errors in the simulator:\n  " + "\n  ".join(errors))
    if not data["steps"]:
        raise SystemExit(f"story {sid}: no steps")
    return data


def data_uri(path, mime):
    with open(path, "rb") as f:
        return f"data:{mime};base64," + base64.b64encode(f.read()).decode()


def standalone(stories):
    media = {n[:-4]: data_uri(os.path.join(HERE, "media", n), "image/png")
             for n in sorted(os.listdir(os.path.join(HERE, "media"))) if n.endswith(".png")}
    rt = l51.LuaRuntime()
    sim = rt.eval("function(src) return loadstring(src)(nil) end")(read(os.path.join(TOOLS, "sim.lua")))
    colors = {k: v for k, v in sim.CLASS_COLORS.items()}
    # Most frames don't change from one step to the next: keep each distinct
    # frame once (data.pool) and let steps list their indexes.
    pool, index = [], {}
    def ref(obj):
        key = json.dumps(obj, sort_keys=True, separators=(",", ":"))
        if key not in index:
            index[key] = len(pool)
            pool.append(obj)
        return index[key]
    packed = []
    for st in stories:
        st = dict(st)
        st["steps"] = [dict(step, screens=[dict(sc, frames=[ref(f) for f in sc["frames"]]) for sc in step["screens"]])
                       for step in st["steps"]]
        packed.append(st)
    data = {"stories": packed, "pool": pool, "classColors": colors, "media": media}
    page = read(os.path.join(HERE, "player.html"))
    page = page.replace('<script src="replay-data.js"></script>',
                        "<script>window.REPLAY = " + json.dumps(data, separators=(",", ":")) + ";</script>")
    return page


def step_text(step):
    out = []
    for sc in step["screens"]:
        out += [f.get("text", "") for f in sc["frames"] if f.get("shown")]
        out += [c[1] for c in sc["chat"]] + [n[1] for n in sc["notices"]]
    out += [m[4] for m in step.get("messages", [])]
    return re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", chr(10).join(out))


def nearest(steps, at, t0=None):
    t0, t1 = (steps[0]["t"] if t0 is None else t0), steps[-1]["t"]
    if isinstance(at, tuple):
        text, after = at
        first = next((s["t"] for s in steps if text in step_text(s)), None)
        if first is None:
            raise SystemExit(f"no step shows {text!r}")
        want = first + after
    else:
        want = t1 + 1 + at if at < 0 else t0 + at
    return min(range(len(steps)), key=lambda i: abs(steps[i]["t"] - want))


def capture(page_path, shots, scale, extra=""):
    job = {"page": "file:///" + page_path.replace("\\", "/") + f"?capture=1&scale={scale}{extra}",
           "browser": EDGE, "shots": shots}
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False) as f:
        json.dump(job, f)
    try:
        r = subprocess.run(["node", os.path.join(HERE, "capture.mjs"), f.name], capture_output=True, text=True)
    finally:
        os.unlink(f.name)
    if r.returncode != 0:
        raise SystemExit("capture failed:\n" + r.stdout + r.stderr)
    return r.stdout


def main():
    global STORIES
    if "--ingame" in sys.argv:     # the in-game replay dev addon (ingame.py)
        sys.path.insert(0, HERE)
        import ingame
        ingame.build(run_story)
        return
    if "--overlay" in sys.argv:    # the duel with a window recorded in game (overlay.py)
        sys.path.insert(0, HERE)
        import overlay
        overlay.build(run_story, standalone, capture, OUT, ANIM_SCALE, sys.argv[sys.argv.index("--overlay") + 1])
        return
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if args:                       # only some stories: build.py duel tie
        STORIES = [s for s in STORIES if s[0] in args]
    if "--stills" in sys.argv:     # no animations (quicker)
        STORIES = [(a, b, ()) for a, b, _ in STORIES]
    os.makedirs(OUT, exist_ok=True)
    stories = []
    for sid, _, _ in STORIES:
        print("running", sid)
        stories.append(run_story(sid))
    page = standalone(stories)
    page_path = os.path.join(OUT, "player.html" if not args else "player-partial.html")
    with open(page_path, "w", encoding="utf-8", newline="\n") as f:
        f.write(page)

    shots = []
    for (sid, stills, _), st in zip(STORIES, stories):
        for name, at in stills:
            shots.append({"story": sid, "i": nearest(st["steps"], at, st.get("t0")), "out": os.path.join(OUT, name + ".png")})
    log = capture(page_path, shots, STILL_SCALE)

    tmp = tempfile.mkdtemp(prefix="jumps-frames-")
    try:
        for (sid, _, animate), st in zip(STORIES, stories):
            if not animate:
                continue
            steps = st["steps"]
            frames = [{"story": sid, "i": i, "out": os.path.join(tmp, f"{sid}-{i:04d}.png")} for i in range(len(steps))]
            log += capture(page_path, frames, ANIM_SCALE)
            images = [Image.open(fr["out"]).convert("RGB") for fr in frames]
            durations = []
            for i in range(len(steps)):
                dt = (steps[i + 1]["t"] - steps[i]["t"]) if i + 1 < len(steps) else 3.0 * SPEED
                if i == 0:
                    dt = 1.5 * SPEED
                durations.append(max(20, round(dt * 1000 / SPEED)))
            # Drop frames identical to the one before (holds), adding their time.
            keep_i, keep_d = [], []
            for img, d in zip(images, durations):
                if keep_i and img.tobytes() == keep_i[-1].tobytes():
                    keep_d[-1] += d
                else:
                    keep_i.append(img); keep_d.append(d)
            if "gif" in animate:
                # One palette for the whole GIF, from frames across it, so
                # white stays white and class colours keep their hue.
                sample = keep_i[::max(1, len(keep_i) // 8)]
                sheet = Image.new("RGB", (sample[0].width, sample[0].height * len(sample)))
                for k, im in enumerate(sample):
                    sheet.paste(im, (0, k * im.height))
                palette = sheet.quantize(colors=256, method=Image.Quantize.FASTOCTREE)
                pal = [im.quantize(palette=palette, dither=Image.Dither.NONE) for im in keep_i]
                pal[0].save(os.path.join(OUT, sid + ".gif"), save_all=True, append_images=pal[1:], duration=keep_d,
                            loop=0, optimize=True, disposal=1)
            if "webp" in animate:
                keep_i[0].save(os.path.join(OUT, sid + ".webp"), save_all=True, append_images=keep_i[1:], duration=keep_d,
                               loop=0, lossless=True, quality=100, method=4)
            print(f"{sid}: {len(keep_i)} frames")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    for line in sorted(set(l for l in log.splitlines() if l.startswith("page "))):
        print(line)
    print("done:", OUT)


if __name__ == "__main__":
    main()
