-- Two Battle.net friends mid-hour. Zivv (leader) already runs NEW, Bror runs
-- 1.7.3, then restarts the game on NEW with his 1.7.3 save data. What does
-- each see for the other's jumps this hour? NEW = Sim.newSource.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local OLD, NEW = Sim.read("v173.lua"), Sim.newSource
local now = Sim.base + Sim.now
Sim.Advance(3600 - now % 3600 + 5, 1)
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guid = "P-A", bnet = 1, bnetFriends = { 4 },
    source = NEW, version = "1.8.0" })
local B = Sim.NewClient({ name = "Bror", fullName = "Bror Horde", guid = "P-B", bnet = 4, bnetFriends = { 1 },
    faction = "Horde", source = OLD, version = "1.7.3" })
A:Fire("PLAYER_LOGIN"); B:Fire("PLAYER_LOGIN")
Sim.Advance(20, 0.5)
local function hourSeen(viewer, name)
    for _, d in pairs(viewer.env.JumpCounterDB.peers) do
        if d.display == name then
            if d.hourId == math.floor((Sim.base + Sim.now) / 3600) then return d.hour or 0 end
            return "no hour data"
        end
    end
    return "not on board"
end
local function play(minutes)
    for m = 1, minutes do
        for s = 1, 60 do A:Jump(); if s % 3 == 0 then B:Jump() end Sim.Advance(1, 0.5) end
    end
end
play(5)
-- Bror installs the update: restart on the new version, same save data.
B.offline = true
local saved = B.env.JumpCounterDB
B = Sim.NewClient({ name = "Bror", fullName = "Bror Horde", guid = "P-B", bnet = 4, gameAccountID = 40,
    bnetFriends = { 1 }, faction = "Horde", source = NEW, version = "1.8.0", saved = saved })
B:Fire("PLAYER_LOGIN")
play(10)
local realA, realB = A.env.JumpCounterDB.account.hour, B.env.JumpCounterDB.account.hour
table.insert(out, ("Zivv real %s, Bror sees Zivv: %s"):format(tostring(realA), tostring(hourSeen(B, "Zivv Gg"))))
table.insert(out, ("Bror real %s, Zivv sees Bror: %s"):format(tostring(realB), tostring(hourSeen(A, "Bror Horde"))))
local sb, sa = hourSeen(B, "Zivv Gg"), hourSeen(A, "Bror Horde")
check(type(sb) == "number" and realA - sb <= 40, "after updating, Bror sees Zivv's jumps this hour")
check(type(sa) == "number" and realB - sa <= 40, "Zivv sees Bror's jumps this hour after Bror updates")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 4 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
