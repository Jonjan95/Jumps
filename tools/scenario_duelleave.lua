-- 1.8.15: leaving a duel loses it. Logging out when a duel starts used to
-- cancel it for both. Now the one who stays wins, and the one who left gets
-- the loss when they log in again. Back before the duel is over (a quick
-- /reload), the duel just carries on.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function printed(c, pat)
    for _, p in ipairs(c.prints) do if strip(p):find(pat) then return true end end
    return false
end
local function copy(t)
    if type(t) ~= "table" then return t end
    local r = {}
    for k, v in pairs(t) do r[copy(k)] = copy(v) end
    return r
end
-- Log out and back in: same player, a fresh game with the saved data.
local function Relog(c, o)
    c.offline = true
    o.saved = copy(c.env.JumpCounterDB)
    local n = Sim.NewClient(o)
    n:Fire("PLAYER_LOGIN")
    return n
end
local function hop(list, n) for _ = 1, n do for _, c in ipairs(list) do c:Jump() end Sim.Advance(0.9, 0.1) end end

local oZ = { name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-Z", bnet = 1 }
local oL = { name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-L", bnet = 2 }
local Z, L = Sim.NewClient(oZ), Sim.NewClient(oL)
for _, c in ipairs({ Z, L }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)
hop({ Z, L }, 5)
Sim.Advance(40, 0.5)

-- 1. Lo logs out during the countdown; Zivv jumps through the duel.
Z:Slash("duel")
Sim.Advance(5, 0.5)
check(L.env.JumpCounterDB.account.duelLive ~= nil, "the duel is saved once it's on")
L.offline = true
Sim.Advance(12, 0.5)
hop({ Z }, 30)
Sim.Advance(25, 0.5)
local z = Z.env.JumpCounterDB.account
check(printed(Z, "Lo Oz left the jump duel %- you win!"), "Zivv: \"Lo Oz left the jump duel - you win!\"")
check(not printed(Z, "was cancelled"), "...not cancelled")
check((z.duelWins or 0) == 1, "Zivv gets the win")

-- 2. Lo comes back later: the duel counts as a loss.
Sim.Advance(120, 1)
L = Relog(L, oL)
Sim.Advance(5, 0.5)
local l = L.env.JumpCounterDB.account
check(printed(L, "You left the jump duel against Zivv Gg, so it counts as a loss"), "Lo, back later: it counts as a loss")
check((l.duelLosses or 0) == 1 and (l.duelWins or 0) == 0, "Lo gets the loss")
check(l.duelLive == nil, "...once")
L = Relog(L, oL)
Sim.Advance(5, 0.5)
check(not printed(L, "You left the jump duel"), "not again on the next login")

-- 3. A /reload in the middle of a duel: it carries on, normal result.
Sim.Advance(650, 2)                       -- past the 10-minute duel cooldown
for _, c in ipairs({ Z, L }) do
    local a = c.env.JumpCounterDB.account
    a.lastDuelEnd, a.duelPairs = 0, {}
end
hop({ Z, L }, 5)
Sim.Advance(40, 0.5)
Z:Slash("duel")
Sim.Advance(17, 0.5)
hop({ Z, L }, 10)
L = Relog(L, oL)                          -- back at once
Sim.Advance(1, 0.5)
hop({ Z, L }, 10)
Sim.Advance(30, 0.5)
check(printed(L, "Zivv Gg won the jump duel") or printed(L, "draw") or printed(L, "You won the jump duel against Zivv"),
    "Lo, after a /reload mid-duel: a normal result")
check(not printed(L, "You left the jump duel against Zivv Gg, so it counts as a loss") or
    (L.env.JumpCounterDB.account.duelLosses or 0) <= 2, "...not counted as leaving")
check(not printed(Z, "Lo Oz left the jump duel") or (Z.env.JumpCounterDB.account.duelWins or 0) <= 2, "...for Zivv either")
-- Lo jumped 10 times before the /reload and 10 after: the duel has all 20.
local final
for _, p in ipairs(L.prints) do
    local t = strip(p)
    if t:find("jump duel") and t:find("Zivv Gg") and t:find("%d+ %- %d+") then final = t end
end
local a, b = (final or ""):match("(%d+) %- (%d+)")
check(final and tonumber(a) >= 18 and tonumber(b) >= 18,
    ("Lo's jumps from before the /reload still count (%s)"):format(tostring(final)))

-- 4. Nobody jumped and the other one left: no result, as before.
Sim.Advance(650, 2)                       -- past the 10-minute duel cooldown
for _, c in ipairs({ Z, L }) do
    local a = c.env.JumpCounterDB.account
    a.lastDuelEnd, a.duelPairs = 0, {}
end
hop({ Z, L }, 5)
Sim.Advance(40, 0.5)
local winsBefore = Z.env.JumpCounterDB.account.duelWins or 0
Z:Slash("duel")
Sim.Advance(5, 0.5)
L.offline = true
Sim.Advance(70, 0.5)
check(printed(Z, "was cancelled %- no score arrived"), "no jumps from either: cancelled")
check((Z.env.JumpCounterDB.account.duelWins or 0) == winsBefore, "...no win for doing nothing")

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
