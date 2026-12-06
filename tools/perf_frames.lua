-- Performance at 60 frames a second, with a big leaderboard: one minute of
-- standing still, one minute of jumping (a full jump every 0.82 s, spinning
-- with the mouse), and one minute in a duel. Work and garbage per second.
local Sim = ...
local N = tonumber(Sim.perfN) or 300
local out = {}
local function log(s) table.insert(out, s) end

local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "Player-1-A", bnet = 101 })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "Player-1-B", bnet = 102 })
A.facing, A.north, A.west = 0, 100, 100
B.facing, B.north, B.west = 0, 100, 100
A:Fire("PLAYER_LOGIN")
B:Fire("PLAYER_LOGIN")
Sim.Advance(20, 0.5)
local e = A.env
local now = e.time()
local hid = math.floor(e.GetServerTime() / 3600)
for i = 1, N do
    e.JumpCounterDB.peers[("Player%d-Realm"):format(i)] = {
        acct = ("acct%06d"):format(i), display = ("Player%d Name"):format(i), total = 1000 + i * 37,
        class = "MAGE", faction = "A", weekId = 1, week = i, deaths = i, charLevel = 60, xp = 5000 + i,
        challenges = 10, prestige = 0, duelWins = 1, version = "1.8.13", seen = now - i, hops = 1, via = "RELAY",
        hourId = hid, hour = i % 50, combo = i,
    }
end

local DT = 1 / 60
local function Frames(sec, jumping, who)
    local t, nextJump = 0, 0
    while t < sec do
        -- Land first, then jump again a moment after landing.
        for _, c in ipairs(who) do
            if c.falling then
                c.facing = (c.facing + 2 * math.pi * DT / 0.82) % (2 * math.pi)
                c.north = c.north + 7 * DT
                if t >= c.landAt then c.falling = false end
            end
        end
        if jumping and t >= nextJump then
            for _, c in ipairs(who) do c:Jump(); c.falling = true; c.landAt = t + 0.82 end
            nextJump = t + 0.86
        end
        Sim.Advance(DT, DT)
        t = t + DT
    end
end

local function measure(label, sec, fn)
    collectgarbage("collect")
    collectgarbage("stop")
    local mem0 = collectgarbage("count")
    local t0 = os.clock()
    fn()
    local cpu = (os.clock() - t0) * 1000 / sec
    local kb = (collectgarbage("count") - mem0) / sec
    collectgarbage("restart")
    log(("%-28s %6.2f ms of work and %6.1f KB of garbage per second (both players)"):format(label, cpu, kb))
end

measure("standing still", 60, function() Frames(60, false, { A, B }) end)
measure("jumping and spinning", 60, function() Frames(60, true, { A, B }) end)
A:Slash("duel")
Sim.Advance(16, 0.5)
measure("in a duel, jumping", 30, function() Frames(30, true, { A, B }) end)
log("errors: " .. #Sim.errors)
for i, err in ipairs(Sim.errors) do if i <= 3 then log("  " .. err) end end
return table.concat(out, "\n")
