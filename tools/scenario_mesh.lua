-- Bror (Horde) is a Battle.net friend of Zivv, X and Y. X and Y are also
-- friends with each other (a loop), X is in a Horde guild "H" with Z.
-- Zivv's guild "G" has Lo. Everyone jumps; 40 minutes pass.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1, bnetFriends = { 4 } })
local L = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-L", bnet = 2 })
local B = Sim.NewClient({ name = "Bror", fullName = "Bror Horde", guid = "P-B", bnet = 4, bnetFriends = { 1, 5, 6 }, faction = "Horde" })
local X = Sim.NewClient({ name = "Xan", fullName = "Xan Ex", guild = "H", guid = "P-X", bnet = 5, bnetFriends = { 4, 6 }, faction = "Horde" })
local Y = Sim.NewClient({ name = "Yrsa", fullName = "Yrsa Why", guid = "P-Y", bnet = 6, bnetFriends = { 4, 5 }, faction = "Horde" })
local Z = Sim.NewClient({ name = "Zed", fullName = "Zed Zee", guild = "H", guid = "P-Z", bnet = 7, faction = "Horde" })
local all = { A, L, B, X, Y, Z }
for _, c in ipairs(all) do c:Fire("PLAYER_LOGIN") end
local names = { "Zivv Gg", "Lo Oz", "Bror Horde", "Xan Ex", "Yrsa Why", "Zed Zee" }
for minute = 1, 40 do
    for i = 1, 6 do for _, c in ipairs(all) do c:Jump() end Sim.Advance(0.5, 0.25) end
    Sim.Advance(57, 1)
end
for _, c in ipairs(all) do
    local seen, rows, dup = {}, 0, false
    for k, d in pairs(c.env.JumpCounterDB.peers) do
        rows = rows + 1
        if seen[d.acct or k] then dup = true end
        seen[d.acct or k] = true
    end
    local missing = {}
    for _, n in ipairs(names) do
        if n ~= c.fullName then
            local found = false
            for _, d in pairs(c.env.JumpCounterDB.peers) do if d.display == n then found = true end end
            if not found then table.insert(missing, n) end
        end
    end
    check(not dup and rows <= 5, ("%-10s %d rows, no duplicates"):format(c.name, rows))
    -- 1.8.11: your guild, your friends, and the people they heard themselves.
    local expect = { Zivv = "Zed Zee", Lo = "Xan Ex, Yrsa Why, Zed Zee", Bror = "", Xan = "Lo Oz", Yrsa = "Lo Oz",
        Zed = "Zivv Gg, Lo Oz" }
    check(table.concat(missing, ", ") == expect[c.name],
        "      missing: " .. (#missing == 0 and "none" or table.concat(missing, ", ")))
end
table.insert(out, "messages per player per minute (40 min, everyone jumping the whole time):")
for _, c in ipairs(all) do
    local r = c.sentTags
    local relays = 0
    for k, v in pairs(r) do if k:match(":R2?$") then relays = relays + v end end
    table.insert(out, ("  %-6s %5.1f total, %4.1f of them passed-along scores"):format(c.name, c.sent / 40, relays / 40))
end
check(#Sim.errors == 0, "no errors")
for _, e in ipairs(Sim.errors) do table.insert(out, "  " .. e) end
return table.concat(out, "\n")
