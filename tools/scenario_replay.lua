-- The replay pictures' tooling (tools/replay, docs/specs/sim-replay.md):
-- record mode must not change what the addon does, and the snapshot must
-- show what the addon set. Runs the R1 duel story twice in fresh
-- simulators, once with Sim.record off and once on.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
-- Record mode also gives what only the look depends on: class colours, the
-- addon's own icons (a restarted game) - so compare without colour codes and icons.
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end

local function Run(record)
    local S = assert(loadstring(Sim.read("sim.lua"), "=sim.lua"))(Sim.newSource)
    S.record = record
    local R = assert(loadstring(Sim.read("replay/replay.lua"), "=replay.lua"))(S)
    local story = assert(loadstring(Sim.read("replay/stories/duel.lua"), "=duel.lua"))
    story(S, R)
    return S, R
end
local S0, R0 = Run(false)
local S1, R1 = Run(true)

check(#S0.errors == 0 and #S1.errors == 0, ("no errors (%d / %d)"):format(#S0.errors, #S1.errors))
for i, e in ipairs(S1.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
local same, why = #S0.clients == #S1.clients, ""
for i, c0 in ipairs(S0.clients) do
    local c1 = S1.clients[i]
    local p0, p1 = {}, {}
    for _, p in ipairs(c0.prints) do p0[#p0 + 1] = strip(p) end
    for _, p in ipairs(c1.prints) do p1[#p1 + 1] = strip(p) end
    if table.concat(p0, "\n") ~= table.concat(p1, "\n") then same, why = false, c0.name .. ": chat differs" end
    if strip(R0.Json(c0.env.JumpCounterDB)) ~= strip(R1.Json(c1.env.JumpCounterDB)) then
        same, why = false, c0.name .. ": saved data differs"
    end
    if c0.sent ~= c1.sent then same, why = false, c0.name .. ": messages sent differ" end
end
check(#S0.clients[1].prints > 3, "the duel was played (" .. #S0.clients[1].prints .. " chat lines)")
check(same, "record mode changes nothing: same chat, saved data and messages " .. why)

-- The last snapshot of Brannoc's screen against what the addon holds.
local A, B = S1.clients[1], S1.clients[2]
local function Find(step, who, pred)
    for _, sc in ipairs(step.screens) do
        if sc.label == who then for _, f in ipairs(sc.frames) do if pred(f) then return f end end end
    end
end
local live
for _, st in ipairs(R1.steps) do
    local f = Find(st, "Brannoc Vell", function(f) return f.name == "JumpCounterDuelFrame" end)
    if f then live = st end
end
local last = R1.steps[#R1.steps]
check(live ~= nil, "the duel window is in the snapshots")
local title = live and Find(live, "Brannoc Vell", function(f) return f.text and strip(f.text):find("^Jump duel vs") end)
check(title and strip(title.text) == "Jump duel vs Seliwen Dawn", "its title: " .. tostring(title and strip(title.text)))
local a, b = A.env.JumpCounterDB.account, B.env.JumpCounterDB.account
local score = live and Find(live, "Brannoc Vell", function(f) return f.text and strip(f.text):find("^You %d") end)
local mine, theirs
if score then mine, theirs = strip(score.text):match("^You (%d+)%s+%-%s+(%d+)$") end
local result
for _, p in ipairs(A.prints) do
    local w, l = strip(p):match("won the jump duel, (%d+) %- (%d+)")
    if w then result = { tonumber(l), tonumber(w) } end
    w, l = strip(p):match("You won the jump duel against .-, (%d+) %- (%d+)")
    if w then result = { tonumber(w), tonumber(l) } end
end
check(result and tonumber(mine) == result[1] and tonumber(theirs) == result[2],
    ("its score matches the result in chat (%s - %s)"):format(tostring(mine), tostring(theirs)))
local total = 0
for _, ch in pairs(A.env.JumpCounterDB.chars) do total = total + ch.total end
local counter = Find(last, "Brannoc Vell", function(f) return f.text == tostring(total) end)
check(counter ~= nil, "the counter shows the account's total (" .. total .. ")")
local bar = Find(last, "Brannoc Vell", function(f) return f.kind == "StatusBar" end)
check(bar and bar.MinMaxValues and bar.StatusBarColor, "the XP bar has its range and colour")
-- The message log: the duel's handshake, progress and final scores, in order.
local tags, firstAt = {}, {}
for _, st in ipairs(R1.steps) do
    for _, m in ipairs(st.messages) do
        local tag = m[5]:match("^[^:]+")
        tags[tag] = (tags[tag] or 0) + 1
        firstAt[tag] = firstAt[tag] or m[1]
    end
end
check(tags.DQ == 1 and tags.DA == 1 and tags.DG == 1 and (tags.DP or 0) >= 40 and tags.DF == 2,
    ("the message log has the duel: DQ %d, DA %d, DG %d, DP %d, DF %d"):format(tags.DQ or 0, tags.DA or 0,
        tags.DG or 0, tags.DP or 0, tags.DF or 0))
check(firstAt.DQ and firstAt.DQ < firstAt.DA and firstAt.DA < firstAt.DG and firstAt.DG < firstAt.DP
    and firstAt.DP < firstAt.DF, "invite, accept, go, progress, final: in that order")
check(#S0.messages == 0, "without record mode nothing is logged")
local json = R1.Json(last)
check(json:sub(1, 1) == "{" and not json:find("function:") and not json:find("table:"), "the snapshot is plain JSON")
return table.concat(out, "\n")
