-- Daily challenges and prestige at level 100.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function find(c, pat)
    for _, p in ipairs(c.prints) do if strip(p):find(pat) then return strip(p) end end
end
local function count(c, pat)
    local n = 0
    for _, p in ipairs(c.prints) do if strip(p):find(pat) then n = n + 1 end end
    return n
end

-- Start right after a full hour and a few hours before the daily reset.
local now = Sim.base + Sim.now
Sim.Advance(86400 - now % 86400 - 6 * 3600 + 5, 600)

-- Zivv has 9 stars from the old rules and 90,000 XP from dailies (kept as
-- they are - only challenge XP is halved): recalculated to 4 stars
-- (4 x 20,493 = 81,972).
local saved = { account = { id = "zivvacct", prestige = 9, challengeXP = 0, dailyXP = 90000, done = {}, stats = {} },
    chars = {}, peers = {}, ui = {}, settings = {} }
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1, version = "1.8.2",
    saved = saved })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-B", bnet = 2, version = "1.8.2" })
-- Everything counts for every kind of daily: mounted, in combat, resting,
-- in a dungeon, swimming, and a new zone every few jumps.
local zone = 0
for _, c in ipairs({ A, B }) do
    local e = c.env
    e.IsMounted = function() return true end
    e.UnitAffectingCombat = function() return true end
    e.IsResting = function() return true end
    e.IsInInstance = function() return true, "party" end
    e.C_Map = { GetBestMapForUnit = function() zone = zone + 1 return 1400 + math.floor(zone / 5) % 20 end }
end
-- Swimming: every jump is a surface hop - pressed in the water, then out of
-- it (1.8.5: a press in the water only counts once you leave the water).
local function Hop(c)
    c.swimming, c.falling = true, false
    c:Jump()
    c.swimming, c.falling = false, true
end
for _, c in ipairs({ A, B }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 1)

check(find(A, "Today's challenges") == nil, "the day's challenges are not posted in chat")

-- Prestige: 4 old stars keep their old price.
local acctA = A.env.JumpCounterDB.account
check(acctA.prestige == 4 and acctA.prestigeSpent == 4 * 20493,
    "stars recalculated from total XP (" .. tostring(acctA.prestige) .. ", " .. tostring(acctA.prestigeSpent) .. ")")
check(find(A, "Prestige has been rebalanced") ~= nil, "Zivv is told about the recalculation")
A:Slash("prestige")
check(find(A, "level 100") ~= nil, "prestige now needs level 100")

-- 3,100 jumps in one go (about 41 minutes).
for i = 1, 3100 do Hop(A); Hop(B); Sim.Advance(0.8, 0.2) end
Sim.Advance(60, 1)
check(count(A, "Daily challenge complete") == 3, "all three dailies complete (" .. count(A, "Daily challenge complete") .. ")")
check(acctA.dailyXP == 90850, "+850 XP from dailies (" .. tostring(acctA.dailyXP) .. ")")
check(acctA.dailyDone == 3, "3 dailies counted")
check(acctA.stats.perfectDays == 1, "1.8.7: all three on one day is a perfect day (" .. tostring(acctA.stats.perfectDays) .. ")")
check(find(A, "Challenge complete: Perfect Day") ~= nil or find(A, "challenges complete") ~= nil, "...which completes a challenge")
local doneA, doneB = {}, {}
for _, p in ipairs(A.prints) do local t = strip(p):match("Daily challenge complete (.*) %(%+") if t then table.insert(doneA, t) end end
for _, p in ipairs(B.prints) do local t = strip(p):match("Daily challenge complete (.*) %(%+") if t then table.insert(doneB, t) end end
table.sort(doneA); table.sort(doneB)
table.insert(out, "today: " .. table.concat(doneA, " | "))
check(#doneA == 3 and table.concat(doneA, "|") == table.concat(doneB, "|"), "everyone gets the same three")
-- Lo sees Zivv's spent prestige XP.
local zAtLo
for _, d in pairs(B.env.JumpCounterDB.peers) do if d.display == "Zivv Gg" then zAtLo = d end end
check(zAtLo and zAtLo.prestigeSpent == 4 * 20493, "friends get the XP spent on stars")

-- Next day: fresh challenges, nothing done yet.
A.prints = {}
Sim.Advance(7 * 3600, 600)
Hop(A); Sim.Advance(1, 0.2)
local doneToday = 0
for _ in pairs(acctA.daily.done) do doneToday = doneToday + 1 end
check(doneToday == 0, "the next day starts with nothing done")
check(acctA.stats.perfectDays == 1, "still one perfect day")
check(acctA.dailyXP == 90850, "yesterday's XP is kept")
-- The window shows them.
A:Slash("challenges")
local main = A.env.JumpCounterMain
check(pcall(main.Refresh, main), "Challenges tab with dailies refreshes")
A:Slash("")
A.env.JumpCounterDB.ui.mainTab = "overview"
main:Hide(); main:Show()
check(pcall(main.Refresh, main), "Overview refreshes")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 4 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
