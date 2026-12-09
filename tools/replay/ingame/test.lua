-- Loads the built JumpsDuelReplay addon into a simulator client, next to the
-- real JumpCounter in another client, and checks that it plays the duel and
-- that its windows are made exactly like JumpCounter's own.
-- Run from tools/: python -I runsim.py pylib ../JumpCounter.lua sim.lua replay/ingame/test.lua
-- (the second argument is the real addon, for the comparison).
local Sim = ...
Sim.record = true
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local dir = "replay/ingame/out/JumpsDuelReplay/"
local c = Sim.NewClient({ name = "Tester", source = Sim.read(dir .. "Data.lua") .. "\n" .. Sim.read(dir .. "JumpsDuelReplay.lua") })
local E = c.env
local d1, d2 = E.JumpsDuelReplayDuel1, E.JumpsDuelReplayDuel2
local c1, c2 = E.JumpsDuelReplayCounter1, E.JumpsDuelReplayCounter2
check(d1 and d2 and c1 and c2 and E.JumpsDuelReplayPanel, "both players' duel windows and counters are made")
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

E.SlashCmdList.JUMPSDUELREPLAY("")
check(E.JumpsDuelReplayPanel:IsShown() and c1:IsShown() and c2:IsShown() and not d1:IsShown(), "/jdr: panel and counters, duel not yet")
table.insert(out, "  counter 1: " .. strip(c1.level:GetText()) .. " / " .. strip(c1.total:GetText()) .. " / " .. strip(c1.place:GetText()))
Sim.Advance(2.3, 0.05)
check(d1:IsShown() and d2:IsShown(), "after 2 s the duel windows show")
check(strip(d1.title:GetText()) == "Jump duel vs Seliwen Dawn" and strip(d2.title:GetText()) == "Jump duel vs Brannoc Vell",
    "titles: " .. strip(d1.title:GetText()) .. " | " .. strip(d2.title:GetText()))
check(not d1.title:GetText():find("{"), "class colours filled in")
Sim.Advance(28 / 3, 0.05)     -- speed 3: about 28 s of the duel
table.insert(out, "  at ~28 s: " .. strip(d1.score:GetText()) .. " | " .. strip(d2.score:GetText()) .. " / " .. strip(d1.time:GetText())
    .. " / counter 1 " .. strip(c1.total:GetText()) .. ", " .. strip(c1.combo:IsShown() and c1.combo:GetText() or c1.session:GetText()))
check(strip(d1.time:GetText()):find("left %- jump!"), "mid-duel clock")
check(c1.bar:GetValue() > 0, "counter XP bar: " .. c1.bar:GetValue())
Sim.Advance(25 / 3, 0.05)
check(strip(d1.score:GetText()) == "You 28  -  29" and strip(d2.score:GetText()) == "You 29  -  28",
    "the result: " .. strip(d1.score:GetText()) .. " | " .. strip(d2.score:GetText()))
E.SlashCmdList.JUMPSDUELREPLAY("at 30")
check(strip(d1.time:GetText()):find("left"), "/jdr at 30 freezes mid-duel: " .. strip(d1.score:GetText()))
E.SlashCmdList.JUMPSDUELREPLAY("stop")
check(not E.JumpsDuelReplayPanel:IsShown(), "/jdr stop hides the panel")
check(#Sim.errors == 0, "no errors")
for _, e in ipairs(Sim.errors) do table.insert(out, "  " .. e) end

-- Same make as JumpCounter's own counter: every recorded layout call of the
-- window and all its parts, except how the window itself is placed (and the
-- XP bar's range, which is data).
local real = Sim.NewClient({ name = "Real" })
real:Fire("PLAYER_LOGIN")
local function shape(client, root)
    local idx, list = { [root] = 0 }, {}
    local function under(o)
        local p = o._rec and o._rec.parent
        for _ = 1, 20 do
            if p == root then return true end
            if type(p) ~= "table" or not p._rec then return false end
            p = p._rec.parent
        end
    end
    for _, o in ipairs(client.objects) do
        if o ~= root and under(o) then list[#list + 1] = o; idx[o] = #list end
    end
    local function ser(v)
        if type(v) == "table" then
            if v._kind then return idx[v] and ("#" .. idx[v]) or "ext" end
            local r = {}
            for i = 1, v.n or #v do r[#r + 1] = ser(v[i]) end
            for k, x in pairs(v) do
                if type(k) == "string" and k ~= "n" then r[#r + 1] = k .. "=" .. ser(x) end
            end
            table.sort(r)
            return "{" .. table.concat(r, ",") .. "}"
        elseif type(v) == "number" then return ("%.4g"):format(v) end
        return tostring(v)
    end
    local lines = {}
    for i = 0, #list do
        local o = i == 0 and root or list[i]
        local r = {}
        for k, v in pairs(o._rec or {}) do
            if k ~= "SetMinMaxValues" and not (i == 0 and (k == "points" or k == "parent" or k == "name" or k == "SetFrameStrata")) then
                r[#r + 1] = k .. "=" .. ser(v)
            end
        end
        table.sort(r)
        lines[#lines + 1] = o._kind .. " " .. table.concat(r, " ")
    end
    return table.concat(lines, "\n"), #list
end
local want, nw = shape(real, real.env.JumpCounterFrame)
local got, ng = shape(c, c1)
check(nw > 5 and want == got, ("counter window made like JumpCounter's (%d parts)"):format(ng))
if want ~= got then table.insert(out, "--- JumpCounter:\n" .. want .. "\n--- replay:\n" .. got) end
local bd = d1._rec and d1._rec.SetBackdrop
check(bd and bd[1].edgeFile:find("UI%-Tooltip%-Border$") ~= nil, "duel window: JumpCounter's own backdrop")
return table.concat(out, "\n")
