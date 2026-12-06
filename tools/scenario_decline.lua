-- /jumps duel when the other player can't: the exact reason comes back, the
-- next player is tried automatically, and players seen finishing a duel are
-- skipped. Plus: an opponent on 1.8.2 (no reasons) still gets the old message.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function printed(c, pat)
    for _, p in ipairs(c.prints) do if strip(p):find(pat) then return true end end
    return false
end
local function hop(list, n) for i = 1, n do for _, c in ipairs(list) do c:Jump() end Sim.Advance(0.9, 0.1) end end

-- 1. Each reason, with only Zivv and Lo around.
local Z = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-Z", bnet = 1, version = "1.8.13" })
local L = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-L", bnet = 2, version = "1.8.13" })
for _, c in ipairs({ Z, L }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)
local e = L.env
local cases = {
    { "off",      function() e.JumpCounterDB.settings.duels = false end, function() e.JumpCounterDB.settings.duels = true end,
      "Lo Oz has jump duels turned off" },
    { "afk",      function() e.UnitIsAFK = function() return true end end, function() e.UnitIsAFK = function() return false end end,
      "Lo Oz is AFK" },
    { "taxi",     function() L.onTaxi = true end, function() L.onTaxi = false end, "Lo Oz is on a flight path" },
    { "vehicle",  function() e.UnitInVehicle = function() return true end end, function() e.UnitInVehicle = nil end,
      "Lo Oz is in a vehicle" },
    { "swim",     function() L.swimming = true end, function() L.swimming = false end, "Lo Oz is swimming" },
    { "cooldown", function() e.JumpCounterDB.account.lastDuelEnd = e.GetServerTime() - 180 end,
      function() e.JumpCounterDB.account.lastDuelEnd = 0 end, "Lo Oz just had a duel %- they can duel again in 7 min" },
    { "pair",     function() e.JumpCounterDB.account.duelPairs = { [Z.env.JumpCounterDB.account.id] = e.GetServerTime() - 600 } end,
      function() e.JumpCounterDB.account.duelPairs = {} end,
      "You and Lo Oz dueled recently %- you can duel each other again in 20 min" },
}
for _, case in ipairs(cases) do
    Sim.Advance(31 * 60, 30)            -- earlier skips and cooldowns are over
    hop({ Z, L }, 5); Sim.Advance(40, 0.5)
    case[2]()
    Z.prints = {}
    Z:Slash("duel")
    Sim.Advance(20, 0.5)
    case[3]()
    check(printed(Z, case[4]), case[1] .. ": \"" .. case[4]:gsub("%%", "") .. "\"")
    check(not printed(Z, "didn't accept"), case[1] .. ": no vague message")
end
check(printed(Z, "Nobody else to duel right now"), "with nobody else around, Zivv is told so")
Sim.Advance(31 * 60, 30)
hop({ Z, L }, 5); Sim.Advance(40, 0.5)
Z.swimming, Z.prints = true, {}
Z:Slash("duel")
check(printed(Z, "can't start a jump duel while swimming"), "swimming Zivv can't start a duel")
Sim.Advance(20, 0.5)
check(not printed(L, "JUMP DUEL"), "...and no invite went out")
Z.swimming = false
Z.offline, L.offline = true, true

-- 2. Lo is AFK, Kort is free: /jumps duel ends up with Kort, never Lo.
local Z2 = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "H", guid = "P-Z2", bnet = 11, version = "1.8.13" })
local L2 = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "H", guid = "P-L2", bnet = 12, version = "1.8.13" })
local K2 = Sim.NewClient({ name = "Kort", fullName = "Kort Slutningo", guild = "H", guid = "P-K2", bnet = 13, version = "1.8.13" })
for _, c in ipairs({ Z2, L2, K2 }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)
hop({ Z2, L2, K2 }, 5); Sim.Advance(40, 0.5)
L2.env.UnitIsAFK = function() return true end
local gotKort = 0
for attempt = 1, 4 do                       -- whichever is picked first, Kort is reached
    Z2.prints, K2.prints = {}, {}
    Z2:Slash("duel")
    Sim.Advance(25, 0.5)
    if printed(K2, "JUMP DUEL vs Zivv") then gotKort = gotKort + 1 end
    check(not printed(L2, "JUMP DUEL"), "attempt " .. attempt .. ": AFK Lo is never pulled in")
    hop({ Z2, K2 }, 66); Sim.Advance(40, 0.5)
    Sim.Advance(31 * 60, 30)
    hop({ Z2, L2, K2 }, 5); Sim.Advance(40, 0.5)
end
check(gotKort == 4, "every /jumps duel reached Kort (" .. gotKort .. " of 4)")
Z2.offline, L2.offline, K2.offline = true, true, true

-- 3. Seen finishing a duel = skipped: Lo and Kort duel, Zivv watches.
local Z3 = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "J", guid = "P-Z3", bnet = 21, version = "1.8.13" })
local L3 = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "J", guid = "P-L3", bnet = 22, version = "1.8.13" })
local K3 = Sim.NewClient({ name = "Kort", fullName = "Kort Slutningo", guild = "J", guid = "P-K3", bnet = 23, version = "1.8.13" })
for _, c in ipairs({ Z3, L3, K3 }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)
hop({ L3, K3 }, 5); Sim.Advance(40, 0.5)
L3:Slash("duel")
Sim.Advance(17, 0.5)
hop({ L3, K3 }, 66); Sim.Advance(40, 0.5)
hop({ Z3, L3, K3 }, 5); Sim.Advance(40, 0.5)
local before = 0
for _, s in pairs(Z3.sentTags) do before = before + s end
Z3.prints = {}
Z3:Slash("duel")
check(printed(Z3, "Nobody to duel right now"), "Zivv doesn't even invite the two who just dueled")
local dq = (Z3.sentTags["GUILD:DQ"] or 0)
check(dq == 0, "no invite was sent")
Z3.offline, L3.offline, K3.offline = true, true, true

-- 4. An opponent on 1.8.2 (doesn't send reasons): the old message, then next.
local Z4 = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "K", guid = "P-Z4", bnet = 31, version = "1.8.13" })
local O4 = Sim.NewClient({ name = "Old", fullName = "Old Timer", guild = "K", guid = "P-O4", bnet = 32, version = "1.8.13",
    source = Sim.read("r182.lua") })
for _, c in ipairs({ Z4, O4 }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)
hop({ Z4, O4 }, 5); Sim.Advance(40, 0.5)
O4.env.UnitIsAFK = function() return true end
Z4.prints = {}
Z4:Slash("duel")
Sim.Advance(25, 0.5)
check(printed(Z4, "didn't accept the duel"), "1.8.2 opponent: the general message")
check(printed(Z4, "Nobody else to duel right now"), "...then the next player is tried")
check(#Sim.errors == 0, "no errors")
for i, err in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. err) end end
return table.concat(out, "\n")
