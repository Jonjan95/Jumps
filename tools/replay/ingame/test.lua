-- Loads the built JumpsDuelReplay addon into a simulator client and plays it.
-- Run from tools/: python -I runsim.py pylib replay/ingame/test.lua sim.lua replay/ingame/test.lua
-- (the second argument is ignored: the source is the built addon).
local Sim = ...
Sim.record = true
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local dir = "replay/ingame/out/JumpsDuelReplay/"
local c = Sim.NewClient({ name = "Tester", source = Sim.read(dir .. "Data.lua") .. "\n" .. Sim.read(dir .. "JumpsDuelReplay.lua") })
local f = c.env.JumpsDuelReplayFrame
check(f ~= nil, "the duel window is made")
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
c.env.SlashCmdList.JUMPSDUELREPLAY("")
check(f:IsShown() and strip(f.title:GetText()) == "Jump duel vs Seliwen Dawn", "playing: " .. strip(f.title:GetText()))
check(not f.title:GetText():find("{"), "class colours filled in")
Sim.Advance(28 / 3, 0.05)     -- speed 3: 28 s of the duel
table.insert(out, "  at 28 s: " .. strip(f.score:GetText()) .. " / " .. strip(f.time:GetText()))
check(strip(f.time:GetText()):find("left %- jump!"), "mid-duel clock")
Sim.Advance(25 / 3, 0.05)
check(strip(f.score:GetText()) == "You 28  -  29" and strip(f.time:GetText()) == "Good fight!", "the result: " .. strip(f.score:GetText()))
check(#c.notices == 2, "two centre messages (" .. #c.notices .. ")")
c.env.SlashCmdList.JUMPSDUELREPLAY("at 30")
check(strip(f.time:GetText()):find("left"), "/jdr at 30 freezes mid-duel: " .. strip(f.score:GetText()))
c.env.SlashCmdList.JUMPSDUELREPLAY("stop")
check(not f:IsShown(), "/jdr stop hides it")
check(#Sim.errors == 0, "no errors")
for _, e in ipairs(Sim.errors) do table.insert(out, "  " .. e) end
local bd = f._rec and f._rec.SetBackdrop
check(bd and bd[1].edgeFile:find("UI%-Tooltip%-Border$") ~= nil, "JumpCounter's own backdrop")
return table.concat(out, "\n")
