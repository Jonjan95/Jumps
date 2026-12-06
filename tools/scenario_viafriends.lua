-- A direct friend must not turn into "via friends" just because someone else
-- also passes their score on. Zivv and Bror are Battle.net friends; Lo is in
-- Bror's guild and also Zivv's Battle.net friend, so Lo passes Bror's score
-- to Zivv as well. Lo's computer clock runs 90 s ahead.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local Z = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guid = "P-Z", bnet = 1, bnetFriends = { 2, 3 } })
local B = Sim.NewClient({ name = "Bror", fullName = "Bror Horde", guild = "H", guid = "P-B", bnet = 2, bnetFriends = { 1 },
    faction = "Horde" })
local L = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "H", guid = "P-L", bnet = 3, bnetFriends = { 1 }, clockSkew = 90,
    faction = "Horde" })
local all = { Z, B, L }
for _, c in ipairs(all) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)
local viaFriends, samples = 0, 0
for minute = 1, 60 do
    -- Bror jumps in bursts, idle in between; Lo and Zivv hop now and then.
    for s = 1, 60 do
        if minute % 3 ~= 0 then B:Jump() end
        if s % 10 == 0 then L:Jump(); Z:Jump() end
        Sim.Advance(1, 1)
    end
    for _, d in pairs(Z.env.JumpCounterDB.peers) do
        if d.display == "Bror Horde" then
            samples = samples + 1
            if (d.hops or 0) > 0 then viaFriends = viaFriends + 1 end
        end
    end
end
table.insert(out, ("Bror shown as 'via friends' on Zivv's board in %d of %d minutes"):format(viaFriends, samples))
check(samples > 50, "Zivv sees Bror")
check(viaFriends == 0, "a direct friend always shows as direct")

-- The direct line breaks (they unfriend): after 10 minutes Lo's copies take over.
Z.bnetFriends = { 3 }
B.bnetFriends = {}
local function brorAtZ()
    for _, d in pairs(Z.env.JumpCounterDB.peers) do if d.display == "Bror Horde" then return d end end
end
local totalBefore = brorAtZ().total
for minute = 1, 15 do
    for s = 1, 60 do B:Jump(); if s % 10 == 0 then L:Jump(); Z:Jump() end Sim.Advance(1, 1) end
end
local d = brorAtZ()
table.insert(out, ("after the line broke: Bror %s, total %d -> %d"):format((d.hops or 0) > 0 and "via friends" or "direct",
    totalBefore, d.total))
check((d.hops or 0) > 0 and d.total > totalBefore + 300, "without a direct line, passed-along scores keep Bror up to date")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
