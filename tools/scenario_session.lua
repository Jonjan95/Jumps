-- "This session" (1.8.8) carries on after a /reload or a quick restart of the
-- game, and starts over when you've been away for more than 10 minutes.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function Session(c) return c.env.JumpCounterDB.account.session.jumps end
local function Jumps(c, n) for _ = 1, n do c:Jump(); Sim.Advance(0.9, 0.1) end end
local n = 0
local function Login(saved)
    n = n + 1
    local c = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1,
        gameAccountID = n, saved = saved })
    c:Fire("PLAYER_LOGIN")
    Sim.Advance(5, 1)
    return c
end

local A = Login()
Jumps(A, 12)
check(Session(A) == 12, "12 jumps this session")

-- /reload: the addon starts again a moment later, with the saved data.
A.offline = true
A = Login(A.env.JumpCounterDB)
check(Session(A) == 12, "after a /reload the session is still 12 (" .. tostring(Session(A)) .. ")")
Jumps(A, 3)
check(Session(A) == 15 and A.env.JumpCounterDB.account.stats.bestSession == 15, "and it goes on: 15, also the best session")

-- Standing still for half an hour, then a restart that takes 5 minutes (an addon update).
Sim.Advance(30 * 60, 5)
A.offline = true
Sim.Advance(5 * 60, 5)
A = Login(A.env.JumpCounterDB)
check(Session(A) == 15, "idle for 30 min, then back 5 min after closing the game: still 15 (" .. tostring(Session(A)) .. ")")

-- Logged out for 20 minutes: a new session.
A.offline = true
Sim.Advance(20 * 60, 5)
A = Login(A.env.JumpCounterDB)
check(Session(A) == 0, "back after 20 minutes: a new session (" .. tostring(Session(A)) .. ")")
Jumps(A, 2)
check(Session(A) == 2 and A.env.JumpCounterDB.account.stats.bestSession == 15, "2 jumps in the new one; the best session stays 15")

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
