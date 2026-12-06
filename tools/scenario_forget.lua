-- /jumps forget <name> (1.8.11): hides one of your characters (a deleted one)
-- from your character list, for friends too. Its jumps stay in your total;
-- logging in on it shows it again.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function Said(c, text)
    for _, p in ipairs(c.prints) do if strip(p):find(text, 1, true) then return true end end
end
local saved = { account = { id = "zacct", prestigeModel = 3, challengeXP = 0, done = {}, stats = {} }, peers = {}, ui = {}, settings = {},
    chars = {
        ["P-A"] = { name = "Zivv", display = "Zivv Gg", total = 1000, class = "PALADIN", rate = { jumps = 0, seconds = 0 } },
        ["P-O"] = { name = "Oldmain", display = "Oldmain Bank", total = 5000, class = "MAGE", rate = { jumps = 0, seconds = 0 } },
        ["P-S"] = { name = "Smallalt", display = "Smallalt Two", total = 40, class = "ROGUE", rate = { jumps = 0, seconds = 0 } },
    } }
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1, saved = saved })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-B", bnet = 2 })
A:Fire("PLAYER_LOGIN"); B:Fire("PLAYER_LOGIN")
Sim.Advance(40, 1)
local function zAtLo() for _, d in pairs(B.env.JumpCounterDB.peers) do if d.acct == "zacct" then return d end end end
check(zAtLo() and zAtLo().total == 6040 and zAtLo().characters:find("Oldmain Bank", 1, true), "Lo sees Zivv's 3 characters and 6,040 jumps")

A:Slash("forget")
check(Said(A, "Your characters:") and Said(A, "Oldmain Bank - 5000 jumps"), "/jumps forget alone lists your characters")
A:Slash("forget Zivv")
check(Said(A, "That's the character you're playing") and not A.env.JumpCounterDB.chars["P-A"].hidden,
    "the character you're on can't be forgotten")
A:Slash("forget Nobody")
check(Said(A, "None of your characters is called \"nobody\""), "an unknown name is refused")
A:Slash("forget oldmain")
local old = A.env.JumpCounterDB.chars["P-O"]
check(old.hidden == true and old.total == 5000, "\"oldmain\" (first name, any case) is forgotten, its jumps kept")
check(Said(A, "Oldmain Bank is no longer listed among your characters. Its 5000 jumps still count in your total."),
    "...with a message saying so")

A:Jump(); Sim.Advance(40, 1)
local z = zAtLo()
check(z and z.total == 6041 and not z.characters:find("Oldmain", 1, true) and z.characters:find("Smallalt Two", 1, true),
    "Lo no longer sees Oldmain Bank, and Zivv's total is still all of it (6,041)")

-- Logging in on the forgotten character shows it again.
A.offline = true
local O = Sim.NewClient({ name = "Oldmain", fullName = "Oldmain Bank", guild = "G", guid = "P-O", bnet = 1, gameAccountID = 7,
    class = "MAGE", saved = A.env.JumpCounterDB })
O:Fire("PLAYER_LOGIN"); Sim.Advance(40, 1)
check(not O.env.JumpCounterDB.chars["P-O"].hidden and O.env.JumpCounterDB.chars["P-O"].total == 5000,
    "logging in on it shows it again, with its 5,000 jumps")
O:Jump(); Sim.Advance(40, 1)
z = zAtLo()
check(z and z.characters and z.characters:find("Oldmain Bank", 1, true), "...and friends see it again")

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
