-- /jumps duel can't be used to farm duels: 30-minute cooldown on both
-- sides, also after /reload.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function printed(c, pat)
    for _, p in ipairs(c.prints) do if p:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):find(pat) then return true end end
    return false
end
local function jumps(list, n) for i = 1, n do for _, c in ipairs(list) do c:Jump() end Sim.Advance(0.9, 0.1) end end

local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1, version = "1.8.13" })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-B", bnet = 2, version = "1.8.13" })
for _, c in ipairs({ A, B }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)
jumps({ A, B }, 5)
Sim.Advance(40, 0.5)

-- First duel.
A:Slash("duel")
Sim.Advance(17, 0.5)
jumps({ A, B }, 70)
Sim.Advance(40, 0.5)
check((A.env.JumpCounterDB.account.duelWins or 0) + (A.env.JumpCounterDB.account.duelLosses or 0)
    + (A.env.JumpCounterDB.account.duelDraws or 0) == 1, "first duel played")

-- Right away again: blocked for both.
jumps({ A, B }, 5)
Sim.Advance(40, 0.5)
A.prints, B.prints = {}, {}
A:Slash("duel")
check(printed(A, "you can duel again in %d+ min"), "Zivv can't start another duel right away")
B:Slash("duel")
check(printed(B, "you can duel again in %d+ min"), "Lo can't either")

-- /reload doesn't reset it: restart Zivv's game with the same save.
A.offline = true
local saved = A.env.JumpCounterDB
A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1, gameAccountID = 11,
    version = "1.8.13", saved = saved })
A:Fire("PLAYER_LOGIN")
Sim.Advance(20, 0.5)
A.prints = {}
A:Slash("duel")
check(printed(A, "you can duel again"), "still blocked after /reload")

-- A third player who hasn't dueled can't pull them in either.
local C = Sim.NewClient({ name = "Kort", fullName = "Kort Slutningo", guild = "G", guid = "P-C", bnet = 3, version = "1.8.13" })
C:Fire("PLAYER_LOGIN")
Sim.Advance(40, 0.5)
jumps({ A, B, C }, 40)
Sim.Advance(40, 0.5)
C.prints = {}
C:Slash("duel")
Sim.Advance(20, 0.5)
check(printed(C, "just had a duel %- they can duel again in %d+ min"), "Kort is told exactly why: they just had a duel")
check(not printed(A, "JUMP DUEL") and not printed(B, "JUMP DUEL"), "no duel started with Zivv or Lo")

-- 11 minutes after the duel: Zivv can duel someone else (Kort), but not Lo.
Sim.Advance(8 * 60, 5)
for i = 1, 40 do A:Jump(); C:Jump(); B:Jump(); Sim.Advance(0.9, 0.1) end
Sim.Advance(40, 0.5)
A.prints = {}
A:Slash("duel")
check(printed(A, "Challenging Kort"), "after 10 minutes Zivv can duel someone else")
Sim.Advance(17, 0.5)
for i = 1, 66 do A:Jump(); C:Jump(); Sim.Advance(0.9, 0.1) end
Sim.Advance(40, 0.5)
-- 11 more minutes: Kort and Lo both dueled Zivv... Lo's pair cooldown with Zivv is still on.
Sim.Advance(11 * 60, 5)
for i = 1, 40 do A:Jump(); B:Jump(); Sim.Advance(0.9, 0.1) end
Sim.Advance(40, 0.5)
local sinceFirst = A.env.time()
A.prints = {}
A:Slash("duel")
check(printed(A, "You dueled them recently.*Lo Oz %(%d+ min%)"), "not Lo again within 30 minutes - and Zivv is told")
-- 31 minutes after the first duel it works again.
Sim.Advance(12 * 60, 5)
for i = 1, 40 do A:Jump(); B:Jump(); Sim.Advance(0.9, 0.1) end
Sim.Advance(40, 0.5)
A.prints = {}
A:Slash("duel")
check(printed(A, "Challenging Lo"), "after 30 minutes Zivv can duel Lo again")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
