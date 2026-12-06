-- Per hour = jumps / online time over the last 7 days.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1, version = "1.8.2" })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-L", bnet = 2, version = "1.8.2" })
local O = Sim.NewClient({ name = "Old", fullName = "Old Timer", guild = "G", guid = "P-O", bnet = 3, version = "1.8.1" })
for _, c in ipairs({ A, B, O }) do c:Fire("PLAYER_LOGIN") end
local function rate(c)
    local me = c.env.JumpCounterDB.account.rateDays
    local j, s = 0, 0
    local today = math.floor((Sim.base + Sim.now) / 86400)
    for d, b in pairs(me) do if d > today - 7 then j, s = j + b[1], s + b[2] end end
    return s >= 1800 and (j / s * 3600) or nil, j, s
end
-- Day 1: Zivv is online 5 hours, barely jumping (questing).
for h = 1, 5 do
    for m = 1, 60 do A:Jump(); Sim.Advance(60, 10) end
end
local r1 = rate(A)
table.insert(out, ("day 1 (5 h questing, 1 jump/min): %.0f/h"):format(r1 or -1))
check(r1 and r1 > 50 and r1 < 70, "rate is about 60/h")
-- 8 days later (offline), one hour of heavy jumping.
for _, c in ipairs({ A, B, O }) do c.offline = true end
Sim.Advance(8 * 86400, 3600)
for _, c in ipairs({ A, B, O }) do c.offline = false end
for m = 1, 60 do
    for s = 1, 60 do A:Jump(); if s % 2 == 0 then B:Jump(); O:Jump() end Sim.Advance(1, 1) end
end
local r2 = rate(A)
table.insert(out, ("a week later, 1 h of heavy jumping: %.0f/h"):format(r2 or -1))
check(r2 and r2 > 3000, "old idle days dropped out of the window")
-- Others see it; old-version players are left out of Per hour.
Sim.Advance(60, 1)
local zAtLo, oldAtZ
for _, d in pairs(B.env.JumpCounterDB.peers) do if d.display == "Zivv Gg" then zAtLo = d end end
for _, d in pairs(A.env.JumpCounterDB.peers) do if d.display == "Old Timer" then oldAtZ = d end end
check(zAtLo and zAtLo.jph and zAtLo.jph > 3000, "Lo sees Zivv's 7-day rate (" .. tostring(zAtLo and zAtLo.jph) .. ")")
check(oldAtZ and oldAtZ.jph ~= nil, "Old Timer (v1.8.1) does send an all-time rate...")
A:Slash("board")
A.env.JumpCounterDB.ui.boardMode = "rate"
local main = A.env.JumpCounterMain
local ok = pcall(main.Refresh, main)
check(ok, "Per hour tab refreshes")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
