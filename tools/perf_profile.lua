-- Where the addon's own time and garbage go at 60 frames a second (the
-- simulator's own work left out): every OnUpdate script, timer and the jump
-- hook is wrapped and measured, by where in JumpCounter.lua it's defined.
-- One minute standing still, one minute jumping and spinning, with a big
-- leaderboard and a friend jumping too.
local Sim = ...
local N = tonumber(Sim.perfN) or 300
local out = {}
local function log(s) table.insert(out, s) end

local stats = {}
local function wrap(fn, label)
    if type(fn) ~= "function" then return fn end
    local info = debug.getinfo(fn, "S")
    local key = label .. " " .. (info.short_src or "?") .. ":" .. (info.linedefined or 0)
    return function(...)
        local s = stats[key]
        if not s then s = { calls = 0, ms = 0, kb = 0 }; stats[key] = s end
        local m0, t0 = collectgarbage("count"), os.clock()
        local r1, r2 = fn(...)
        s.ms = s.ms + (os.clock() - t0) * 1000
        s.kb = s.kb + math.max(0, collectgarbage("count") - m0)
        s.calls = s.calls + 1
        return r1, r2
    end
end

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

-- Wrap what A runs: OnUpdate scripts (already made), new timers, jumps,
-- incoming messages.
for _, f in ipairs(A.frames) do
    local u = f._scripts.OnUpdate
    if u then f._scripts.OnUpdate = wrap(u, "OnUpdate") end
end
local After, Ticker = e.C_Timer.After, e.C_Timer.NewTicker
e.C_Timer.After = function(d, fn) return After(d, wrap(fn, "After")) end
e.C_Timer.NewTicker = function(d, fn, n) return Ticker(d, wrap(fn, "Ticker"), n) end
A.jumpHook = wrap(A.jumpHook, "jump")
local Fire = A.Fire
function A:Fire(ev, ...)
    if ev == "CHAT_MSG_ADDON" or ev == "BN_CHAT_MSG_ADDON" then
        return wrap(function(...) return Fire(self, ev, ...) end, "message")(...)
    end
    return Fire(self, ev, ...)
end

local DT = 1 / 60
local function Frames(sec, jumping)
    local t, nextJump = 0, 0
    while t < sec do
        -- Land first, then jump again a moment after landing.
        for _, c in ipairs({ A, B }) do
            if c.falling then
                c.facing = (c.facing + 2 * math.pi * DT / 0.82) % (2 * math.pi)
                c.north = c.north + 7 * DT
                if t >= c.landAt then c.falling = false end
            end
        end
        if jumping and t >= nextJump then
            for _, c in ipairs({ A, B }) do c:Jump(); c.falling = true; c.landAt = t + 0.82 end
            nextJump = t + 0.86
        end
        Sim.Advance(DT, DT)
        t = t + DT
    end
end

local function report(label, sec)
    local list, ms, kb = {}, 0, 0
    for k, s in pairs(stats) do
        table.insert(list, { k = k, s = s })
        ms, kb = ms + s.ms, kb + s.kb
    end
    table.sort(list, function(a, b) return a.s.kb > b.s.kb end)
    log(("%s: %.3f ms of work and %.1f KB of garbage per second in all"):format(label, ms / sec, kb / sec))
    for i = 1, math.min(8, #list) do
        local s = list[i].s
        log(("   %-34s %6d calls  %7.3f ms/s  %6.2f KB/s"):format(list[i].k, s.calls, s.ms / sec, s.kb / sec))
    end
    stats = {}
end

collectgarbage("stop")
local jumps0 = e.JumpCounterDB.account.session.jumps or 0
Frames(60, false)
report("standing still, 1 minute", 60)
Frames(60, true)
report("jumping and spinning, 1 minute", 60)
log(("jumps counted for Zivv: %d"):format((e.JumpCounterDB.account.session.jumps or 0) - jumps0))
collectgarbage("restart")
log("errors: " .. #Sim.errors)
for i, err in ipairs(Sim.errors) do if i <= 3 then log("  " .. err) end end
return table.concat(out, "\n")
