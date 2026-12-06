-- 1.8.13: in a duel, jumps count no faster than normal jumping (0.82 s
-- each), wherever you stand - outside the duel count nothing changes.
-- "Best duel" starts over once and only shows for players on 1.8.13+. A
-- score reported by an older version is cut to what the cap allows.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function printed(c, pat)
    for _, p in ipairs(c.prints) do if strip(p):find(pat) then return true end end
    return false
end
local saved = { account = { id = "zivvacct", stats = { bestDuel = 52 }, done = {} } }
local Z = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-Z", bnet = 1, saved = saved })
local L = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-L", bnet = 2 })
local O = Sim.NewClient({ name = "Old", fullName = "Old Timer", guild = "G", guid = "P-O", bnet = 3, version = "1.8.12" })
O.offline = true                                     -- logs in after the first duel
for _, c in ipairs({ Z, L }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)
local z, l = Z.env.JumpCounterDB.account, L.env.JumpCounterDB.account
check((z.stats.bestDuel or 0) == 0, "an old best duel (52) starts over")
check(z.done.burst2 ~= nil, "...after it completed the challenge it had already beaten")

for i = 1, 5 do Z:Jump(); L:Jump(); Sim.Advance(0.9, 0.1) end
Sim.Advance(40, 0.5)
local before = Z.env.JumpCounterDB.chars
local function total(c) local n = 0 for _, d in pairs(c.env.JumpCounterDB.chars) do n = n + (d.total or 0) end return n end
local zBefore, lBefore = total(Z), total(L)
Z:Slash("duel")
local t = 0
while t < 15 + 30 + 20 do
    if t > 15 and t < 45 then
        local tick = math.floor(t * 10 + 0.5)
        if tick % 6 == 0 then Z:Jump() end          -- every 0.6 s: lands early every time
        if tick % 9 == 0 then L:Jump() end          -- every 0.9 s: normal jumping
    end
    Sim.Advance(0.1, 0.1)
    t = t + 0.1
end
Sim.Advance(60, 1)
local zJumps, lJumps = total(Z) - zBefore, total(L) - lBefore
check(zJumps >= 48, ("outside the duel score every jump counts (%d)"):format(zJumps))
check((z.stats.bestDuel or 0) >= 36 and z.stats.bestDuel <= 38,
    ("0.6 s jumps: the duel score stops at normal jump speed (%s)"):format(tostring(z.stats.bestDuel)))
check(l.stats.bestDuel == lJumps and lJumps >= 32, ("normal jumping: every jump counts in the duel (%s of %d)")
    :format(tostring(l.stats.bestDuel), lJumps))
check(printed(Z, "You won the jump duel"), "Zivv still wins with more jumps")

-- "Best duel" of a player on an older version isn't shown.
local function peer(c, name)
    for _, d in pairs(c.env.JumpCounterDB.peers) do if d.display == name then return d end end
end
O.offline = false
O:Fire("PLAYER_LOGIN")
Sim.Advance(20, 0.5)
O.env.JumpCounterDB.account.stats.bestDuel = 52
for i = 1, 3 do O:Jump(); Sim.Advance(0.9, 0.1) end
Sim.Advance(60, 1)
check(peer(L, "Old Timer") and peer(L, "Old Timer").duelBest == nil, "an older version's best duel isn't shown")
check(peer(L, "Zivv Gg") and peer(L, "Zivv Gg").duelBest == z.stats.bestDuel, "a 1.8.13 player's best duel is")

-- A player on an older version can still duel, but the score they report
-- (their version doesn't cap it) is cut to what the cap allows.
Sim.Advance(31 * 60, 30)
O.env.JumpCounterDB.settings.duels = true
L.env.JumpCounterDB.settings.duels = false
do
    local send = O.env.C_ChatInfo.SendAddonMessage
    O.env.C_ChatInfo.SendAddonMessage = function(pfx, msg, ch, tgt)
        msg = msg:gsub("^(DP:[^:]*:[^:]*:)%d+", "%152"):gsub("^(DF:[^:]*:[^:]*:[^:]*:[^:]*:)%d+", "%152")
        return send(pfx, msg, ch, tgt)
    end
end
for i = 1, 5 do Z:Jump(); O:Jump(); Sim.Advance(0.9, 0.1) end
Sim.Advance(40, 0.5)
local duelsBefore = (z.duelWins or 0) + (z.duelLosses or 0) + (z.duelDraws or 0)
Z.prints = {}
Z:Slash("duel")
t = 0
while t < 15 + 30 + 20 do
    if t > 15 and t < 45 then
        local tick = math.floor(t * 10 + 0.5)
        if tick % 9 == 0 then Z:Jump(); O:Jump() end
    end
    Sim.Advance(0.1, 0.1)
    t = t + 0.1
end
Sim.Advance(60, 1)
check((z.duelWins or 0) + (z.duelLosses or 0) + (z.duelDraws or 0) == duelsBefore + 1, "a duel with a player on 1.8.12 still happens")
local saw52, saw38 = false, false
for _, pr in ipairs(Z.prints) do
    local line = strip(pr)
    if line:find("52") then saw52 = true end
    if line:find("38") then saw38 = true end
end
check(saw38 and not saw52, "their reported 52 counts as 38, the most the cap allows")

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
