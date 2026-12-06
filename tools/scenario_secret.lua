-- In combat: health, level, group size and shapeshift form are "secret".
-- Any arithmetic or comparison on them errors, like the real game.
local Sim = ...
local out = {}
local secretMeta = { __index = function() error("attempt to index a secret value") end }
for _, op in ipairs({ "__add", "__sub", "__mul", "__div", "__lt", "__le", "__eq", "__concat", "__unm" }) do
    secretMeta[op] = function() error("attempt to perform arithmetic on a secret number value") end
end
local function secret() return setmetatable({ __secret = true }, secretMeta) end
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1, class = "DRUID" })
local e = A.env
e.issecretvalue = function(v) return type(v) == "table" and rawget(v, "__secret") == true end
e.UnitAffectingCombat = function() return true end
e.UnitHealth = function() return secret() end
e.UnitHealthMax = function() return secret() end
e.UnitLevel = function() return secret() end
e.GetNumGroupMembers = function() return secret() end
e.GetShapeshiftForm = function() return secret() end
e.UnitIsPVP = function() return true end
A:Fire("PLAYER_LOGIN")
local before = 0
for _, c in pairs(e.JumpCounterDB.chars) do before = before + c.total end
for i = 1, 10 do A:Jump(); Sim.Advance(0.9, 0.1) end
local after = 0
for _, c in pairs(e.JumpCounterDB.chars) do after = after + c.total end
local st = e.JumpCounterDB.account.stats
table.insert(out, "jumps counted in combat: " .. (after - before) .. " of 10")
table.insert(out, "combat stat: " .. tostring(st.combat) .. ", pvpFlagged: " .. tostring(st.pvpFlagged))
table.insert(out, "errors: " .. #Sim.errors)
for i, err in ipairs(Sim.errors) do if i <= 5 then table.insert(out, "  " .. err) end end
return table.concat(out, "\n")
