-- Prestige rebalance (1.8.3, again in 1.8.6 at level 100): a friend still
-- running the released 1.8.2 (stars under the old rules) shows recalculated
-- stars and level on a 1.8.6 player's screen - the same as they get once
-- they update. (Their XP here is from dailies, which 1.8.6 keeps as it is;
-- halved challenge XP only shows once they update.)
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local OLD = Sim.read("r182.lua")

-- Expected stars and level for some XP with the new curve.
local function xpFor(l) return 60 + 3 * (l - 1) end
local function expect(xp)
    local stars = math.floor(xp / 20493)
    local rest, level = xp - stars * 20493, 1
    while rest >= xpFor(level) do rest = rest - xpFor(level); level = level + 1 end
    return stars, level
end

-- Systemets on 1.8.2: 4 old stars, 50,000 XP.
local savedS = { account = { id = "sysacct", prestige = 4, prestigeSpent = 46400, challengeXP = 0, dailyXP = 10000,
    done = {}, stats = {} }, chars = { ["P-S"] = { name = "Systemets", display = "Systemets Bank", total = 40000,
    class = "MAGE", rate = { jumps = 0, seconds = 0 } } }, peers = {}, ui = {}, settings = {} }
local S = Sim.NewClient({ name = "Systemets", fullName = "Systemets Bank", guild = "G", guid = "P-S", bnet = 1,
    version = "1.8.2", source = OLD, saved = savedS, class = "MAGE" })
local Z = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-Z", bnet = 2, version = "1.8.6" })
for _, c in ipairs({ S, Z }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(60, 1)

local sAtZ
for _, d in pairs(Z.env.JumpCounterDB.peers) do if d.display == "Systemets Bank" then sAtZ = d end end
local stars, level = expect(sAtZ and sAtZ.xp or 0)
table.insert(out, ("Systemets (1.8.2): %s XP, %d old stars -> expected %d stars, level %d"):format(
    tostring(sAtZ and sAtZ.xp), sAtZ and sAtZ.prestige or -1, stars, level))

-- What Zivv's leaderboard tooltip says about Systemets.
local shown = {}
local GT = Z.env.GameTooltip
GT.AddLine = function(self, t) table.insert(shown, strip(t)) end
GT.AddDoubleLine = function(self, l, r) table.insert(shown, strip(l) .. ": " .. strip(r)) end
Z:Slash("board")
for _, f in ipairs(Z.frames) do if f._scripts.OnEnter then pcall(f._scripts.OnEnter, f) end end
local found = false
for _, l in ipairs(shown) do
    if l:find("^" .. stars .. " Jump level " .. level .. "%f[%D]") then found = true end
end
check(found, ("Zivv (1.8.6) sees Systemets (1.8.2) as %d stars, level %d"):format(stars, level))
check(S.env.JumpCounterDB.account.prestige == 4, "Systemets' own 1.8.2 data is untouched until they update")

-- Systemets updates: their own addon recalculates to the same.
S.offline = true
local saved = S.env.JumpCounterDB
S = Sim.NewClient({ name = "Systemets", fullName = "Systemets Bank", guild = "G", guid = "P-S", bnet = 1,
    gameAccountID = 11, version = "1.8.6", saved = saved, class = "MAGE" })
S:Fire("PLAYER_LOGIN")
Sim.Advance(20, 1)
local a = S.env.JumpCounterDB.account
check(a.prestige == stars and a.prestigeSpent == stars * 20493,
    ("after updating, Systemets has the same %d stars (%s)"):format(stars, tostring(a.prestige)))
local told = false
for _, p in ipairs(S.prints) do if strip(p):find("recalculated from your total XP: " .. stars .. " prestige stars") then told = true end end
check(told, "...and is told about it")

-- A later login doesn't recalculate again.
a.prestige, a.prestigeSpent = stars + 1, (stars + 1) * 20493
S.offline = true
S = Sim.NewClient({ name = "Systemets", fullName = "Systemets Bank", guild = "G", guid = "P-S", bnet = 1,
    gameAccountID = 12, version = "1.8.6", saved = S.env.JumpCounterDB, class = "MAGE" })
S:Fire("PLAYER_LOGIN")
Sim.Advance(20, 1)
check(S.env.JumpCounterDB.account.prestige == stars + 1, "recalculated only once")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
