-- A level 60 friend who plays a low alt now and then must not be announced
-- as "now level 60" again each time they're back on their main (fixed in
-- 1.8.17). The alt's level arrived passed along by someone else, without the
-- character's GUID, and was taken for the main's level.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end

-- Ann is in Mats' guild. Bo is in the guild too, and Mats' Battle.net friend.
local A = Sim.NewClient({ name = "Ann", fullName = "Ann Bee", guild = "G", guid = "P-A", bnet = 1 })
local B = Sim.NewClient({ name = "Bo", fullName = "Bo Cee", guild = "G", guid = "P-B", bnet = 2, bnetFriends = { 3 } })
local function Said(text)
    local n = 0
    for _, p in ipairs(A.prints) do if strip(p):find(text, 1, true) then n = n + 1 end end
    return n
end
local saved
local function Play(name, guid, level, guild, gid)
    local c = Sim.NewClient({ name = name, fullName = name .. " Ove", guild = guild, guid = guid, bnet = 3,
        bnetFriends = { 2 }, gameAccountID = gid, level = level, saved = saved })
    c:Fire("PLAYER_LOGIN")
    Sim.Advance(30, 1)
    for _ = 1, 12 do c:Jump(); Sim.Advance(60, 1) end
    saved = c.env.JumpCounterDB
    return c
end
local function Level()
    for _, d in pairs(A.env.JumpCounterDB.peers) do
        if (d.display or ""):find("Ove") then return d.charLevel, d.via end
    end
end
for _, c in ipairs({ A, B }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 1)

local M = Play("Mats", "P-M60", 60, "G", 31)
check(Level() == 60, "Ann knows Mats at level 60")
M.offline = true
Sim.Advance(15 * 60, 5)
local alt = Play("Lill", "P-M20", 20, nil, 32)          -- not in the guild
local l, via = Level()
check(l == 20 and via == "RELAY", ("Ann hears about the level 20 alt through Bo (%s, %s)"):format(tostring(l), tostring(via)))
alt.offline = true
Sim.Advance(15 * 60, 5)
M = Play("Mats", "P-M60", 60, "G", 33)
check(Level() == 60 and Said("level 60") == 0, "back on the main: no level 60 message (" .. Said("level 60") .. ")")

-- A score sent while the game hides the level (combat) says level 0.
M.level = 0
for _ = 1, 3 do M:Jump(); Sim.Advance(60, 1) end
M.level = 60
for _ = 1, 3 do M:Jump(); Sim.Advance(60, 1) end
check(Said("level 60") == 0, "a hidden level in between: still no message")

-- Real level-ups on the alt, now in the guild, are still announced - once.
M.offline = true
Sim.Advance(15 * 60, 5)
alt = Play("Lill", "P-M20", 34, "G", 34)
check(Said("level 34") == 0, "first time heard directly on the alt: no message")
alt.level = 35; alt:Fire("PLAYER_LEVEL_UP", 35); Sim.Advance(65, 1)
check(Said("Lill Ove is now a level 35") == 1, "the alt's next level is announced once (" .. Said("level 35") .. ")")
alt.offline = true
saved = alt.env.JumpCounterDB
M = Play("Mats", "P-M60", 60, "G", 35)
M.offline = true
Sim.Advance(60, 1)
alt = Play("Lill", "P-M20", 35, "G", 36)
check(Said("level 60") == 0 and Said("level 35") == 1, "switching back and forth repeats nothing")

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
