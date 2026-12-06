-- In a boss fight: yes/no answers (AFK, falling, swimming, taxi, ...) are
-- "secret" too. Plain Lua can't make `if secret then` error like the game
-- does, but a secret token is always truthy, so code that tests one
-- directly misbehaves in ways we can measure:
--   UnitIsAFK tested raw  -> online time stops counting (looks AFK)
--   IsFalling tested raw  -> never on the ground, so no jumps count
--   UnitOnTaxi tested raw -> every jump is ignored
local Sim = ...
local out = {}
local function check(cond, what) table.insert(out, (cond and "PASS  " or "FAIL  ") .. what) end
local secretMeta = { __index = function() error("attempt to index a secret value") end }
for _, op in ipairs({ "__add", "__sub", "__mul", "__div", "__lt", "__le", "__eq", "__concat", "__unm" }) do
    secretMeta[op] = function() error("attempt to compare/do math on a secret value") end
end
local function secret() return setmetatable({ __secret = true }, secretMeta) end

local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1, class = "DRUID" })
local e = A.env
A:Fire("PLAYER_LOGIN")
Sim.Advance(5, 0.5)

-- The boss fight starts.
e.issecretvalue = function(v) return type(v) == "table" and rawget(v, "__secret") == true end
for _, name in ipairs({ "UnitIsAFK", "IsFalling", "IsSwimming", "IsFlying", "UnitOnTaxi", "IsMounted",
    "UnitIsGhost", "IsResting", "IsStealthed", "UnitIsDeadOrGhost", "UnitInVehicle", "UnitIsPVP",
    "UnitLevel", "GetNumGroupMembers", "GetShapeshiftForm", "UnitHealth" }) do
    e[name] = function() return secret() end
end
e.UnitAffectingCombat = function() return true end
e.IsInInstance = function() return secret(), secret() end
e.GetMirrorTimerInfo = function() return secret(), secret(), secret(), secret() end

local secondsBefore = e.JumpCounterDB.chars[next(e.JumpCounterDB.chars)].rate.seconds
local before = e.JumpCounterDB.chars[next(e.JumpCounterDB.chars)].total
for i = 1, 10 do A:Jump(); Sim.Advance(0.9, 0.1) end
Sim.Advance(60, 0.5)
local c = e.JumpCounterDB.chars[next(e.JumpCounterDB.chars)]
check(c.total - before == 10, "jumps count during the boss fight (" .. (c.total - before) .. " of 10)")
check(c.rate.seconds - secondsBefore >= 60, "online time keeps counting (not seen as AFK)")
A:Slash("")            -- open the window: tooltips/level during combat
A:Slash("board")
A:Slash("duel")
check(#Sim.errors == 0, "no Lua errors (" .. #Sim.errors .. ")")
for i, err in ipairs(Sim.errors) do if i <= 5 then table.insert(out, "  " .. err) end end
return table.concat(out, "\n")
