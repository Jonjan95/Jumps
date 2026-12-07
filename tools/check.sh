#!/bin/sh
# Runs every check on the dev copy: Lua 5.1/LuaJIT compile, load test and
# the multi-client simulator scenarios. Usage: sh tools/check.sh
cd "$(dirname "$0")" || exit 1
A=../JumpCounter.lua
if [ ! -d pylib/lupa ]; then
    echo "tools/pylib is missing: see 'How to check a change' in CLAUDE.md"; exit 1
fi
# Older versions some scenarios run against, taken from the release tags.
[ -f r182.lua ] || git show v1.8.2:JumpCounter.lua > r182.lua || exit 1
[ -f v173.lua ] || git show v1.7.3:JumpCounter.lua > v173.lua || exit 1
python -I compile51.py pylib "$A" 2>&1 | tail -2
python -I loadtest.py pylib "$A" 2>&1 | tail -1
for s in scenario scenario_taxi scenario_duelstats scenario_duelfarm scenario_duelrank scenario_duelrate scenario_duelrealtime scenario_decline scenario_duel_death scenario_crown scenario_crown_catchup scenario_crown_newcomer scenario_hourlag scenario_throttle scenario_upgrade scenario_friends scenario_bnet_offline scenario_viafriends scenario_rate scenario_ui scenario_daily scenario_prestige scenario_update scenario_secret scenario_secret_bool scenario_mesh scenario_msgsize scenario_savedload scenario_jumpbuffer scenario_tracereplay scenario_levels scenario_tiers scenario_window scenario_newstats scenario_session scenario_inactive scenario_weekly scenario_forget scenario_guild scenario_circles scenario_duelcap scenario_dueltie scenario_combo scenario_tiers2 scenario_duelleave scenario_tricks scenario_restore scenario_relevel scenario_duelcrowd scenario_duelbusy scenario_replay; do
    # scenario_savedload needs real saved variables, which stay out of git.
    if [ "$s" = scenario_savedload ] && [ ! -f live_saved.lua -o ! -f saved_copy.lua ]; then
        echo "$s: skipped (needs tools/live_saved.lua and tools/saved_copy.lua, local only)"
        continue
    fi
    out=$(python -I runsim.py pylib "$A" sim.lua "$s.lua" 2>&1)
    pass=$(echo "$out" | grep -c "^PASS")
    fail=$(echo "$out" | grep -c "^FAIL")
    errs=$(echo "$out" | grep -E "^errors:|Traceback" | head -1)
    echo "$s: $pass passed, $fail failed ${errs}"
    echo "$out" | grep "^FAIL" || true
done
