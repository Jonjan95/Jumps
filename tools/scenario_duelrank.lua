-- Duel ranks (1.8.3): a rating. Points move between the two players,
-- weighted by their duel points; no losses below Contender; after 3 losses
-- in a row the next one is free; old points carry over; friends see rank
-- and wins (no losses).
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function printed(c, pat)
    for _, p in ipairs(c.prints) do if strip(p):find(pat) then return true end end
    return false
end

-- Zivv has played before 1.8.2 (3 wins, 1 draw, 2 losses = 80 points).
local saved = { account = { id = "zivvacct", duelWins = 3, duelDraws = 1, duelLosses = 2,
    challengeXP = 0, done = {}, stats = {} }, chars = {}, peers = {}, ui = {}, settings = {} }
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1, version = "1.8.13",
    saved = saved })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-B", bnet = 2, version = "1.8.13" })
for _, c in ipairs({ A, B }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)
local a, b = A.env.JumpCounterDB.account, B.env.JumpCounterDB.account
check(a.duelPoints == 80, "earlier duels carry over: 80 points (" .. tostring(a.duelPoints) .. ")")

-- One duel. Points are set first; jumping before it shares them.
local function duel(aPoints, bPoints, aJumps, bJumps)
    a.duelPoints, b.duelPoints = aPoints, bPoints
    A.prints, B.prints = {}, {}
    for i = 1, 5 do A:Jump(); B:Jump(); Sim.Advance(0.9, 0.1) end
    Sim.Advance(40, 0.5)
    A:Slash("duel")
    Sim.Advance(16, 0.5)
    for i = 1, 66 do
        if i <= aJumps then A:Jump() end
        if i <= bJumps then B:Jump() end
        Sim.Advance(0.9, 0.1)
    end
    Sim.Advance(40, 0.5)
end
local function cooldown() Sim.Advance(31 * 60, 10) end

-- 1. Equal opponents: the loser gives the winner 16.
duel(200, 200, 20, 66)
check(a.duelPoints == 184 and b.duelPoints == 216, ("equal: loser -16, winner +16 (%d / %d)"):format(a.duelPoints, b.duelPoints))
check(printed(A, "%-16 duel points"), "the loser is told -16")
cooldown()

-- 2. Dropping below a rank: a quiet message, no fanfare.
duel(125, 125, 20, 66)
check(a.duelPoints == 109, "125 -> 109 (" .. a.duelPoints .. ")")
check(printed(A, "Your duel rank is now Scrapper") and not printed(A, "Duel rank up"), "quiet rank-down message")
cooldown()

-- 3. Below Contender (120) no points are lost.
duel(80, 80, 20, 66)
check(a.duelPoints == 80 and printed(A, "no points lost below Contender"), "protected below Contender")
cooldown()

-- 4. The shield: after 3 losses in a row, the next loss is free.
a.lossStreak = 3
duel(300, 300, 20, 66)
check(a.duelPoints == 300 and printed(A, "shield"), "4th loss in a row costs nothing")
check(a.lossStreak == 0, "the shield resets the streak")
cooldown()

-- 5. Beating a much stronger player pays a lot (and costs them as much).
duel(200, 600, 66, 20)
check(a.duelPoints == 229, "beating someone 400 points higher: +29 (" .. a.duelPoints .. ")")
check(b.duelPoints == 571, "...and they lose 29 (" .. b.duelPoints .. ")")
check(printed(A, "Duel rank up: Rival") or a.duelPoints < 320, "rank-up announced when it happens")

-- Friends see rank and wins, no losses.
Sim.Advance(60, 1)
local zAtLo
for _, d in pairs(B.env.JumpCounterDB.peers) do if d.display == "Zivv Gg" then zAtLo = d end end
check(zAtLo and zAtLo.duelPoints == a.duelPoints, "Lo sees Zivv's current duel points")
local shown = {}
local GT = B.env.GameTooltip
GT.AddDoubleLine = function(self, l, r) table.insert(shown, strip(l) .. ": " .. strip(r)) end
B:Slash("board")
for _, f in ipairs(B.frames) do if f._scripts.OnEnter then pcall(f._scripts.OnEnter, f) end end
local all = table.concat(shown, "\n")
check(all:find("Duel rank: Challenger") ~= nil, "Lo's tooltip shows Zivv's duel rank")
check(not all:find("lost") and not all:find("draw"), "no losses or draws shown")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
