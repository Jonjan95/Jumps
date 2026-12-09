# Simulator replay: pictures of the addon from the test simulator

Status: Done (2026-12-07), waiting for Jonathan's look
Plan reference: none (no docs/PLAN.md). Asked for as pictures for the portfolio case study.

## Revision 2: a test-harness view

Jonathan compared the first pictures with his in-game screenshots: close, but they read as "made up", because the
game's look is Blizzard art the pictures can't use. His real screenshots now carry the game's look; the replay
shows what only the simulator can: several clients running the real addon, the addon messages between them
(invite, accept, go, progress, final score, scores and relays) as arcs and a log, and the addon's windows drawn as a
diagram of their frames with their real texts and numbers. `Sim.record` also logs every addon message
(`Sim.messages`: time, sender, channel, message, who got it, or dropped by the message limit).

## Goal

Run duel scenarios in the existing multi-client simulator and get pictures of what the addon really shows on
each player's screen: PNG stills and a short animated replay, labelled "simulator replay" on the site. The real
`JumpCounter.lua` produces every text, number and colour; nothing is drawn by hand.

## Scope

**In scope**
- An opt-in **record mode** in `tools/sim.lua` that remembers the layout calls the addon makes on its frames.
- A **snapshot dump**: the addon's own frames (texts, values, sizes, anchors, colours, textures) plus the chat
  lines and centre-screen notices it printed, per client, per step, written as JSON.
- **Replay scripts** for five stories (below), each a timeline of snapshots.
- An **HTML renderer/player** that draws the snapshots as the addon's windows.
- **Capture**: PNG stills and an animated GIF (plus animated WebP, smaller) through headless Edge + Pillow,
  and the HTML player itself as a standalone file.
- One **check scenario** so `tools/check.sh` proves the tooling works and record mode changes nothing.

**Out of scope** (later or never)
- The main Jumps window (leaderboard, challenges, settings). Its frame is Blizzard's `ButtonFrameTemplate`
  and most of its look is Blizzard art. Possible later with our own stand-in chrome.
- Any game world, Blizzard chat frame or Blizzard UI art. Backgrounds are plain.
- WebM/MP4 (no ffmpeg on this PC). GIF, WebP and the HTML player cover it.
- Any change to `JumpCounter.lua`, the `.toc` or a release.

## The stories

Duels are always one against one in the addon, so "3-player" and "crowd" are about who sees what, not 3-way duels.

| # | Story | What the picture shows |
| --- | --- | --- |
| R1 | **Jump duel** (headline) | Two players' screens side by side: "Jump duel vs <name>", "Starts in 3...", the scores climbing with green/red lead colours and the clock, then "You won!" / the loss, plus the result line in chat. |
| R2 | **Tie** | Ends 20 - 20; the winner is whoever got there first ("you got there first"). |
| R3 | **Three players** | Two duel; a third player who isn't in it gets "Jump duel: A beat B, 24 - 19" in chat. |
| R4 | **Crowd** | 11 players, the game's message limit on, several duels in a row: a grid of duel windows showing each side's score staying in step. |
| R5 | **Rank change** | A win that crosses a duel rank: the result, then "Duel rank up: <rank>!" in the centre of the screen. |

Each story also shows the on-screen counter (jump total, level, tier star, XP bar) above the duel window.

## Design

| File | New or changed | Purpose |
| --- | --- | --- |
| `tools/sim.lua` | Changed | `Sim.record = true` (off by default): frames remember `SetPoint`, `SetAllPoints`, `ClearAllPoints`, `SetSize/Width/Height`, `SetColorTexture`, `SetTexture`, `SetVertexColor`, `SetTextColor`, `SetStatusBarColor`, `SetMinMaxValues`, `SetBackdrop*Color`, `SetAlpha`, the font template, and their parent. Real class colours in record mode only. With `Sim.record` off, behaviour is exactly as now. |
| `tools/replay/replay.lua` | New | `R.Snap()`: walks the addon's named frames (`JumpCounterFrame`, `JumpCounterDuelFrame`) and their children, plus the chat lines and centre-screen notices, into plain tables; writes JSON. Also the story helpers (players, history, jumping). |
| `tools/replay/stories/*.lua` | New | `duel`, `tie`, `watchers`, `crowd`, `rank` (R1-R5): sets up clients with made-up names, plays the duel through the sim, snapshots every 0.25 s of sim time. |
| `tools/replay/build.py` | New | Runs the stories through lupa (like `runsim.py`), writes the standalone player (snapshots, font and images inlined), captures stills and frames, and assembles GIF/WebP with Pillow. |
| `tools/replay/capture.mjs` | New | Drives headless Edge over the DevTools protocol (Node's own WebSocket, nothing to install) to screenshot each step. |
| `tools/replay/player.html` | New | The test-harness view (revision 2): a card per client with its windows drawn as a diagram of their frames (WoW anchors resolved into boxes; real texts, colours, bars, sizes), arcs for the messages between clients, and the message log. Play/pause/scrub; `?capture=1` for captures. |
| `tools/replay/media/` | New | The addon's own `Media\*.tga` converted to PNG for the page (tier stars, icon). |
| `tools/scenario_replay.lua` + `check.sh` | New / changed | Runs R1 twice, record on and off, and checks the results match; checks the snapshot has the duel window with the right score. |
| `docs/media/replay/` | New | The finished pictures (stills, GIF, WebP, standalone player). `docs\` is already left out of the zip. |
| `CLAUDE.md` | Changed | Check count 50 -> 51 lines; a line on how to rebuild the pictures. |

### Staying faithful
- Every text, number and colour comes from the addon's own `SetText` / `SetColorTexture` / `SetTextColor` calls in
  the sim. Sizes and anchors are the addon's own (duel window 250 x 70, counter 180 x 78), drawn at 3x for sharpness.
- **Blizzard art is replaced, not copied.** The addon's windows use the game's tooltip border, the status bar
  texture and a few icons inside text (crown, faction banner, ready check). The renderer draws the border as a
  thin gold-bronze line in the addon's own border colour, the bar as a flat colour in the addon's bar colour,
  and leaves the Blizzard icons out. Only `Media\` images appear as images.
- **Font:** the game font (Friz Quadrata) is Blizzard's. The view uses the system UI and monospace fonts: it is a diagram, not a copy of the game.
- **Record mode gives only what the look needs** besides the layout calls: the game's class colours (the plain sim
  uses a dummy colour), the `Media\` load flags of a restarted game (so the tier stars are the addon's own images)
  and `GameFontNormalHuge` (the counter's total uses it in the game). `scenario_replay` compares the runs with
  colour codes and icons stripped.
- Text width comes from the browser's font, so line breaks can differ by a few pixels from the game. Nothing else
  is approximated.

## Acceptance criteria

- [x] **AC1** `JumpCounter.lua`, the `.toc` and `Media\` are unchanged. *Check:* `git diff main --stat` lists only `tools/`, `docs/`, `CLAUDE.md`.
- [x] **AC2** Record mode changes nothing: the same duel with `Sim.record` on and off ends with the same scores, prints and saved data. *Test:* `scenario_replay`.
- [x] **AC3** The snapshot of R1 at the end shows the duel window with the score the scenario played and "Jump duel vs <opponent>". *Test:* `scenario_replay`.
- [x] **AC4** `sh tools/check.sh` passes: 51 scenario lines, no `FAIL`, no errors.
- [x] **AC5** `python tools/replay/build.py` makes, for R1-R5, at least one PNG each and a WebP, and for R1 also a GIF, in `docs/media/replay/`; a story that errors in the sim stops the build with the error, not a blank picture.
- [x] **AC6** No Blizzard texture path is drawn: the player warns in the console and draws nothing for any `Interface\` path outside `Interface\AddOns\JumpCounter\Media`. *Check:* console clean of unexpected warnings; the pictures show only the plain stand-ins.
- [ ] **AC7** Side by side with a real in-game screenshot of the duel window (Jonathan's), texts, colours and layout match. *Check:* by eye.
- [x] **AC8** Made-up character names only; no real players' names or GUIDs, no saved variables.

Always (from CLAUDE.md):
- [x] No secrets and no personal data in committed files.
- [x] Tests make no real network calls.

## Done-check

1. `sh tools/check.sh` -> 51 lines, all `0 failed`.
2. `python tools/replay/build.py` -> pictures in `docs/media/replay/`.
3. Open `docs/media/replay/player.html` (over a local server, e.g. `python -m http.server`, or straight from disk): pick a story, play and scrub.
4. Look at `duel.gif` and the stills next to an in-game screenshot.

## Open questions

All answered on 2026-12-07 ("Yes, build it"): see Decisions.

## Decisions

| Date | Decision |
| --- | --- |
| 2026-12-07 | Spec drafted. Duels stay 1 v 1; "3-player" and "crowd" stories show watchers and many duels. |
| 2026-12-07 | Approved with the defaults: plain dark background, "Simulator replay" label in each picture, invented names, finished pictures committed, 3x speed. |
| 2026-12-07 | Revision 2 (Jonathan: "lets try and do that"): test-harness view instead of a game-like one; message logging in record mode; stories snapshot from the challenge on, so the handshake shows. Philosopher font dropped. Animated WebP is lossless (about half the size of lossy for this flat UI). Output about 16 MB; the crowd WebP is the largest (4.2 MB). |
| 2026-12-07 | Font: **Philosopher** instead of Marcellus (first version only). Marcellus draws 0 like O and 1 like l, which misreads every score; Philosopher (also SIL OFL) has clear digits in a similar flared style. |
| 2026-12-07 | GIF only for R1 (the headline); WebP for all five. A shared 256-colour palette keeps class colours true in the GIF. All output is about 14 MB: stills ~0.2-0.7 MB each at 2x, WebP ~1 MB each, the GIF ~0.5 MB, the standalone player 1.7 MB. |
| 2026-12-08 | Revision 3 (Jonathan via the Hub: the duel GIF looks "AI"-like; can it look in game?). A drawn copy can't: the game font (Friz Quadrata) and the tooltip border are Blizzard art that isn't in his screenshots or on disk as usable files. So the game draws it: `build.py --ingame` writes a dev-only addon, **JumpsDuelReplay** (never shipped), that builds the duel window with JumpCounter's own `StyleBox` code and plays the simulator's duel data in it (`/jdr`, `/jdr speed N`, `/jdr at N`, `/jdr stop`). Jonathan records it in game; the GIF (5-8 s), MP4 and a side-by-side against his screenshot are cut from that recording and labelled "Simulated duel, replayed in the game client". The opponent name is invented; record where no other players' names show. `tools/replay/ingame/test.lua` checks the built addon in the simulator. |
| 2026-12-09 | Revision 4 (Jonathan: the new GIF "is just the same"; he wants the earlier layout with the real windows, and no game world behind them). JumpsDuelReplay v2 shows both players' duel windows and both counter windows on a black panel; the counter is built by JumpCounter's own `CreateCounterFrame`, copied at build time, and `test.lua` checks it is made call for call like the real one. `build.py --overlay <clip>` finds the four windows in his recording, syncs on a duel window opening (or closing), and pastes them into the replay view in place of the drawn ones: `duel-real.gif` (about 1 MB: from the last countdown second, 8 fps, 64 colours), `duel-real.mp4` (the whole duel) and `duel-real.png`. Approved ("Yes, use it"); the README shows `duel-real.gif`. |
