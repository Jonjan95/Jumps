-- Friends' character level-ups (1.8.5): a chat line at level 10 and 20,
-- then every level from 30 (the early ones come too fast), and a big one at
-- max level. Switching to another character isn't a level-up.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end

local Z = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-Z", bnet = 1, level = 8 })
local A = Sim.NewClient({ name = "Ann", fullName = "Ann Bee", guild = "G", guid = "P-A", bnet = 3 })
for _, c in ipairs({ Z, A }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(30, 1)

local function Said(text)
    local n = 0
    for _, p in ipairs(A.prints) do if strip(p):find(text, 1, true) then n = n + 1 end end
    return n
end
local function LevelUp(c, to)
    c.level = to
    c:Fire("PLAYER_LEVEL_UP", to)
    Sim.Advance(65, 1)
end

LevelUp(Z, 9)
check(Said("Zivv Gg is now") == 0, "level 9: nothing")
LevelUp(Z, 10)
check(Said("Zivv Gg is now a level 10 Paladin!") == 1, "level 10 is announced")
for l = 11, 19 do LevelUp(Z, l) end
check(Said("Zivv Gg is now a level 1") == 1, "levels 11-19: nothing")
LevelUp(Z, 20)
check(Said("Zivv Gg is now a level 20 Paladin!") == 1, "level 20 is announced")
for l = 21, 29 do LevelUp(Z, l) end
check(Said("Zivv Gg is now a level 2") == 1, "levels 21-29: nothing")
for l = 30, 42 do LevelUp(Z, l) end
local every = true
for l = 30, 42 do if Said("Zivv Gg is now a level " .. l .. " Paladin!") ~= 1 then every = false end end
check(every, "every level from 30 to 42 is announced once")
LevelUp(Z, 60)
check(Said("Zivv Gg is now a level 60 Paladin - max level!") == 1, "max level gets its own message")

-- Zivv logs onto a level 55 alt: same account row, but not a level-up.
Z.offline = true
local Z2 = Sim.NewClient({ name = "Zivvalt", fullName = "Zivvalt Gg", guild = "G", guid = "P-Z2", bnet = 1,
    gameAccountID = 7, level = 55, saved = Z.env.JumpCounterDB })
Z2:Fire("PLAYER_LOGIN")
Sim.Advance(30, 1)
check(Said("level 55") == 0, "switching to a level 55 alt isn't announced")
LevelUp(Z2, 56)
check(Said("Zivvalt Gg is now a level 56 Paladin!") == 1, "...but the alt's next level is")

A.env.JumpCounterDB.settings.friendLevels = false
LevelUp(Z2, 57)
check(Said("level 57") == 0, "setting off: no message")

-- Class unknown: still clearly the character's level.
A.env.JumpCounterDB.settings.friendLevels = true
A.env.LOCALIZED_CLASS_NAMES_MALE = nil
LevelUp(Z2, 58)
check(Said("Zivvalt Gg is now character level 58!") == 1, "without a class name: \"is now character level 58\"")

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
