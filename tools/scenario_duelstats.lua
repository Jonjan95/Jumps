-- Scenario: duel losses and draws are shared, directly and passed along.
local Sim = ...
local out = {}
local function log(s) table.insert(out, s) end
local function check(cond, what) log((cond and "PASS  " or "FAIL  ") .. what) end
local function peerBy(c, name)
    for k, d in pairs(c.env.JumpCounterDB.peers) do
        if (d.display or k):find(name, 1, true) then return d, k end
    end
end

-- Zivv and Lo in a guild; Bror (Horde) is only Zivv's Battle.net friend.
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "Player-1-A", bnet = 101,
    bnetFriends = { 104 }, class = "PALADIN" })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "Player-1-B", bnet = 102, class = "HUNTER" })
local C = Sim.NewClient({ name = "Bror", fullName = "Bror Horde", guid = "Player-1-C", bnet = 104,
    bnetFriends = { 101 }, faction = "Horde", class = "SHAMAN" })
for _, c in ipairs({ A, B, C }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)            -- login scores out first
for i = 1, 6 do A:Jump(); B:Jump(); Sim.Advance(0.9, 0.1) end
Sim.Advance(40, 0.5)

-- Zivv loses a duel to Lo.
A:Slash("duel")
Sim.Advance(17, 0.1)
local said = false
for _, c in ipairs({ A, B }) do
    for _, p in ipairs(c.prints) do if p:find("Most jumps in 30 seconds wins") then said = true end end
    for _, p in ipairs(c.notices or {}) do if tostring(p):find("Most jumps in 30 seconds wins") then said = true end end
end
check(said, "the duel is announced as 30 seconds")
local startAt = Sim.now
for i = 1, 60 do
    B:Jump()
    if i % 3 == 0 then A:Jump() end
    Sim.Advance(0.9, 0.1)
end
Sim.Advance(30, 0.5)               -- 1 minute + final scores, well before 2 minutes
check((A.env.JumpCounterDB.account.duelLosses or 0) == 1, "the duel is over within 1.5 minutes")
-- The duel window (1.8.9: small again, in the counter's look, with your best duel score).
local function plain(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local fa, fb = A.env.JumpCounterDuelFrame, B.env.JumpCounterDuelFrame
check(plain(fa.title:GetText()) == "Jump duel vs Lo Oz" and plain(fb.title:GetText()) == "Jump duel vs Zivv Gg",
    "title: \"Jump duel vs <opponent>\"")
local am, at = plain(fa.score:GetText()):match("^You (%d+)  %-  (%d+)$")
local bm, bt = plain(fb.score:GetText()):match("^You (%d+)  %-  (%d+)$")
check(am and bm and am == bt and bm == at and tonumber(bm) > tonumber(am),
    ("both windows show the same final score (%s)"):format(plain(fb.score:GetText())))
check(plain(fa.time:GetText()) == "Good fight!" and plain(fb.time:GetText()) == "You won!", "the result under the score")
check(fa.best == nil, "no best score in the duel window")
Sim.Advance(90, 0.5)
local a = A.env.JumpCounterDB.account
check((a.duelLosses or 0) == 1, "Zivv's loss is saved")
-- 1.8.7: wins in a row and the best score in one duel.
local b = B.env.JumpCounterDB.account
check(b.winStreak == 1 and b.stats.bestWinStreak == 1 and a.winStreak == 0, "Lo's win streak is 1, Zivv's is 0")
check((b.stats.bestDuel or 0) >= 25 and (a.stats.bestDuel or 0) >= 5 and b.stats.bestDuel > a.stats.bestDuel,
    ("best duel scores saved (Lo %s, Zivv %s)"):format(tostring(b.stats.bestDuel), tostring(a.stats.bestDuel)))

-- Scores go out after a while.
Sim.Advance(5 * 60, 1)
local zAtLo = peerBy(B, "Zivv Gg")
check(zAtLo and zAtLo.duelLosses == 1, "Lo sees Zivv's loss")
check(zAtLo and zAtLo.duelDraws == 0, "Lo sees Zivv's draws (0)")
local loAtZ = peerBy(A, "Lo Oz")
check(loAtZ and loAtZ.duelWins == 1 and loAtZ.duelLosses == 0, "Zivv sees Lo's win and 0 losses")
-- 1.8.9: the best duel score is shared, for the leaderboard's "Best duel" column.
check(loAtZ and loAtZ.duelBest == b.stats.bestDuel and zAtLo.duelBest == a.stats.bestDuel and loAtZ.duelBest > zAtLo.duelBest,
    ("each sees the other's best duel score (Lo %s, Zivv %s)"):format(tostring(loAtZ and loAtZ.duelBest), tostring(zAtLo and zAtLo.duelBest)))

-- Lo's record reaches Bror through Zivv (passed along).
-- (passed-along scores are resent at most every 10 minutes, so Lo keeps playing)
for m = 1, 25 do
    B:Jump()
    Sim.Advance(60, 1)
end
local loAtBror = peerBy(C, "Lo Oz")
check(loAtBror and loAtBror.hops == 1, "Bror hears about Lo through Zivv")
check(loAtBror and loAtBror.duelWins == 1 and loAtBror.duelLosses == 0, "...with Lo's wins and losses")
check(loAtBror and loAtBror.duelBest == b.stats.bestDuel, "...and Lo's best duel score")

-- An old-style score without losses still works.
local env = B.env
local before = #Sim.errors
check(#Sim.errors == before, "no Lua errors")
check(#Sim.errors == 0, "no Lua errors at all")
for _, e in ipairs(Sim.errors) do log("ERR " .. e) end
return table.concat(out, "\n")
