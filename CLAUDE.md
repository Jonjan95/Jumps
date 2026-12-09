# Jumps (JumpCounter)

Shared addon rules (Forever client, Lua 5.1, installing into the game, releases, commits) are in `..\CLAUDE.md`.
This file adds what is specific to this addon.

Counts the player's jumps and deaths for the whole account and shares them with guild, friends and Battle.net
friends who also run it. Around that: a leaderboard, jump levels and prestige stars, 100+ challenges, jump duels, an
hourly crown and a weekly shared goal. Repo `Jonjan95/Jumps`; players see it as "Jumps".

## Files
- `JumpCounter.toc`: version, `SavedVariables: JumpCounterDB`, addon-compartment functions, file list.
- `JumpCounter.lua`: the whole addon (~6000 lines). Each section starts with a `-- Name` banner: saved data,
  networking (`ScoreMessage`), counter window, leaderboard, jump detection, progression and challenges, duels,
  crown, settings tab, death counting, slash commands (`/jumps`), events.
- `Media\`: `.tga` images. `Media.lua`, `Media3.lua` and `Media4.lua` only set load flags.
- Player-facing text: `README.md` (GitHub), `README.txt` (ships in the zip), `docs\curseforge-description.html`
  (CurseForge page) and `CHANGELOG.md`.
- `tools\`: the checks (`check.sh`, `sim.lua`, `scenario_*.lua`, recorded jump traces), `perf*.lua` (manual
  performance runs) and the image scripts (`stars.py`, `icon.py`, `tga.py`). It's `export-ignore`, so it isn't in
  the zip. `.gitignore` keeps out `pylib\`, `r182.lua`/`v173.lua` (made from tags) and `live_saved.lua`/
  `saved_copy.lua`, which are real saved variables with players' names and GUIDs. Never commit real saves.

## How to check a change
    sh tools/check.sh

It needs `python` (3.14) and the packages in `tools\pylib`, which is not in git. On this PC the main checkout has
it, so a worktree can copy it: `cp -r ../../../tools/pylib tools/`. Elsewhere, recreate it (only lupa is needed
for the checks): `python -m pip install --target tools/pylib lupa==2.8 luaparser==4.2.0 pillow==13.0.0`.
It also creates `r182.lua` and `v173.lua` from the `v1.8.2` and `v1.7.3` tags. It checks the `JumpCounter.lua`
next to `tools\`:
`compile51.py` compiles it (this catches Lua 5.1 limits like 200 locals and 60 upvalues), `loadtest.py` loads it
against a stub WoW API, and `runsim.py` + `sim.lua` run each scenario in the list in a multi-client simulator.
The run takes about 25 s.
Passing: `lua5.1: OK`, `luajit: OK`, `load OK`, then 51 lines of the form `scenario_x: N passed, 0 failed`.
No line may start with `FAIL`, and no `Traceback` or non-zero `errors:` may appear. `scenario_secret` prints counts
instead of PASS lines, so its `0 passed, 0 failed` with `errors: 0` is a pass. Without the local saved copies,
`scenario_savedload: skipped` is expected. In a worktree, copy those two files from the main checkout's `tools\`
to run it.
A new `tools\scenario_*.lua` only runs once its name is added to the loop in `check.sh`.

## Simulator replay pictures
`python tools/replay/build.py` runs the duel stories in `tools\replay\stories\` in the simulator with
`Sim.record = true` (the real `JumpCounter.lua`), and writes stills (PNG), animations (GIF, WebP) and a standalone
player page to `docs\media\replay\`. It needs `tools\pylib`, Node and Microsoft Edge, and takes about 3 minutes;
`build.py duel --stills` is quicker. `player.html` is a test-harness view: each client's windows drawn as a
diagram of their frames, plus the addon messages between the clients (record mode logs them in `Sim.messages`).
Only the addon's own `Media\` images are drawn. Spec: `docs\specs\sim-replay.md`.
`scenario_replay` checks that record mode changes nothing.
`build.py --ingame` instead writes a dev-only addon, `JumpsDuelReplay`, to `tools\replay\ingame\out\` (not in git, never
shipped). In the real game it plays the simulator's duel (`/jdr`) in the addon's own duel and counter windows, both
players', on a black panel, so it can be recorded. Check it from `tools\` with
`python -I runsim.py pylib ../JumpCounter.lua sim.lua replay/ingame/test.lua`. `build.py --overlay <clip.mp4>` then puts
the recorded windows into the replay view: `docs\media\replay\duel-real.gif`, `.mp4` and `.png`.

## Release
1. Write the change's `## [X.Y.Z] - YYYY-MM-DD` section in `CHANGELOG.md` with the change itself. The workflow
   copies that exact heading form to CurseForge.
2. Commit "Version X.Y.Z", which changes only `JumpCounter.toc`: `## Version` **and** the `vX.Y.Z` in `## Title`.
3. Tag `vX.Y.Z`. Build the zip with `git archive --format=zip --prefix=JumpCounter/ -o Jumps-X.Y.Z.zip vX.Y.Z`.
   `export-ignore` in `.gitattributes` keeps `.github`, `docs` and `README.md` out of the zip.
4. Publish a GitHub release with that zip attached. `.github/workflows/curseforge.yml` uploads it to CurseForge
   (project 1790815), and the game version comes from `## Interface`.

## Rules for this addon
- **Peers run older versions.** Fields in the `T:` score message and in other messages are only ever appended,
  never reordered or removed. Mark each new field with its version (`-- 1.8.x:`) and treat a missing field as
  unknown. Features that need both sides check the peer's version, e.g. `DUEL_MIN_VERSION` and `RATE_SINCE`.
  A message must fit `MAX_MESSAGE` (250 bytes), which `scenario_msgsize` checks.
- **New image files need a game restart, not a `/reload`.** Add a new `MediaN.lua` to the `.toc` that sets a
  flag. Use the new images only when that flag is set, and keep the old look otherwise. The changelog then says
  "Restart the game once".
- **Secret values:** in combat the game hides some values (health, level, group size, form). Comparing them or
  doing math on them errors, so pass them through `Plain(v)` first.
- **`JumpCounterDB` is players' progress.** A one-time fix-up runs at login (in the events section), guarded by a
  flag so it runs once, and keeps existing data. Never reset the database.
- **Fair play:** jump timing limits (`JUMP_MIN_INTERVAL`, the duel jump cap) are deliberate. Keep them.
- When a feature changes, update all three player descriptions (the two READMEs and the CurseForge page).
  Write them in plain language for players.
