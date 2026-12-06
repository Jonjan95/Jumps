-- How far behind is each player's view of everyone's "jumps this hour"?
-- Same friend network as scenario_mesh. Zivv jumps hard (like a crown
-- leader, about 1 jump/s); the others jump a bit now and then. Every
-- minute we compare what each player sees for Zivv with Zivv's real count.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local now = Sim.base + Sim.now
Sim.Advance(3600 - now % 3600 + 5, 1)      -- start of an hour
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1, bnetFriends = { 4 } })
local L = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-L", bnet = 2 })
local B = Sim.NewClient({ name = "Bror", fullName = "Bror Horde", guid = "P-B", bnet = 4, bnetFriends = { 1, 5, 6 }, faction = "Horde" })
local X = Sim.NewClient({ name = "Xan", fullName = "Xan Ex", guild = "H", guid = "P-X", bnet = 5, bnetFriends = { 4, 6 }, faction = "Horde" })
local Y = Sim.NewClient({ name = "Yrsa", fullName = "Yrsa Why", guid = "P-Y", bnet = 6, bnetFriends = { 4, 5 }, faction = "Horde" })
local Z = Sim.NewClient({ name = "Zed", fullName = "Zed Zee", guild = "H", guid = "P-Z", bnet = 7, faction = "Horde" })
local all = { A, L, B, X, Y, Z }
for _, c in ipairs(all) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)

local worst, sum, samples = {}, {}, {}
for minute = 1, 30 do
    for s = 1, 60 do
        A:Jump()
        if s % 10 == 0 then for _, c in ipairs(all) do if c ~= A then c:Jump() end end end
        Sim.Advance(1, 0.5)
    end
    local real = A.env.JumpCounterDB.account.hour or 0
    for _, c in ipairs(all) do
        if c ~= A then
            local shown = 0
            for _, d in pairs(c.env.JumpCounterDB.peers) do
                if d.display == "Zivv Gg" and d.hourId == math.floor((Sim.base + Sim.now) / 3600) then shown = d.hour or 0 end
            end
            local lag = real - shown
            worst[c.name] = math.max(worst[c.name] or 0, lag)
            sum[c.name] = (sum[c.name] or 0) + lag
            samples[c.name] = (samples[c.name] or 0) + 1
        end
    end
end
table.insert(out, ("Zivv's real count after 30 min: %d"):format(A.env.JumpCounterDB.account.hour or 0))
table.insert(out, "how many jumps behind each player sees Zivv (average / worst):")
for _, c in ipairs(all) do
    if c ~= A then
        local how = ({ Lo = "guild", Bror = "Battle.net friend", Xan = "friend of friend", Yrsa = "friend of friend",
            Zed = "guild of friend of friend" })[c.name]
        table.insert(out, ("  %-5s %-26s %5.0f / %4d"):format(c.name, how, sum[c.name] / samples[c.name], worst[c.name]))
    end
end
table.insert(out, "messages per player per minute:")
for _, c in ipairs(all) do
    local relays = 0
    for k, v in pairs(c.sentTags) do if k:match(":R2?$") then relays = relays + v end end
    table.insert(out, ("  %-6s %5.1f total, %4.1f passed-along"):format(c.name, c.sent / 30.5, relays / 30.5))
end
for _, n in ipairs({ "Xan", "Yrsa" }) do
    check(sum[n] / samples[n] < 150 and worst[n] < 250, n .. ": friend-of-friend view of the crown race stays close")
end
-- 1.8.11: scores are passed on once, so a friend's friend's guild never sees Zivv.
local zedSees = false
for _, d in pairs(Z.env.JumpCounterDB.peers) do if d.display == "Zivv Gg" then zedSees = true end end
check(not zedSees, "Zed (guild of a friend of a friend) doesn't see Zivv")
local most = 0
for _, c in ipairs(all) do most = math.max(most, c.sent / 30.5) end
check(most < 20, ("at most 20 messages a minute per player (%.1f)"):format(most))
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
