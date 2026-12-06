-- Challenging someone who is in the middle of a duel: they answer "busy" at
-- once, not after their duel (1.8.17 holds other messages during a duel).
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local A = Sim.NewClient({ name = "Ann", fullName = "Ann Bee", guild = "G", guid = "P-A", bnet = 1 })
local B = Sim.NewClient({ name = "Bo", fullName = "Bo Cee", guild = "G", guid = "P-B", bnet = 2 })
for _, c in ipairs({ A, B }) do c:Fire("PLAYER_LOGIN") end
local function Second() A:Jump(); B:Jump(); Sim.Advance(1, 0.25) end
for _ = 1, 60 do Second() end
A:Slash("duel")
for _ = 1, 18 do Second() end
local live = B.env.JumpCounterDB.account.duelLive
check(live ~= nil, "Ann and Bo are in a duel")
local C = Sim.NewClient({ name = "Cy", fullName = "Cy Dee", guild = "G", guid = "P-C", bnet = 3 })
local answered
local send = B.env.C_ChatInfo.SendAddonMessage
B.env.C_ChatInfo.SendAddonMessage = function(p, m, ...)
    if m:match("^DN:") then answered = answered or Sim.now end
    return send(p, m, ...)
end
local bn = B.env.BNSendGameData
B.env.BNSendGameData = function(id, p, m)
    if m:match("^DN:") then answered = answered or Sim.now end
    return bn(id, p, m)
end
local at, now = Sim.now, math.floor(Sim.base + Sim.now)
C.env.C_ChatInfo.SendAddonMessage(Sim.prefix or "JumpCounter",
    ("DQ:cyduel1:%d:cyacct:Cy Dee:MAGE:%s:1:30"):format(now + 15, B.env.JumpCounterDB.account.id), "GUILD")
for _ = 1, 45 do Second() end
check(answered and answered - at <= 3, "Bo's \"busy\" reaches Cy within 3 seconds ("
    .. (answered and ("%.1f"):format(answered - at) or "never") .. ")")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
