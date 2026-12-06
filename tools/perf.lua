-- Performance: one player with a big leaderboard (N known players, most of
-- them passed along by friends), measuring the work per jump, per incoming
-- score, per burst of passed-along scores, and per crown check.
local Sim = ...
local N = tonumber(Sim.perfN) or 300
local out = {}
local function log(s) table.insert(out, s) end

local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "Player-1-A", bnet = 101, class = "PALADIN" })
A:Fire("PLAYER_LOGIN")
Sim.Advance(20, 0.5)
local e = A.env
local now = e.time()
local hid = math.floor(e.GetServerTime() / 3600)
local classes = { "WARRIOR", "MAGE", "PRIEST", "ROGUE", "DRUID", "HUNTER", "SHAMAN", "PALADIN", "WARLOCK" }
for i = 1, N do
    local chars = {}
    for j = 1, 4 do chars[j] = ("Alt%d%d=%d"):format(i, j, i * 10 + j) end
    e.JumpCounterDB.peers[("Player%d-Realm"):format(i)] = {
        acct = ("acct%06d"):format(i), display = ("Player%d Name"):format(i), total = 1000 + i * 37,
        class = classes[i % #classes + 1], faction = (i % 2 == 0) and "A" or "H", weekId = 1, week = i,
        deaths = i, charLevel = 60, xp = 5000 + i, challenges = 10, prestige = 0, duelWins = 1,
        version = "1.8.0", seen = now - i, hops = (i > 20) and 1 or 0, via = (i > 20) and "RELAY" or "GUILD",
        characters = table.concat(chars, ","), hourId = hid, hour = i % 50,
    }
end

local function ms(fn, reps)
    collectgarbage("collect")
    local mem0 = collectgarbage("count")
    local t0 = os.clock()
    for _ = 1, reps do fn() end
    local dt = (os.clock() - t0) * 1000 / reps
    local kb = (collectgarbage("count") - mem0) / reps
    return dt, kb
end

local function deliver(msg)
    A:Fire("CHAT_MSG_ADDON", "JumpCounter", msg, "GUILD", "Player7-Realm")
end
local scoreMsg = ("T:1300:MAGE:1.8.0:Player7-Realm:Player7 Name:1:7:Player-7:7:60:5007:10::0:acct000007:Alt71=71:1:A:0:0:%d:9:0"):format(hid)

local results = {}
local ti, kbi = ms(function() Sim.Advance(0.8, 0.8) end, 50)
log(("0.8 s of time, no jump:   %.3f ms, %.1f KB garbage"):format(ti, kbi))
local t, kb = ms(function() A:Jump(); Sim.Advance(0.8, 0.8) end, 50)
log(("per jump:                 %.3f ms, %.1f KB garbage"):format(t, kb))
local total = 1300
t, kb = ms(function() total = total + 1; deliver(scoreMsg:gsub("^T:1300", "T:" .. total)) end, 50)
log(("per incoming score:       %.3f ms, %.1f KB garbage"):format(t, kb))
-- A burst of 40 passed-along scores (what one friend sends at once).
local relays = {}
for i = 1, 40 do
    relays[i] = ("R:racct%d:Relay%d-Realm:Relay%d Name:MAGE:A:%d:1:5:1:60:100:2:0:0:0:1.8.0:%d:1:0:0:%d:3:0")
        :format(i, i, i, 500 + i, now, hid)
end
t, kb = ms(function() for i = 1, 40 do deliver(relays[i]) end end, 3)
log(("burst of 40 relays:       %.3f ms, %.1f KB garbage"):format(t, kb))
local ticks = 0
t, kb = ms(function() Sim.Advance(5, 5) end, 20)
log(("per 5 s of idle time:     %.3f ms, %.1f KB garbage (crown check + timers)"):format(t, kb))
log("errors: " .. #Sim.errors)
for i, err in ipairs(Sim.errors) do if i <= 3 then log("  " .. err) end end
return table.concat(out, "\n")
