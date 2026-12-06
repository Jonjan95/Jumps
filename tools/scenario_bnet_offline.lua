-- Battle.net bug: Akropil's game shows Systemets as offline (Systemets sees
-- Akropil fine). Only Battle.net friends, different factions. Both jump.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local now = Sim.base + Sim.now
Sim.Advance(3600 - now % 3600 + 5, 1)
local S = Sim.NewClient({ name = "Systemets", fullName = "Systemets Stamkund", guid = "P-S", bnet = 1, bnetFriends = { 2 } })
local K = Sim.NewClient({ name = "Akropil", fullName = "Akropil Resotrange", guid = "P-K", bnet = 2, bnetFriends = { 1 },
    faction = "Horde", cantSee = { 1 } })
S:Fire("PLAYER_LOGIN"); K:Fire("PLAYER_LOGIN")
Sim.Advance(20, 0.5)
local function seen(viewer, name)
    local hid = math.floor((Sim.base + Sim.now) / 3600)
    for _, d in pairs(viewer.env.JumpCounterDB.peers) do
        if d.display == name and d.hourId == hid then return d.hour or 0 end
    end
    return 0
end
for m = 1, 10 do
    for s = 1, 60 do S:Jump(); if s % 2 == 0 then K:Jump() end Sim.Advance(1, 0.5) end
end
local sReal, kReal = S.env.JumpCounterDB.account.hour, K.env.JumpCounterDB.account.hour
table.insert(out, ("while jumping: Systemets %d (Akropil sees %d) | Akropil %d (Systemets sees %d)")
    :format(sReal, seen(K, "Systemets Stamkund"), kReal, seen(S, "Akropil Resotrange")))
check(sReal - seen(K, "Systemets Stamkund") <= 40, "Akropil sees Systemets' jumps this hour")
check(kReal - seen(S, "Akropil Resotrange") <= 40, "Systemets sees Akropil's jumps this hour")
-- Systemets goes idle for 20 minutes while Akropil keeps jumping.
for m = 1, 20 do
    for s = 1, 60 do if s % 2 == 0 then K:Jump() end Sim.Advance(1, 0.5) end
end
kReal = K.env.JumpCounterDB.account.hour
table.insert(out, ("after Systemets idles 20 min: Akropil %d (Systemets sees %d)"):format(kReal, seen(S, "Akropil Resotrange")))
check(kReal - seen(S, "Akropil Resotrange") <= 40, "...still sees Akropil while idle")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
