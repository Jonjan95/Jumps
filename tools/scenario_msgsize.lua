-- Worst-case message sizes: long two-part names, a long realm, many alts,
-- big numbers, prestige, duels, crowns - passed along between factions too.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local chars = {}
for i = 1, 12 do
    chars["Player-9-" .. i] = { name = "Alexandraverylong" .. i .. "-Defias Brotherhood", display = "Alexandraverylong" .. i
        .. " Ernstbergersson", total = 999999, class = "WARRIOR", deaths = 99999, week = 99999, weekId = 1,
        rate = { jumps = 1, seconds = 1 } }
end
local saved = { account = { id = "abcdef123456", prestige = 99, prestigeSpent = 3150000, challengeXP = 999999,
    duelXP = 999999, crownXP = 999999, dailyXP = 999999, duelWins = 99999, duelLosses = 99999, duelDraws = 99999,
    duelPoints = 9999999, crowns = 99999, done = {}, stats = {} }, chars = chars, peers = {}, ui = {}, settings = {} }
local A = Sim.NewClient({ name = "Alexandraverylong", fullName = "Alexandraverylong Ernstbergersson",
    realm = "Defias Brotherhood", guild = "The Longest Guild Name Ok", guid = "Player-1234-0ABCDEF0", bnet = 1, bnetFriends = { 4 },
    version = "1.8.2", saved = saved })
local B = Sim.NewClient({ name = "Bror", fullName = "Bror Horde", guild = "The Longest Guild Name Ok", guid = "P-B", bnet = 2, version = "1.8.2" })
local C = Sim.NewClient({ name = "Cecilia", fullName = "Ceciliaverylongname Overthereson", realm = "Argent Dawn",
    guid = "P-C", bnet = 4, bnetFriends = { 1, 5 }, faction = "Horde", version = "1.8.2" })
local D = Sim.NewClient({ name = "Dee", fullName = "Dee Dee", guid = "P-D", bnet = 5, bnetFriends = { 4 },
    faction = "Horde", version = "1.8.2" })
for _, c in ipairs({ A, B, C, D }) do c:Fire("PLAYER_LOGIN") end
for i = 1, 1200 do A:Jump(); B:Jump(); C:Jump(); Sim.Advance(0.8, 0.8) end
A:Slash("duel")
Sim.Advance(17, 0.5)
for i = 1, 70 do A:Jump(); B:Jump(); Sim.Advance(0.9, 0.1) end
Sim.Advance(15 * 60, 5)
local parts = {}
for tag, n in pairs(Sim.maxLen) do table.insert(parts, tag .. "=" .. n) end
table.sort(parts)
table.insert(out, "longest message per kind (bytes): " .. table.concat(parts, " "))
local longest = 0
for _, n in pairs(Sim.maxLen) do longest = math.max(longest, n) end
check(longest <= 255, "every message fits in 255 bytes (longest " .. longest .. ")")
local seen
for _, d in pairs(D.env.JumpCounterDB.peers) do if (d.display or ""):find("Alexandraverylong") then seen = d end end
check(seen ~= nil and seen.duelPoints ~= nil, "a friend of a friend (other faction) gets the long-name player's full score")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
