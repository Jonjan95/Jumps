-- R4: a crowd. 11 players who are nearly all Battle.net friends, half of
-- them guildmates, everyone jumping, the game's addon message limit on.
-- Three duels start at once; each row is one duel, both players' windows.
local Sim, R = ...
Sim.throttle = true
math.randomseed(21)
local PEOPLE = {
    { "Brannoc", "Vell", "WARRIOR" }, { "Seliwen", "Dawn", "MAGE" }, { "Tarvik", "Moss", "ROGUE" },
    { "Oswin", "Hale", "DRUID" }, { "Hollis", "Brand", "PALADIN" }, { "Maelis", "Thorn", "HUNTER" },
    { "Corvan", "Ash", "WARLOCK" }, { "Ysolde", "Fenn", "PRIEST" }, { "Dagny", "Rook", "SHAMAN" },
    { "Ebrin", "Stall", "WARRIOR" }, { "Liska", "Vane", "MAGE" },
}
local P = {}
for i, p in ipairs(PEOPLE) do
    local friends = {}
    for j = 1, #PEOPLE do if j ~= i then friends[#friends + 1] = j end end
    P[i] = R.NewPlayer({ name = p[1], second = p[2], class = p[3], guild = i <= 6 and "Stonehold" or nil, bnet = i,
        friends = friends, total = 8000 + i * 2711 % 30000, week = 300 + i * 97 % 900, prestige = 2,
        points = 100 + i * 37 % 300 })
end
R.Start(P)
-- Everyone hops about: a jump every 0.9 - 1.4 s, each at their own pace.
local hop = {}
for i, c in ipairs(P) do hop[i] = R.Jumper(c, (i % 4) * 0.25, 0.9 + (i % 5) * 0.12) end
local function Hop(t) for _, h in ipairs(hop) do h(t) end end
local t0 = 0
local function Run(s) for _ = 1, s * 20 do Hop(t0) Sim.Advance(0.05, 0.05) t0 = t0 + 0.05 end end
Run(30)
P[1]:Slash("duel") Run(1)
P[6]:Slash("duel") Run(1)
P[9]:Slash("duel") Run(4)
-- Who's in a duel with whom: watch each pair, side by side.
local byAcct = {}
for _, c in ipairs(P) do byAcct[c.env.JumpCounterDB.account.id] = c end
local seen = {}
for _, c in ipairs(P) do
    local live = c.env.JumpCounterDB.account.duelLive
    local o = live and byAcct[live.opp.acct]
    if o and not seen[c] and not seen[o] then
        seen[c], seen[o] = true, true
        R.Watch(c) R.Watch(o)
    end
end
Run(6)
R.Play(44, 0.25, function() Hop(t0) t0 = t0 + 0.05 end)
return R.Result({ id = "crowd", title = "A crowd: three duels at once, 11 players", screens = "grid", cols = 2, clients = #P, throttle = true, clientIndex = R.Indexes(P) })
