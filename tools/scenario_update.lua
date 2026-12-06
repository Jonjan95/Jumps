-- A newer version is seen: one short chat line, no window popping up.
-- /jumps update still opens the window with the CurseForge link.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1, version = "1.7.0" })
local N = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-L", bnet = 2, version = "1.8.0" })
A:Fire("PLAYER_LOGIN"); N:Fire("PLAYER_LOGIN")
for i = 1, 3 do N:Jump(); Sim.Advance(1, 0.1) end
Sim.Advance(40, 0.5)
local f = A.env.JumpCounterUpdateFrame
check(not (f and f:IsShown()), "no update window pops up")
local lines = 0
for _, p in ipairs(A.prints) do
    if p:find("is out") then lines = lines + 1 table.insert(out, "chat: " .. p) end
end
check(lines == 1, "exactly one chat line about the new version")
-- More scores from the newer version don't repeat it.
for i = 1, 3 do N:Jump(); Sim.Advance(1, 0.1) end
Sim.Advance(60, 0.5)
local again = 0
for _, p in ipairs(A.prints) do if p:find("is out") then again = again + 1 end end
check(again == 1, "not repeated in the same session")
-- 1.8.10: an even newer version turns up later in the same session (a second
-- release that day): that one is announced too, once.
local M = Sim.NewClient({ name = "Ann", fullName = "Ann Bee", guild = "G", guid = "P-M", bnet = 3, version = "1.8.1" })
M:Fire("PLAYER_LOGIN")
for i = 1, 3 do M:Jump(); Sim.Advance(1, 0.1) end
Sim.Advance(60, 0.5)
for i = 1, 3 do M:Jump(); N:Jump(); Sim.Advance(1, 0.1) end
Sim.Advance(60, 0.5)
local newer, total = 0, 0
for _, p in ipairs(A.prints) do
    if p:find("is out") then total = total + 1 end
    if p:find("v1.8.1 is out", 1, true) then newer = newer + 1 end
end
check(newer == 1 and total == 2, ("a newer version later in the session gets its own line, once (%d lines in all)"):format(total))
A:Slash("update")
f = A.env.JumpCounterUpdateFrame
check(f and f:IsShown() and f.cf:GetText():find("curseforge"), "/jumps update opens the window with the link")
check(#Sim.errors == 0, "no errors")
for _, e in ipairs(Sim.errors) do table.insert(out, "  " .. e) end
return table.concat(out, "\n")
