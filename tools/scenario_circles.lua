-- Each guild and group of friends has its own board (1.8.11):
--  * party / raid / instance chat is ignored, so a random player from a
--    dungeon or battleground never gets on your board;
--  * only first-hand scores are passed along ("R2", one hop); older
--    versions' "R" relays are ignored;
--  * once, old passed-along rows are dropped, and players met in a group
--    unless they are in your guild or on your friends list.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end

local now0 = Sim.base + Sim.now
local saved = { peers = {
    ["Pug-Realm"] = { display = "Pug Stranger", acct = "pugacct", total = 900, via = "GROUP", hops = 0, seen = now0 - 60 },
    ["Pal-Realm"] = { display = "Pal Friend", acct = "palacct", total = 800, via = "GROUP", friend = true, hops = 0, seen = now0 - 60 },
    ["Far-Realm"] = { display = "Far Away", acct = "faracct", total = 700, via = "RELAY", hops = 2, seen = now0 - 60 },
    ["Mate-Realm"] = { display = "Mate Guildie", acct = "mateacct", total = 600, via = "GUILD", hops = 0, seen = now0 - 60 },
    -- Last heard in a party (older versions sent scores there), saved before
    -- 1.8.11 so without the friend mark - but really a guildmate / a friend.
    ["Lax-Realm"] = { display = "Lax Garden", acct = "laxacct", total = 500, via = "GROUP", hops = 0, seen = now0 - 60 },
    ["Bud-Realm"] = { display = "Bud Bnet", acct = "budacct", total = 450, via = "GROUP", hops = 0, seen = now0 - 60 },
    ["Fren-Realm"] = { display = "Fren List", acct = "frenacct", total = 400, via = "GROUP", hops = 0, seen = now0 - 60 },
} }
-- The guild roster only arrives after a while; Lax is in it (offline).
-- Bud is a Battle.net friend in the game, Fren on the friends list (offline).
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1, saved = saved,
    guildRoster = { "Lo", "Lax" }, rosterAt = 70, bnetFriends = { 9 }, friends = { "Fren" } })
local _ = Sim.NewClient({ name = "Bud", fullName = "Bud Bnet", guid = "P-B", bnet = 9, bnetFriends = { 1 }, version = "1.8.3" })
local L = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-L", bnet = 2 })
local S = Sim.NewClient({ name = "Sam", fullName = "Sam Stranger", guild = "Elsewhere", guid = "P-S", bnet = 3 })
-- Catch Sam's score as he sends it to his own guild.
local samScore
do
    local send = S.env.C_ChatInfo.SendAddonMessage
    S.env.C_ChatInfo.SendAddonMessage = function(p, msg, ch, tgt)
        if msg:find("^T:") then samScore = msg end
        return send(p, msg, ch, tgt)
    end
end
for _, c in ipairs({ A, L, S }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 1)

local function peer(name)
    for _, d in pairs(A.env.JumpCounterDB.peers) do if d.display == name then return d end end
end
check(not peer("Far Away"), "an old passed-along row is dropped")
check(peer("Pug Stranger") ~= nil, "nobody from a group is dropped before the guild roster is checked")
Sim.Advance(60, 1)
check(peer("Lax Garden") ~= nil, "still waiting while the guild roster hasn't loaded")
check((A.rosterRequests or 0) > 0, "the guild roster is asked for")
Sim.Advance(60, 1)
check(not peer("Pug Stranger"), "a stranger saved from a group is dropped")
check(peer("Lax Garden") ~= nil, "a guildmate last heard in a party stays")
check(peer("Bud Bnet") ~= nil, "a Battle.net friend last heard in a party stays")
check(peer("Fren List") ~= nil, "a friends-list friend last heard in a party stays")
check(peer("Pal Friend") ~= nil, "a friend met in a group stays")
check(peer("Mate Guildie") ~= nil, "a guildmate stays")
check(A.env.JumpCounterDB.circles == 2, "the clean-up runs once")

-- Sam jumps next to Zivv in a dungeon, a raid and a battleground; an old
-- version would send his score there.
for _ = 1, 20 do S:Jump(); Sim.Advance(0.7, 0.1) end
Sim.Advance(40, 1)
check(samScore ~= nil, "(test) got Sam's score")
for _, ch in ipairs({ "PARTY", "RAID", "INSTANCE_CHAT" }) do
    A:Fire("CHAT_MSG_ADDON", "JumpCounter", samScore or "T:1", ch, "Sam")
end
Sim.Advance(5, 1)
check(not peer("Sam Stranger"), "a score from party, raid or instance chat is ignored")

-- Passed-along scores, as Lo would send them on the guild channel.
local t = A.env.time()
local function relay(tag, acct, name, hops)
    return table.concat({ tag, acct, name:gsub(" .*", "") .. "-Realm", name, "WARRIOR", "A", 500, "", "", 0, 20, 0, 0, "",
        0, 0, "1.8.11", t, hops }, ":")
end
A:Fire("CHAT_MSG_ADDON", "JumpCounter", relay("R", "oldacct", "Old Relay", 1), "GUILD", "Lo")
A:Fire("CHAT_MSG_ADDON", "JumpCounter", relay("R2", "twoacct", "Second Hand", 2), "GUILD", "Lo")
A:Fire("CHAT_MSG_ADDON", "JumpCounter", relay("R2", "newacct", "Lo's Friend", 1), "GUILD", "Lo")
Sim.Advance(2, 1)
check(not peer("Old Relay"), "an older version's passed-along score is ignored")
check(not peer("Second Hand"), "a second-hand score is ignored")
local f = peer("Lo's Friend")
check(f and f.hops == 1 and f.via == "RELAY", "a first-hand score passed along by Lo shows (via friends)")

-- Zivv doesn't pass that one on again: his relays only carry players he heard himself.
local passed = false
local orig = A.env.C_ChatInfo.SendAddonMessage
A.env.C_ChatInfo.SendAddonMessage = function(p, msg, ch, tgt)
    if msg:find("^R2?:newacct:") then passed = true end
    return orig(p, msg, ch, tgt)
end
for _ = 1, 15 do A:Jump(); Sim.Advance(60, 1) end
check(not passed, "a passed-along score isn't passed on again")

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
