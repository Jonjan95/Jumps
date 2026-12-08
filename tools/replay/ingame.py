"""The in-game replay dev addon, JumpsDuelReplay (python tools/replay/build.py --ingame).

It shows the simulator's duel story in JumpCounter's own duel window inside the
game, so the game draws it (its font, its tooltip border) for a recording.
JumpCounter's StyleBox and BACKDROP are copied from JumpCounter.lua here, at
build time, so the window can't drift from the real one.
Output: tools/replay/ingame/out/JumpsDuelReplay/ (not in git).
"""
import os
import shutil

import lupa.lua51 as l51

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
REPO = os.path.dirname(TOOLS)
WHO = "Brannoc Vell"      # whose screen: the challenger in the duel story


def read(p):
    with open(p, encoding="utf-8") as f:
        return f.read()


def lua_string(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def stylebox_source():
    src = read(os.path.join(REPO, "JumpCounter.lua")).replace("\r\n", "\n")
    start = src.index("local BACKDROP = {")
    tail = "    return f.title\nend\n"
    end = src.index(tail, start) + len(tail)
    return src[start:end].rstrip("\n")


def build(run_story):
    st = run_story("duel")
    # The simulator's class colours become {CLASS}: the addon puts in the game's own.
    sim = l51.LuaRuntime().eval("function(src) return loadstring(src)(nil) end")(read(os.path.join(TOOLS, "sim.lua")))
    # (Not white: the Priest colour is also the plain white of a level score.)
    colours = {"|cff" + v: "{" + k + "}" for k, v in sim.CLASS_COLORS.items() if v != "ffffff"}

    def tokens(text):
        for code, tok in colours.items():
            text = text.replace(code, tok)
        return text

    t0 = st["t0"]
    steps, notices, seen = [], [], set()
    for step in st["steps"]:
        sc = next(s for s in step["screens"] if s["label"] == WHO)
        root = next((f for f in sc["frames"] if f.get("name") == "JumpCounterDuelFrame"), None)
        row = [round(step["t"] - t0, 2), bool(root and root["shown"]), "", "", ""]
        if row[1]:
            kids = [f for f in sc["frames"] if f.get("parent") == root["id"] and f["kind"] == "FontString"]

            def pick(template):
                return next((f.get("text", "") for f in kids if f.get("template") == template and f.get("shown")), "")
            row[2:] = [tokens(pick("GameFontNormalSmall")), tokens(pick("GameFontHighlightLarge")),
                       tokens(pick("GameFontHighlightSmall"))]
        if not steps or steps[-1][1:] != row[1:]:
            steps.append(row)
        for at, text in sc["notices"]:
            if (at, text) not in seen:
                seen.add((at, text))
                notices.append([round(at - t0, 2), tokens(text)])

    out = os.path.join(HERE, "ingame", "out", "JumpsDuelReplay")
    os.makedirs(out, exist_ok=True)
    lines = ["-- Made by tools/replay/build.py --ingame from the simulator's duel story (" + WHO + "'s screen).",
             "JumpsDuelReplayData = {",
             f"    length = {steps[-1][0] + 4},",
             "    steps = {  -- time (s), shown, title, score, time line"]
    for r in steps:
        lines.append(f"        {{ {r[0]}, {str(r[1]).lower()}, {lua_string(r[2])}, {lua_string(r[3])}, {lua_string(r[4])} }},")
    lines += ["    },", "    notices = {  -- time (s), centre-screen message"]
    lines += [f"        {{ {n[0]}, {lua_string(n[1])} }}," for n in notices]
    lines += ["    },", "}", ""]
    with open(os.path.join(out, "Data.lua"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))
    code = read(os.path.join(HERE, "ingame", "template.lua")).replace("-- @@STYLEBOX@@", stylebox_source())
    with open(os.path.join(out, "JumpsDuelReplay.lua"), "w", encoding="utf-8", newline="\n") as f:
        f.write(code)
    shutil.copy(os.path.join(HERE, "ingame", "JumpsDuelReplay.toc"), out)
    print(f"in-game replay addon: {out} ({len(steps)} steps, {len(notices)} centre messages)")
    return out
