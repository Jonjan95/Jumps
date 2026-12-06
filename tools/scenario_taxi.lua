-- Scenario: a player on a flight path must not be pulled into a duel.
local Sim = ...
local out = {}
local function log(s) table.insert(out, s) end
local function check(cond, what) log((cond and "PASS  " or "FAIL  ") .. what) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|c%u+", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function printed(c, pat)
    for _, p in ipairs(c.prints) do if strip(p):find(pat) then return true end end
    return false
end

local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "Player-1-A", bnet = 101, class = "PALADIN" })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "Player-1-B", bnet = 102, class = "HUNTER" })
for _, c in ipairs({ A, B }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)            -- login scores out first
for i = 1, 10 do A:Jump(); B:Jump(); Sim.Advance(0.9, 0.1) end
Sim.Advance(60, 0.5)

-- Lo Oz is on a flight path: Zivv's invite is not accepted.
B.onTaxi = true
A.prints, B.prints = {}, {}
A:Slash("duel")
check(printed(A, "Challenging"), "Zivv invites Lo Oz")
Sim.Advance(20, 0.5)
check(not printed(B, "JUMP DUEL"), "Lo Oz on a flight path gets no duel")
check(printed(A, "Lo Oz is on a flight path"), "Zivv is told exactly why: Lo is on a flight path")

-- Zivv on a flight path never starts a random duel.
A.onTaxi, B.onTaxi = true, false
A.prints, B.prints = {}, {}
local env = A.env
local oldRandom = env.math.random
env.math.random = function(n) if n then return 1 end return 0 end   -- force a roll
Sim.Advance(5 * 60, 1)
env.math.random = oldRandom
check(not printed(A, "JUMP DUEL") and not printed(B, "JUMP DUEL"), "no random duel while Zivv flies")

-- Landed: duels work again.
A.onTaxi = false
A.prints, B.prints = {}, {}
for i = 1, 4 do A:Jump(); B:Jump(); Sim.Advance(0.9, 0.1) end
Sim.Advance(35, 0.5)
A:Slash("duel")
Sim.Advance(2, 0.1)
check(printed(B, "JUMP DUEL"), "after landing the duel starts")
check(#Sim.errors == 0, "no Lua errors")
for _, e in ipairs(Sim.errors) do log("ERR " .. e) end
return table.concat(out, "\n")
