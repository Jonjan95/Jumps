-- 1.8.13: a duel that ends level goes to whoever reached that score first.
-- Without that information (an older version) it stays a draw.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function printed(c, pat)
    for _, p in ipairs(c.prints) do if strip(p):find(pat) then return true end end
    return false
end
local Z = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-Z", bnet = 1 })
local L = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-L", bnet = 2 })
local W = Sim.NewClient({ name = "Watcher", fullName = "Watcher Wu", guild = "G", guid = "P-W", bnet = 3 })
for _, c in ipairs({ Z, L, W }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)
W.env.JumpCounterDB.settings.duels = false
local z, l = Z.env.JumpCounterDB.account, L.env.JumpCounterDB.account

-- Both jump 20 times, 0.9 s apart; Lo starts `lag` seconds after Zivv.
local function duel(lag)
    for _, c in ipairs({ Z, L, W }) do c.prints = {} end
    z.duelPoints, l.duelPoints = 300, 300
    for i = 1, 5 do Z:Jump(); L:Jump(); Sim.Advance(0.9, 0.1) end
    Sim.Advance(40, 0.5)
    Z:Slash("duel")
    local t, zn, ln = 0, 0, 0
    while t < 15 + 30 + 20 do
        if t > 16 and t < 44 then
            if zn < 20 and t >= 16 + zn * 0.9 - 0.001 then Z:Jump(); zn = zn + 1 end
            if ln < 20 and t >= 16 + lag + ln * 0.9 - 0.001 then L:Jump(); ln = ln + 1 end
        end
        Sim.Advance(0.1, 0.1)
        t = t + 0.1
    end
    Sim.Advance(60, 1)
end

duel(2)
check(printed(Z, "You won the jump duel against Lo Oz, 20 %- 20 %- you got there first"),
    "level at 20 - 20: Zivv, who got there first, wins")
check(printed(L, "Zivv Gg won the jump duel, 20 %- 20 %- they got there first"), "...and Lo is told the same")
check(z.duelPoints == 316 and l.duelPoints == 284, ("a normal win and loss in duel points (%d / %d)"):format(z.duelPoints, l.duelPoints))
check((z.duelDraws or 0) == 0 and (l.duelDraws or 0) == 0, "no draw is recorded")
check(printed(W, "Jump duel: Zivv Gg beat Lo Oz, 20 %- 20 %- got there first"), "others see who got there first")

-- The other way round.
Sim.Advance(31 * 60, 30)
duel(-0)   -- same moment: stays a draw
check(printed(Z, "is a draw, 20 %- 20") and printed(L, "is a draw, 20 %- 20"), "reached at the same moment: a draw")

-- An opponent that doesn't say when (older version): a draw as before.
Sim.Advance(31 * 60, 30)
do
    local send = L.env.C_ChatInfo.SendAddonMessage
    L.env.C_ChatInfo.SendAddonMessage = function(pfx, msg, ch, tgt)
        msg = msg:gsub("^(DF:[^:]*:[^:]*:[^:]*:[^:]*:%d+):%d*$", "%1")
        return send(pfx, msg, ch, tgt)
    end
end
duel(2)
check(printed(Z, "is a draw, 20 %- 20"), "no time from the opponent: a draw")

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
