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
- `tools\`: tests and image scripts. **Not in git** (it is in `.git/info/exclude`). It exists only in the main
  checkout at `C:\Users\Jonis\Documents\Dev\Addons\JumpCounter\tools`.

## How to check a change
Run from the main checkout:

    sh tools/check.sh

It needs `python` (3.14 works) and uses only the bundled `tools\pylib` (lupa with real Lua 5.1 and LuaJIT,
luaparser, Pillow), so nothing needs installing. It checks the `JumpCounter.lua` next to `tools\`:
`compile51.py` compiles it (this catches Lua 5.1 limits like 200 locals and 60 upvalues), `loadtest.py` loads it
against a stub WoW API, and `runsim.py` + `sim.lua` run each scenario in the list in a multi-client simulator.
The run takes about 25 s.
Passing: `lua5.1: OK`, `luajit: OK`, `load OK`, then 50 lines of the form `scenario_x: N passed, 0 failed`.
No line may start with `FAIL`, and no `Traceback` or non-zero `errors:` may appear. `scenario_secret` prints counts
instead of PASS lines, so its `0 passed, 0 failed` with `errors: 0` is a pass.
- In a worktree, `tools\` is missing but ignored, because the exclude file is shared. Run
  `cp -r ../../../tools tools`, then `sh tools/check.sh` checks the worktree's file.
- A new `tools\scenario_*.lua` only runs once its name is added to the loop in `check.sh`. Tools are never
  committed, so copy new or changed ones back to the main checkout.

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
