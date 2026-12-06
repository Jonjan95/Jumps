-- The crown changes hands again within the 5-minute news gap: chat must
-- catch up with the real holder afterwards (it used to stay on the old one).
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function lines(c, pat)
    local n = 0
    for _, p in ipairs(c.prints) do if strip(p):find(pat) then n = n + 1 end end
    return n
end
local function jumps(c, n) for i = 1, n do c:Jump(); Sim.Advance(0.9, 0.1) end end

-- Start 5 minutes into an hour: inside the quiet period.
local now = Sim.base + Sim.now
Sim.Advance(3600 - now % 3600 + 300, 1)
local Z = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-Z", bnet = 1 })
local M = Sim.NewClient({ name = "Mats", fullName = "Mats Ove", guild = "G", guid = "P-M", bnet = 2 })
local L = Sim.NewClient({ name = "Limpon", fullName = "Limpon Svarttand", guild = "G", guid = "P-L", bnet = 3 })
for _, c in ipairs({ Z, M, L }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)

-- Quiet period: Mats takes it, then Limpon - no lines yet.
jumps(M, 30); Sim.Advance(40, 0.5)
jumps(L, 40); Sim.Advance(40, 0.5)
check(lines(Z, "took the crown") == 0, "no crown lines in the first 20 minutes")
-- At :20 the chat announces whoever holds it now (Limpon), once.
Sim.Advance(14 * 60, 5)
check(lines(Z, "Limpon Svarttand took the crown") == 1 and lines(Z, "Mats Ove took the crown") == 0,
    "after the quiet period: one line, about the current holder")

-- Mats passes Limpon: announced (5 min since the last line).
Sim.Advance(5 * 60, 5)
Z.prints = {}
jumps(M, 30); Sim.Advance(40, 0.5)
check(lines(Z, "Mats Ove took the crown") == 1, "Mats takes it - announced")
-- Limpon passes Mats a minute later: too soon for a line...
jumps(L, 30); Sim.Advance(40, 0.5)
check(lines(Z, "Limpon Svarttand took the crown") == 0, "Limpon passes him a minute later - no line yet")
-- ...but once 5 minutes have passed, chat catches up with Limpon.
Sim.Advance(5 * 60, 5)
check(lines(Z, "Limpon Svarttand took the crown with 70") == 1, "chat catches up: Limpon holds it now")
-- No further lines while nothing changes.
Sim.Advance(10 * 60, 5)
check(lines(Z, "took the crown") == 2, "no repeats")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
