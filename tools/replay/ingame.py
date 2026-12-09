"""The in-game replay dev addon, JumpsDuelReplay (python tools/replay/build.py --ingame).

It plays the simulator's duel story inside the game, in JumpCounter's own
windows, so the game draws them (its font, its tooltip border) for a
recording: both players' duel windows and both on-screen counters, on a plain
black panel, laid out like the two client cards of the replay pictures.
JumpCounter's BACKDROP, StyleBox and CreateCounterFrame are copied from
JumpCounter.lua at build time, so the windows can't drift from the real ones.
Output: tools/replay/ingame/out/JumpsDuelReplay/ (not in git).
"""
import os
import shutil

import lupa.lua51 as l51

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.dirname(HERE)
REPO = os.path.dirname(TOOLS)
ROOTS = ("JumpCounterDuelFrame", "JumpCounterFrame")   # per client, in this order


def read(p):
    with open(p, encoding="utf-8") as f:
        return f.read()


def lua_string(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def cut(src, start_text, end_text):
    start = src.index(start_text)
    end = src.index(end_text, start) + len(end_text)
    return src[start:end].rstrip("\n")


def addon_source():
    src = read(os.path.join(REPO, "JumpCounter.lua")).replace("\r\n", "\n")
    stylebox = cut(src, "local BACKDROP = {", "    return f.title\nend\n")
    counter = cut(src, "local function CreateCounterFrame()", "    UpdateCounter()\nend\n")
    assert counter.count('"JumpCounterFrame"') == 1
    counter = counter.replace('"JumpCounterFrame"', "name")
    return stylebox, counter


def lua_window(w):
    shown, texts, bars = w
    fs = ", ".join(f"{{ {str(s).lower()}, {lua_string(t)} }}" for s, t in texts)
    bs = ", ".join(f"{{ {a}, {b}, {v} }}" for a, b, v in bars)
    return f"{{ {str(shown).lower()}, {{ {fs} }}, {{ {bs} }} }}"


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

    def window(sc, name):
        root = next((f for f in sc["frames"] if f.get("name") == name), None)
        if not root or not root["shown"]:
            return (False, [], [])
        kids = sorted((f for f in sc["frames"] if f.get("parent") == root["id"]), key=lambda f: f["id"])
        texts = [(bool(f.get("shown")), tokens(f.get("text", ""))) for f in kids if f["kind"] == "FontString"]
        bars = [(*(f.get("MinMaxValues") or [0, 1]), f.get("value") or 0) for f in kids if f["kind"] == "StatusBar"]
        return (True, texts, bars)

    t0 = st["t0"]
    clients = [sc["label"] for sc in st["steps"][0]["screens"]]
    steps = []
    for step in st["steps"]:
        wins = [window(sc, name) for sc in step["screens"] for name in ROOTS]
        if not steps or steps[-1][1] != wins:
            steps.append((round(step["t"] - t0, 2), wins))

    out = os.path.join(HERE, "ingame", "out", "JumpsDuelReplay")
    os.makedirs(out, exist_ok=True)
    lines = ["-- Made by tools/replay/build.py --ingame from the simulator's duel story.",
             "JumpsDuelReplayData = {",
             "    clients = { " + ", ".join(lua_string(c) for c in clients) + " },",
             f"    length = {steps[-1][0] + 2},",
             "    -- time (s), then per client its duel window and its counter window:",
             "    -- { shown, { {shown, text} per text, in the order the addon makes them }, { {min, max, value} per bar } }",
             "    steps = {"]
    for t, wins in steps:
        lines.append(f"        {{ {t},")
        lines += [f"            {lua_window(w)}," for w in wins]
        lines.append("        },")
    lines += ["    },", "}", ""]
    with open(os.path.join(out, "Data.lua"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))
    stylebox, counter = addon_source()
    code = read(os.path.join(HERE, "ingame", "template.lua"))
    code = code.replace("-- @@STYLEBOX@@", stylebox).replace("    -- @@COUNTER@@", "    " + counter.replace("\n", "\n    "))
    with open(os.path.join(out, "JumpsDuelReplay.lua"), "w", encoding="utf-8", newline="\n") as f:
        f.write(code)
    shutil.copy(os.path.join(HERE, "ingame", "JumpsDuelReplay.toc"), out)
    print(f"in-game replay addon: {out} ({len(steps)} steps, {len(clients)} clients)")
    return out
