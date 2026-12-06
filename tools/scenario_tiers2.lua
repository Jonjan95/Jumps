-- 1.8.14: six more star tiers, further and further apart - Emerald at 25,
-- Sapphire 40, Amethyst 60, Ruby 90, Diamond 130, Celestial 200. Their
-- images are new files (Media\Media3.lua says they're there); a game that
-- hasn't been restarted since the update keeps the fourth star.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s)
    return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        :gsub("|TInterface\\AddOns\\JumpCounter\\Media\\(tier%d+):0|t", "<%1>"))
end

local STAR = 20493
local function Saved(id, stars, more)
    return { account = { id = id, prestige = stars, prestigeSpent = stars * STAR, prestigeModel = 3, challengeXP = 0,
        dailyXP = (stars + more) * STAR + 50, done = {}, stats = {} }, chars = {}, peers = {}, ui = {}, settings = {} }
end
local Z = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-Z", bnet = 1, saved = Saved("zacct", 24, 1) })
local Y = Sim.NewClient({ name = "Yva", fullName = "Yva Top", guild = "G", guid = "P-Y", bnet = 2, saved = Saved("yacct", 199, 1) })
local A = Sim.NewClient({ name = "Ann", fullName = "Ann Bee", guild = "G", guid = "P-A", bnet = 3 })
local O = Sim.NewClient({ name = "Old", fullName = "Old Game", guild = "G", guid = "P-O", bnet = 4 })
for _, c in ipairs({ Z, Y, A, O }) do c.env.JumpCounter_MediaLoaded = 2 end
for _, c in ipairs({ Z, Y, A }) do c.env.JumpCounter_Media3 = 1 end     -- Old hasn't restarted since 1.8.14
for _, c in ipairs({ Z, Y, A, O }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(40, 1)

local function Said(c, text)
    local n = 0
    for _, p in ipairs(c.prints) do if strip(p):find(text, 1, true) then n = n + 1 end end
    return n
end
local function Prestige(c)
    c.env.StaticPopupDialogs["JUMPCOUNTER_PRESTIGE"].OnAccept()
    Sim.Advance(65, 1)
end

Prestige(Z)                                 -- 25 stars
check(Said(Z, "Prestige 25 <tier5> - Emerald tier! Your jump level starts over") == 1, "25 stars is the Emerald tier, with its own star")
check(Said(A, "Zivv Gg reached Prestige 25 <tier5> - Emerald tier!") == 1, "a friend sees the new star and tier")
check(Said(O, "Zivv Gg reached Prestige 25 <tier4> - Emerald tier!") == 1, "a game not restarted yet: the fourth star, same text")
Prestige(Y)                                 -- 200 stars
check(Said(A, "Yva Top reached Prestige 200 <tier10> - Celestial tier!") == 1, "200 stars is the last tier")

-- Every step of the ladder, from the star a tooltip draws.
local tag = {}
local GT = A.env.GameTooltip
GT.AddLine = function(self, t) table.insert(tag, strip(t)) end
GT.AddDoubleLine = function(self, l, r) table.insert(tag, strip(l) .. ": " .. strip(r)) end
local steps = { { 24, 4 }, { 25, 5 }, { 39, 5 }, { 40, 6 }, { 60, 7 }, { 89, 7 }, { 90, 8 }, { 130, 9 }, { 199, 9 }, { 200, 10 }, { 500, 10 } }
local peer
for _, d in pairs(A.env.JumpCounterDB.peers) do if d.display == "Zivv Gg" then peer = d end end
local ok = peer ~= nil
A:Slash("board")
for _, s in ipairs(steps) do
    if peer then
        peer.prestige, peer.prestigeSpent, peer.xp = s[1], s[1] * STAR, s[1] * STAR + 100
        tag = {}
        for _, f in ipairs(A.frames) do if f._scripts.OnEnter then pcall(f._scripts.OnEnter, f) end end
        local found = false
        for _, l in ipairs(tag) do if l:find("^<tier" .. s[2] .. ">" .. s[1] .. " Jump level") then found = true end end
        if not found then ok = false; table.insert(out, ("  %d stars: expected tier%d"):format(s[1], s[2])) end
    end
end
check(ok, "the star changes at 25, 40, 60, 90, 130 and 200 stars")

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
