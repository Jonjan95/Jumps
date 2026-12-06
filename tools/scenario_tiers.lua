-- Star tiers (1.8.6): the prestige star changes look at 1, 3, 8 and 15 stars
-- (Bronze, Silver, Gold, Radiant - our own images in Media\). A game that
-- hasn't been restarted since the update can't find the images, and keeps
-- showing the old gold star (the raid marker).
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s)
    return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        :gsub("|TInterface\\AddOns\\JumpCounter\\Media\\(tier%d):0|t", "<%1>")
        :gsub("|TInterface\\TargetingFrame\\UI%-RaidTargetingIcon_1:0|t", "<oldstar>"))
end

local STAR = 20493
-- Zivv: 2 stars, and enough XP (from dailies) for 6 more.
local saved = { account = { id = "zacct", prestige = 2, prestigeSpent = 2 * STAR, prestigeModel = 3, challengeXP = 0,
    dailyXP = 8 * STAR + 50, done = {}, stats = {} }, chars = {}, peers = {}, ui = {}, settings = {} }
local Z = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-Z", bnet = 1, saved = saved })
local A = Sim.NewClient({ name = "Ann", fullName = "Ann Bee", guild = "G", guid = "P-A", bnet = 2 })
local O = Sim.NewClient({ name = "Old", fullName = "Old Game", guild = "G", guid = "P-O", bnet = 3 })
Z.env.JumpCounter_MediaLoaded = 2          -- restarted since the update
A.env.JumpCounter_MediaLoaded = 2
for _, c in ipairs({ Z, A, O }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(40, 1)

local function Said(c, text)
    local n = 0
    for _, p in ipairs(c.prints) do if strip(p):find(text, 1, true) then n = n + 1 end end
    return n
end
local function Prestige()
    Z.env.StaticPopupDialogs["JUMPCOUNTER_PRESTIGE"].OnAccept()
    Sim.Advance(65, 1)
end

-- 1.8.8: the Prestige button is in the window's header, only for those who can.
local function Button(c)
    c:Slash("")
    local shown
    for _, o in ipairs(c.objects) do if o._text == "Prestige!" then shown = o:IsShown() and true or false end end
    c:Slash("")
    return shown
end
check(Button(Z) == true and Button(A) == false, "the Prestige button shows for Zivv (level 100) and not for Ann")

Prestige()                                  -- 3 stars: silver
check(Said(Z, "Prestige 3 <tier2> - Silver tier! Your jump level starts over") == 1, "Zivv: \"Prestige 3 (silver star) - Silver tier!\"")
check(Said(A, "Zivv Gg reached Prestige 3 <tier2> - Silver tier!") == 1, "Ann sees the silver star and the new tier")
check(Said(O, "Zivv Gg reached Prestige 3 <oldstar> - Silver tier!") == 1, "a game not restarted yet: the old gold star, same text")
Prestige()                                  -- 4 stars: still silver
check(Said(Z, "Prestige 4 <tier2>! Your jump level starts over") == 1, "Prestige 4: silver star, no tier message")
check(Said(A, "Zivv Gg reached Prestige 4 <tier2>!") == 1, "...for Ann too")
for _ = 5, 7 do Prestige() end
Prestige()                                  -- 8 stars: gold
check(Said(A, "Zivv Gg reached Prestige 8 <tier3> - Gold tier!") == 1, "Prestige 8 is the Gold tier")

-- The leaderboard and tooltips draw the tier star too.
local shown = {}
local GT = A.env.GameTooltip
GT.AddLine = function(self, t) table.insert(shown, strip(t)) end
GT.AddDoubleLine = function(self, l, r) table.insert(shown, strip(l) .. ": " .. strip(r)) end
A:Slash("board")
for _, f in ipairs(A.frames) do if f._scripts.OnEnter then pcall(f._scripts.OnEnter, f) end end
local tip = false
for _, l in ipairs(shown) do if l:find("^<tier3>8 Jump level") then tip = true end end
check(tip, "Ann's leaderboard tooltip shows Zivv's gold-tier star")
shown = {}
GT = O.env.GameTooltip
GT.AddLine = function(self, t) table.insert(shown, strip(t)) end
GT.AddDoubleLine = function(self, l, r) table.insert(shown, strip(l) .. ": " .. strip(r)) end
O:Slash("board")
for _, f in ipairs(O.frames) do if f._scripts.OnEnter then pcall(f._scripts.OnEnter, f) end end
tip = false
for _, l in ipairs(shown) do if l:find("^<oldstar>8 Jump level") then tip = true end end
check(tip, "...and the game not restarted shows the old star there")

-- Zivv has used up the XP (8 stars): the button is gone again.
check(Button(Z) == false, "no Prestige button once the stars are bought")

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
