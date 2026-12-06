-- Guilds and friends on the leaderboard (1.8.11): players share their guild's
-- name; the leaderboard can show everyone, only your guild or only your
-- friends, and has a ranking of the guilds themselves.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end

-- Zivv and Lo are in <Hoppers>, with Old (still on 1.8.2). Bror is in
-- <Bouncers> and Sol has no guild; both are Zivv's Battle.net friends.
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "Hoppers", guid = "P-A", bnet = 1, bnetFriends = { 3, 4 } })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "Hoppers", guid = "P-B", bnet = 2 })
local C = Sim.NewClient({ name = "Bror", fullName = "Bror Hed", guild = "Bouncers", guid = "P-C", bnet = 3, bnetFriends = { 1 } })
local D = Sim.NewClient({ name = "Sol", fullName = "Sol Ost", guid = "P-D", bnet = 4, bnetFriends = { 1 } })
local E = Sim.NewClient({ name = "Old", fullName = "Old Timer", guild = "Hoppers", guid = "P-E", bnet = 5,
    version = "1.8.2", source = Sim.read("r182.lua") })
local all = { A, B, C, D, E }
for _, c in ipairs(all) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 1)
local jumps = { 10, 30, 50, 5, 8 }
for i, c in ipairs(all) do for _ = 1, jumps[i] do c:Jump(); Sim.Advance(0.7, 0.1) end end
Sim.Advance(120, 1)

local function peer(name)
    for _, d in pairs(A.env.JumpCounterDB.peers) do if d.display == name then return d end end
end
check(peer("Lo Oz") and peer("Lo Oz").guild == "Hoppers", "Zivv knows Lo is in <Hoppers>")
check(peer("Bror Hed") and peer("Bror Hed").guild == "Bouncers", "...and Bror in <Bouncers>")
check(peer("Sol Ost") and peer("Sol Ost").guild == nil, "...and that Sol has no guild")
check(peer("Old Timer") and peer("Old Timer").guild == "Hoppers", "an old version heard on the guild channel counts as <Hoppers>")
check(peer("Bror Hed").friend and peer("Sol Ost").friend and not peer("Lo Oz").friend, "Battle.net friends are marked as friends")

-- The leaderboard's texts for a filter / view.
A:Slash("board")
local main = A.env.JumpCounterMain
local function Texts(filter, view)
    local ui = A.env.JumpCounterDB.ui
    ui.boardFilter, ui.boardView, ui.boardMode = filter, view, "all"
    main:Refresh()
    local t = {}
    for _, o in ipairs(A.objects) do
        if type(o._text) == "string" and o._text ~= "" and o:IsShown() ~= false then t[strip(o._text)] = true end
    end
    return t
end
local function Has(t, pat) for x in pairs(t) do if x:find(pat) then return x end end end

local t = Texts("all", "players")
check(Has(t, "^5 players  %-") and Has(t, "Bror Hed$") and Has(t, "Old Timer$"), "Everyone: all 5 players")
t = Texts("guild", "players")
check(Has(t, "^3 players in your guild") and Has(t, "Lo Oz$") and Has(t, "Old Timer$") and not Has(t, "Bror Hed$"),
    "My guild: Zivv, Lo and Old - not Bror (" .. tostring(Has(t, "players in your guild")) .. ")")
t = Texts("friends", "players")
check(Has(t, "^3 players among your friends") and Has(t, "Bror Hed$") and Has(t, "Sol Ost$") and not Has(t, "Lo Oz$"),
    "Friends: Zivv, Bror and Sol - not Lo (" .. tostring(Has(t, "among your friends")) .. ")")
t = Texts("all", "guilds")
check(Has(t, "^2 guilds  %-") and Has(t, "^Hoppers$") and Has(t, "^Bouncers$") and Has(t, "^Guild$") and Has(t, "^Top jumper$"),
    "Guild ranking: 2 guilds, with their own column titles")
-- <Bouncers> has 50 jumps (Bror), <Hoppers> 10 + 30 + 8 = 48: Zivv's guild is second.
check(Has(t, "^2 jumps behind Bouncers$"), "...and the gap to the guild above: \"2 jumps behind Bouncers\" (" .. tostring(Has(t, "behind")) .. ")")
t = Texts("all", "players")
check(Has(t, "^Player$") and not Has(t, "^Top jumper$"), "back to players: the normal column titles")

-- Someone without a guild sees an empty guild filter, not an error.
D:Slash("board")
local dui = D.env.JumpCounterDB.ui
dui.boardFilter = "guild"
check(pcall(D.env.JumpCounterMain.Refresh, D.env.JumpCounterMain), "no guild: the guild filter just shows you")

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
