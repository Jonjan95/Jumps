-- The stats behind the 1.8.7 challenges: best hour, hours of the day,
-- indoors, different dungeons, time in the air, overtakes, players on the
-- leaderboard and the highest jump level.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function Said(c, text)
    for _, p in ipairs(c.prints) do if strip(p):find(text, 1, true) then return true end end
end
local function keys(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end
local function xpTo(level) local x = 0 for l = 1, level - 1 do x = x + 60 + 3 * (l - 1) end return x end

-- Zivv is already past jump level 50 (XP from dailies) when the update arrives.
local saved = { account = { id = "zacct", prestigeModel = 3, challengeXP = 0, dailyXP = xpTo(52), done = {}, stats = {} },
    chars = {}, peers = {}, ui = {}, settings = {} }
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1, saved = saved })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-B", bnet = 2 })
for _, c in ipairs({ A, B }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 1)
local st = A.env.JumpCounterDB.account.stats
local done = A.env.JumpCounterDB.account.done
check(st.bestLevel == 52 and done.level1 ~= nil and done.level2 == nil,
    ("already level 52: \"reach jump level 50\" is done at once (%s)"):format(tostring(st.bestLevel)))

-- Lo gets 10 jumps ahead; Zivv passes with the overtake message turned off.
for _ = 1, 10 do B:Jump(); Sim.Advance(0.7, 0.1) end
-- (Lo passing Zivv starts the 10-minute pause on overtakes between the two)
Sim.Advance(11 * 60, 1)
A.env.JumpCounterDB.settings.overtakes = false
A.env.IsIndoors = function() return true end
for _ = 1, 15 do A:Jump(); Sim.Advance(0.7, 0.1) end
check(st.overtakes == 1 and not Said(A, "You passed"), "passing Lo is counted even with the message off (" .. tostring(st.overtakes) .. ")")
check(st.bestHour == 15, "best hour: 15 (" .. tostring(st.bestHour) .. ")")
check(keys(st.hours) == 1, "one hour of the day so far")
check(st.indoors == 15, "15 jumps indoors (" .. tostring(st.indoors) .. ")")

-- Two different dungeons.
A.env.IsIndoors = function() return false end
A.env.IsInInstance = function() return true, "party" end
A.env.GetInstanceInfo = function() return "The Deadmines" end
for _ = 1, 3 do A:Jump(); Sim.Advance(0.7, 0.1) end
A.env.GetInstanceInfo = function() return "The Stockade" end
for _ = 1, 3 do A:Jump(); Sim.Advance(0.7, 0.1) end
A.env.IsInInstance = function() return false, "none" end
check(keys(st.instances) == 2 and st.indoors == 15, "two different dungeons (" .. keys(st.instances) .. ")")

-- A later hour of the day (the simulator's clock doesn't move the time of day).
local realDate = A.env.date
A.env.date = function(f, t)
    if f == "%H" and not t then return ("%02d"):format((tonumber(realDate("%H")) + 3) % 24) end
    return realDate(f, t)
end
A:Jump(); Sim.Advance(0.7, 0.1)
A.env.date = realDate
check(keys(st.hours) == 2, "a second hour of the day (" .. keys(st.hours) .. ")")

-- Time in the air: a normal jump, then a long fall, then one that kills.
local function Fall(seconds)
    A:Jump()
    A.falling = true
    Sim.Advance(seconds, 0.05)
    A.falling = false
    Sim.Advance(0.5, 0.05)
end
Fall(0.8)
check(st.bestAir > 0.7 and st.bestAir < 1 and done.air1 == nil, ("a normal jump: %.2f s, no challenge"):format(st.bestAir))
Fall(2.6)
check(st.bestAir > 2.5 and st.bestAir < 2.8 and done.air1 ~= nil and done.air2 == nil,
    ("2.6 s in the air completes the first one (%.2f s)"):format(st.bestAir))
check(Said(A, "Challenge complete: Hang Time"), "...with its message")
A.env.UnitIsDeadOrGhost = function() return true end
Fall(6)
check(st.bestAir < 2.8 and done.air2 == nil, ("landing dead after 6 s doesn't count (%.2f s)"):format(st.bestAir))
A.env.UnitIsDeadOrGhost = function() return false end
-- Flying off doesn't count as air time.
A:Jump(); A.falling = true; Sim.Advance(1, 0.05)
A.env.IsFlying = function() return true end
Sim.Advance(8, 0.05)
A.env.IsFlying = function() return false end
A.falling = false
Sim.Advance(1, 0.05)
check(st.bestAir < 2.8, ("taking off on a flying mount isn't air time (%.2f s)"):format(st.bestAir))

-- Players on the leaderboard.
check(keys(A.env.JumpCounterDB.peers) == 1 and done.crowd1 == nil, "1 other player: not a crowd yet")
local db = A.env.JumpCounterDB
for i = 1, 9 do
    db.peers["Peer" .. i .. "-Realm"] = { total = 1, class = "MAGE", display = "Peer" .. i, acct = "p" .. i, seen = os.time() }
end
A:Jump(); Sim.Advance(0.7, 0.1)
check(done.crowd1 ~= nil and done.crowd2 == nil, "10 other players completes the first crowd challenge")

-- 1.8.10: dead and not released, the jump key does nothing in the game - no
-- jumps are counted. As a ghost you really jump, and those count.
local function Total() local n = 0 for _, ch in pairs(A.env.JumpCounterDB.chars) do n = n + (ch.total or 0) end return n end
local before = Total()
A.env.UnitIsDead = function() return true end
for _ = 1, 20 do A:Jump(); Sim.Advance(0.6, 0.1) end
check(Total() == before, ("lying dead, 20 presses: nothing counted (%d)"):format(Total() - before))
A.env.UnitIsDead = function() return false end
A.env.UnitIsGhost = function() return true end
for _ = 1, 5 do Fall(0.7) end
check(Total() == before + 5, ("as a ghost, 5 jumps: all counted (%d)"):format(Total() - before))
A.env.UnitIsGhost = function() return false end
for _ = 1, 3 do Fall(0.7) end
check(Total() == before + 8, "alive again: jumps count as usual")

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
