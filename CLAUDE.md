# Jumps (JumpCounter)

Shared addon rules (Forever client, Lua 5.1, installing into the game, releases, commits) are in `..\CLAUDE.md`.
This file adds what is specific to this addon. Players see it as "Jumps".

## How to check a change
    sh tools/check.sh

It needs `python` (3.14) and the packages in `tools\pylib`, which is not in git. On this PC the main checkout has
it, so a worktree can copy it: `cp -r ../../../tools/pylib tools/`. Elsewhere, recreate it (only lupa is needed
for the checks): `python -m pip install --target tools/pylib lupa==2.8 luaparser==4.2.0 pillow==13.0.0`.

Passing: `lua5.1: OK`, `luajit: OK`, `load OK`, then 51 lines of the form `scenario_x: N passed, 0 failed`.
No line may start with `FAIL`, and no `Traceback` or non-zero `errors:` may appear. `scenario_secret` prints counts
instead of PASS lines, so its `0 passed, 0 failed` with `errors: 0` is a pass. Without the local saved copies,
`scenario_savedload: skipped` is expected. In a worktree, copy `live_saved.lua` and `saved_copy.lua` from the main
checkout's `tools\` to run it. They are real saved variables with players' names and GUIDs: never commit real saves.

A new `tools\scenario_*.lua` only runs once its name is added to the loop in `check.sh`.

Simulator replay pictures and the in-game replay addon: see `tools\replay\README.md`.

## Release
What differs from `/release-addon`:
- Write the change's `## [X.Y.Z] - YYYY-MM-DD` section in `CHANGELOG.md` with the change itself. The workflow
  copies that exact heading form to CurseForge (project 1790815).
- The commit "Version X.Y.Z" changes only `JumpCounter.toc`: `## Version` and the `vX.Y.Z` in `## Title`.
- The zip is `Jumps-X.Y.Z.zip`, with prefix `JumpCounter/`.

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
- When a feature changes, update all three player descriptions: `README.md`, `README.txt` (ships in the zip) and
  `docs\curseforge-description.html`. Write them in plain language for players.
