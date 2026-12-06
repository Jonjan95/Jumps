-- Restore after a reinstall (1.8.16): Akropil's saved data was wiped by a
-- new Windows install. His fresh install gets the numbers a friend's saved
-- copy had (23 Nov), once, with the jumps made since the reinstall on top.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function Said(c, text)
    for _, p in ipairs(c.prints) do if strip(p):find(text, 1, true) then return strip(p) end end
end
local OLD_ACCT, OLD_JUMPS, OLD_XP = "188c40411667", 29731, 64631

-- Ann still has Akropil's old account row (as it was saved on 23 Nov).
local annSaved = { chars = {}, ui = {}, settings = {}, account = { id = "annacct", challengeXP = 0, done = {}, stats = {} },
    peers = { ["Pil-Realm"] = { acct = OLD_ACCT, total = OLD_JUMPS, xp = OLD_XP, prestige = 2, prestigeSpent = 40986,
        display = "Pil Skjutare", class = "HUNTER", guid = "Player-6938-07A0F3D4", version = "1.8.15", seen = os.time() - 3600,
        characters = "Akropil Restorange=28317,Monopol Banken=828,H\195\165rding Tording=360,Pil Skjutare=226" } } }
local A = Sim.NewClient({ name = "Ann", fullName = "Ann Bee", guild = "G", guid = "P-ANN", bnet = 1, saved = annSaved })

-- Akropil's new install: 150 jumps, 2 duel wins and one challenge (125 XP) since.
local fresh = { chars = { ["Player-6938-0026044F"] = { total = 150, name = "Akropil", class = "DRUID", deaths = 2 } },
    peers = {}, ui = {}, settings = {},
    account = { id = "newacct00000", prestigeModel = 3, prestige = 0, prestigeSpent = 0, challengeXP = 125,
        done = { mount1 = os.time() }, stats = {}, duelWins = 2, duelLosses = 1, duelDraws = 0, duelPoints = 45,
        duelXP = 225, crowns = 0 } }
local K = Sim.NewClient({ name = "Akropil", fullName = "Akropil Restorange", guild = "G", guid = "Player-6938-0026044F",
    bnet = 2, class = "DRUID", saved = fresh })
for _, c in ipairs({ A, K }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(40, 1)

local a = K.env.JumpCounterDB.account
local chars = K.env.JumpCounterDB.chars
local function Total(db) local n = 0 for _, c in pairs(db.chars) do n = n + (c.total or 0) end return n end
check(Total(K.env.JumpCounterDB) == OLD_JUMPS + 150, ("jumps: 29,731 old + 150 new (%d)"):format(Total(K.env.JumpCounterDB)))
check(chars["Player-6938-0026044F"].total == 28317 + 150, "Akropil's own count: 28,317 + 150")
check(chars["Player-6938-07A0F3D4"] and chars["Player-6938-07A0F3D4"].total == 226, "Pil Skjutare kept by his GUID (226)")
check(chars["Monopol-Realm"] and chars["Monopol-Realm"].total == 828, "Monopol Banken kept by name until he logs in (828)")
check(a.prestige == 2 and a.prestigeSpent == 40986, "2 prestige stars back")
check(a.duelWins == 46 and a.duelLosses == 53 and a.duelPoints == 208 and a.crowns == 14, "duels and crowns: old + new")
check(chars["Player-6938-0026044F"].deaths == 120, "deaths: 118 + 2")
check(a.id == OLD_ACCT and a.restoredFrom == "newacct00000", "the old account id is back")
-- XP: old 64,631 + 150 new jumps + 225 duel XP; the 125 XP challenge is one he had before.
local xp = Total(K.env.JumpCounterDB) + a.challengeXP + (a.duelXP or 0) + (a.restoredXP or 0)
check(xp == OLD_XP + 150 + 225, ("XP: 64,631 + 150 jumps + 225 duel XP (%d)"):format(xp))
check(Said(K, "Welcome back! Your progress from before your reinstall") and Said(K, " is restored: 29,881 jumps")
    or Said(K, " is restored: 29881 jumps"), "he's told, with his new total")
check(Said(K, "8 challenges complete (already in your restored XP)!"),
    "challenges his old numbers already meet (duels, crowns, levels) complete at once, without extra XP")

-- Ann's board: one row for him, with the restored total.
local rows = 0
for _, d in pairs(A.env.JumpCounterDB.peers) do
    if d.acct == OLD_ACCT or (d.display or ""):find("Akropil") then rows = rows + 1; check(d.total == OLD_JUMPS + 150, "Ann's row has 29,881 (" .. d.total .. ")") end
end
check(rows == 1, "Ann has one row for him, not two (" .. rows .. ")")

-- A challenge he had done before: done again, paid from the restored XP.
local restoredBefore = a.restoredXP
K.env.IsMounted = function() return true end
for _ = 1, 10 do K:Jump(); Sim.Advance(0.7, 0.1) end
K.env.IsMounted = function() return false end
check(a.done.ghost == nil, "(nothing else completed by accident)")
local xp2 = Total(K.env.JumpCounterDB) + a.challengeXP + (a.duelXP or 0) + (a.restoredXP or 0)
check(xp2 == xp + 10, ("10 more jumps: +10 XP and no more (%d)"):format(xp2 - xp))
a.stats.ghost = 25          -- "Ghost Hop" (125 XP) done again
K:Jump(); Sim.Advance(0.7, 0.1)
local xp3 = Total(K.env.JumpCounterDB) + a.challengeXP + (a.duelXP or 0) + (a.restoredXP or 0)
check(a.done.ghost and a.restoredXP == restoredBefore - 125 and xp3 == xp2 + 1,
    ("Ghost Hop done again: no extra XP, paid from the restored XP (%d)"):format(xp3 - xp2))
check(Said(K, "Challenge complete: Ghost Hop (already in your restored XP)"), "...and the message says so")

-- Next login: not again.
K.offline = true
local K2 = Sim.NewClient({ name = "Akropil", fullName = "Akropil Restorange", guild = "G", guid = "Player-6938-0026044F",
    bnet = 2, gameAccountID = 21, class = "DRUID", saved = K.env.JumpCounterDB })
K2:Fire("PLAYER_LOGIN")
Sim.Advance(20, 1)
check(Total(K2.env.JumpCounterDB) == OLD_JUMPS + 161 and not Said(K2, "Welcome back"), "the next login doesn't restore again")

-- Logging in on Monopol for the first time: the kept jumps move to his GUID.
K2.offline = true
local M = Sim.NewClient({ name = "Monopol", fullName = "Monopol Banken", guild = "G", guid = "Player-6938-0ABCDEF0",
    bnet = 2, gameAccountID = 22, class = "MAGE", saved = K2.env.JumpCounterDB })
M:Fire("PLAYER_LOGIN")
Sim.Advance(20, 1)
local mc = M.env.JumpCounterDB.chars
check(mc["Player-6938-0ABCDEF0"] and mc["Player-6938-0ABCDEF0"].total == 828 and not mc["Monopol-Realm"],
    "Monopol's first login takes over his 828 jumps")
M.offline = true

-- Anyone else: nothing happens.
local Z = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "Player-6938-0000AAAA", bnet = 3 })
Z:Fire("PLAYER_LOGIN")
Sim.Advance(20, 1)
check(Total(Z.env.JumpCounterDB) == 0 and not Z.env.JumpCounterDB.account.restoredFrom, "another player isn't touched")
-- A "Pil" on another server isn't him.
local P = Sim.NewClient({ name = "Pil", fullName = "Pil Other", guild = "H", guid = "Player-7000-0000BBBB", bnet = 4 })
P:Fire("PLAYER_LOGIN")
Sim.Advance(20, 1)
check(not P.env.JumpCounterDB.account.restoredFrom, "a Pil on another server isn't touched")

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
