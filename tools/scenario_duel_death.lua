-- Duels go on when you die (1.8.4): dying in the countdown or the duel
-- doesn't cancel anything, the window stays up, jumps as a ghost count, and
-- the result is normal. A duel can also start while you're dead. 30 s duels.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function printed(c, pat)
    for _, p in ipairs(c.prints) do if strip(p):find(pat) then return true end end
    return false
end
local Z = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-Z", bnet = 1, version = "1.8.13" })
local L = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-L", bnet = 2, version = "1.8.13" })
for _, c in ipairs({ Z, L }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)
local z, l = Z.env.JumpCounterDB.account, L.env.JumpCounterDB.account
local function shown(c) return c.env.JumpCounterDuelFrame and c.env.JumpCounterDuelFrame:IsShown() end
local function dead(c, yes) c.env.UnitIsDeadOrGhost = yes and function() return true end or nil end

-- dieAt: seconds after the invite (15 s countdown, then 30 s of jumping).
-- Lo jumps faster than Zivv the whole time - also as a ghost after dying.
local function duel(dieAt, startDead)
    z.duelPoints, l.duelPoints = 300, 300
    Z.prints, L.prints = {}, {}
    for i = 1, 5 do Z:Jump(); L:Jump(); Sim.Advance(0.9, 0.1) end
    Sim.Advance(40, 0.5)
    if startDead then dead(L, true); L:Fire("PLAYER_DEAD") end
    Z:Slash("duel")
    local hidden, t = 0, 0
    while t < 15 + 30 + 40 do
        if dieAt and math.abs(t - dieAt) < 0.05 then dead(L, true); L:Fire("PLAYER_DEAD") end
        if t > 15 and t < 45 then
            local tick = math.floor(t * 10 + 0.5)
            if tick % 12 == 0 then Z:Jump() end
            if tick % 9 == 0 then L:Jump() end
        end
        -- (the windows open within a second of the invite, once both addons agreed)
        if t > 2 and t < 45 and (not shown(Z) or not shown(L)) then hidden = hidden + 1 end
        Sim.Advance(0.1, 0.1)
        t = t + 0.1
    end
    dead(L, false)
    Sim.Advance(31 * 60, 30)
    return hidden
end

-- 1. Lo dies 1 second before the start, keeps jumping as a ghost and wins.
local hidden = duel(14)
check(printed(Z, "Most jumps in 30 seconds wins"), "duels last 30 seconds")
check(hidden == 0, "the duel window stays up for both the whole time (hidden " .. hidden .. "x)")
check(not printed(L, "cancelled") and not printed(Z, "cancelled"), "nothing is cancelled")
check(printed(L, "You won the jump duel"), "Lo's jumps as a ghost count - Lo wins")
check(l.duelPoints == 316 and z.duelPoints == 284, ("a normal result: Lo +16, Zivv -16 (%d / %d)"):format(l.duelPoints, z.duelPoints))

-- 2. Lo dies halfway through and keeps going.
hidden = duel(30)
check(hidden == 0 and printed(L, "You won the jump duel"), "died mid-duel: the duel goes on, Lo still wins")

-- 3. Lo is already dead when Zivv challenges: the duel still happens.
hidden = duel(nil, true)
check(printed(L, "JUMP DUEL vs Zivv"), "a duel can start while you're dead")
check(not printed(Z, "is dead") and printed(L, "You won the jump duel"), "...and is played normally")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
