# Simulator replay

Pictures of the duel made from the real `JumpCounter.lua` running in the test simulator. Design and decisions:
`docs\specs\sim-replay.md`.

## Pictures

    python tools/replay/build.py

Runs the stories in `stories\` and writes stills (PNG), animations (GIF, WebP) and a standalone player page to
`docs\media\replay\`. Needs `tools\pylib`, Node and Microsoft Edge, and takes about 3 minutes.
`build.py duel --stills` is quicker. `scenario_replay` checks that the simulator's record mode changes nothing.

## In the game client

`build.py --ingame` writes a dev-only addon, `JumpsDuelReplay`, to `ingame\out\` (not in git, never shipped). In the
game, `/jdr` plays the simulator's duel in the addon's own duel and counter windows, both players', on a black panel,
so it can be recorded. After building, check it from `tools\`:

    python -I runsim.py pylib ../JumpCounter.lua sim.lua replay/ingame/test.lua

`build.py --overlay <clip.mp4>` then puts the recorded windows into the replay view: `duel-real.gif`, `.mp4` and
`.png` in `docs\media\replay\`.
