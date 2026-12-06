-- The weekly goal (1.8.10): everyone on your leaderboard works on it together.
-- This week's jumps of all of you are added up against three goals (2,500 /
-- 6,000 / 12,000 jumps per player on the leaderboard). Each goal reached
-- gives XP - to those who did at least 500 jumps that week themselves.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function Said(c, text)
    local n = 0
    for _, p in ipairs(c.prints) do if strip(p):find(text, 1, true) then n = n + 1 end end
    return n
end

-- First: someone who gets the weekly goal in the middle of a busy week.
-- Only jumps from then on count - nothing is handed out at login.
do
    local now = math.floor(Sim.base + Sim.now)
    local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "H", guid = "P-B", bnet = 9 })
    B:Fire("PLAYER_LOGIN"); Sim.Advance(5, 1)
    B:Jump(); Sim.Advance(1, 0.1)
    local bdb = B.env.JumpCounterDB
    local bme
    for _, c in pairs(bdb.chars) do bme = c end
    -- (as it was before the update: a big week already, and no weekly goal yet)
    bdb.account.weekly, bdb.account.weeklySince = nil, nil
    bme.week = 26000
    for i = 1, 3 do
        bdb.peers["Mate" .. i .. "-Realm"] = { total = 90000, class = "MAGE", display = "Mate " .. i, acct = "m" .. i,
            seen = os.time(), version = "1.8.9", weekId = bme.weekId, week = 40000 }
    end
    B:Jump(); Sim.Advance(1, 0.1)
    local bacct = bdb.account
    check((bacct.weeklyXP or 0) == 0 and Said(B, "Weekly goal reached") == 0,
        "getting the weekly goal mid-week with 146,000 jumps already done: nothing is handed out")
    -- From here on it counts: the mates do 12,000 more between them and Lo 500.
    bdb.peers["Mate1-Realm"].week = 46000
    bdb.peers["Mate2-Realm"].week = 46000
    bme.week = bme.week + 500
    B:Jump(); Sim.Advance(1, 0.1)
    check(bacct.weeklyXP == 250 and Said(B, "(Bronze)") == 1, "12,500 jumps since then (4 players): Bronze (" .. tostring(bacct.weeklyXP) .. ")")
    -- A test build that paid out the whole week at once is put right.
    bacct.weekly = { id = bme.weekId, claimed = { true, true, true } }
    bacct.weeklyXP, bacct.stats.weeklyTiers, bacct.stats.weeklyGold = 1750, 3, 1
    bacct.weeklySince = nil
    local xpBefore = bacct.challengeXP
    B:Jump(); Sim.Advance(1, 0.1)
    check((bacct.weeklyXP or 0) == 0 and bacct.weekly.v == 2 and next(bacct.weekly.claimed) == nil
        and bacct.done.team1 == nil and bacct.challengeXP == xpBefore - 500,
        "the early test build's payout is taken back (XP " .. tostring(bacct.weeklyXP) .. ")")
    B.offline = true
end

local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1 })
A:Fire("PLAYER_LOGIN")
Sim.Advance(10, 1)
A:Jump(); Sim.Advance(1, 0.1)
local db = A.env.JumpCounterDB
local acct = db.account
local me
for _, c in pairs(db.chars) do me = c end
local wid = me.weekId
check(wid ~= nil, "the week has an id")
-- (the rest is a full week: as if the weekly goal had been there from Monday)
acct.weekly.base, acct.weekly.baseMine = nil, nil

-- Three friends on the leaderboard: 4 players in all, so the goals are
-- 10,000 / 24,000 / 48,000 jumps.
local function Friend(i, week, sameWeek)
    db.peers["Friend" .. i .. "-Realm"] = { total = 50000, class = "MAGE", display = "Friend " .. i, acct = "f" .. i,
        seen = os.time(), version = "1.8.10", weekId = sameWeek == false and (wid - 168) or wid, week = week }
end
Friend(1, 6000); Friend(2, 3000); Friend(3, 9000, false)        -- (Friend 3's 9,000 are last week's)
local function XP() return acct.weeklyXP or 0 end

-- Zivv has done 1 jump: 9,001 in all - under the first goal.
A:Jump(); Sim.Advance(1, 0.1)
check(XP() == 0 and Said(A, "Weekly goal reached") == 0, "9,002 of 10,000 together: nothing yet")

-- The friends pass 10,000 between them, but Zivv hasn't done his bit (500).
Friend(1, 8000)
A:Jump(); Sim.Advance(1, 0.1)
check(XP() == 0, "11,003 together, but only 3 jumps of your own: no reward yet")

-- Zivv reaches 500 jumps this week: Bronze.
me.week = 499
A:Jump(); Sim.Advance(1, 0.1)
check(XP() == 250 and Said(A, "Weekly goal reached together (Bronze): ") == 1 and Said(A, " jumps this week! (+250 XP)") == 1,
    "with 500 of your own: Bronze, +250 XP (" .. XP() .. ")")
check(acct.done.team1 ~= nil and acct.done.team2 == nil, "...which completes \"reach a weekly goal together\"")
A:Jump(); Sim.Advance(1, 0.1)
check(XP() == 250 and Said(A, "Weekly goal reached") == 1, "the same goal isn't paid twice")

-- Friends jump on: Silver, then Gold in one go.
Friend(2, 16000)
A:Jump(); Sim.Advance(1, 0.1)
check(XP() == 750 and Said(A, "Weekly goal reached together (Silver): ") == 1, "24,502 together: Silver, +500 XP (" .. XP() .. ")")
Friend(3, 30000)                                            -- back, and busy
A:Jump(); Sim.Advance(1, 0.1)
check(XP() == 1750 and Said(A, "Weekly goal reached together (Gold): ") == 1, "Gold, +1,000 XP (" .. XP() .. ")")
check(acct.stats.weeklyTiers == 3 and acct.stats.weeklyGold == 1, "3 goals and 1 gold counted for challenges")

-- The Challenges tab shows it.
A:Slash("challenges")
local texts = {}
for _, o in ipairs(A.objects) do if type(o._text) == "string" then texts[strip(o._text)] = true end end
local function Has(pat) for t in pairs(texts) do if t:find(pat) then return t end end end
check(Has("^This week %- together$") and Has("jumps %- all three goals reached!$"), "tab: \"This week - together\", all goals reached")
check(Has("^Your part: 50%d  %(4 active players%)$"), "tab: your part and the number of active players (" .. tostring(Has("^Your part")) .. ")")
A:Slash("")

-- A new week: everything starts over.
me.weekId, me.week = wid - 168, 0
Sim.Advance(8 * 86400, 3600)
A:Jump(); Sim.Advance(1, 0.1)
local info = acct.weekly
check(info and info.id ~= wid and next(info.claimed) == nil, "a new week starts with no goals reached")
check(XP() == 1750, "last week's XP is kept")

-- How big the goals are: sized by the players who are active that week (100
-- jumps or more), the first 10 in full and the rest for half, and never for
-- fewer than 3 players (or the whole leaderboard, if that's smaller).
local n = 0
local function Bronze(players, activeOthers, mine)
    n = n + 1
    local C = Sim.NewClient({ name = "Size" .. n, fullName = "Size " .. n, guild = "S" .. n, guid = "P-S" .. n, bnet = 500 + n })
    C:Fire("PLAYER_LOGIN"); Sim.Advance(5, 1)
    C:Jump(); Sim.Advance(1, 0.1)
    local cdb = C.env.JumpCounterDB
    local cme
    for _, c in pairs(cdb.chars) do cme = c end
    cdb.account.weekly.base, cdb.account.weekly.baseMine = nil, nil
    cme.week = mine
    for i = 1, players - 1 do
        cdb.peers["P" .. i .. "-Realm"] = { total = 9000, class = "MAGE", display = "P " .. i, acct = "s" .. n .. "p" .. i,
            seen = os.time(), version = "1.8.10", weekId = cme.weekId, week = i <= activeOthers and 150 or 20 }
    end
    C:Slash("challenges")
    local goal
    for _, o in ipairs(C.objects) do
        local t = type(o._text) == "string" and strip(o._text) or ""
        local g = t:match("^Bronze ([%d,]+)")
        if g then goal = tonumber((g:gsub(",", ""))) end
    end
    C:Slash("")
    C.offline = true
    return goal
end
local g = Bronze(30, 4, 200)
check(g == 12500, "30 on the leaderboard, 5 of them active: sized for 5 (Bronze " .. tostring(g) .. ")")
g = Bronze(30, 19, 200)
check(g == 37500, "20 active: the first 10 in full, the next 10 for half (Bronze " .. tostring(g) .. ")")
g = Bronze(12, 0, 200)
check(g == 7500, "only you active among 12: still sized for 3 (Bronze " .. tostring(g) .. ")")
g = Bronze(2, 0, 20)
check(g == 5000, "two friends, nobody active yet: sized for 2 (Bronze " .. tostring(g) .. ")")

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
