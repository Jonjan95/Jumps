-- How often do random duels happen per player, with 2, 4 and 6 players
-- jumping around? Each group plays 4 hours on its own.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local HOURS = tonumber(os.getenv("DUEL_HOURS") or "4")
local results = {}
for _, size in ipairs({ 2, 4, 6 }) do
    local group = {}
    for i = 1, size do
        group[i] = Sim.NewClient({ name = "P" .. size .. "x" .. i, fullName = "Player" .. size .. " N" .. i,
            guild = "G" .. size, guid = "P-" .. size .. "-" .. i, bnet = size * 100 + i, version = "1.8.13" })
    end
    for _, c in ipairs(group) do c:Fire("PLAYER_LOGIN") end
    Sim.Advance(30, 1)
    local steps = HOURS * 3600 / 3
    for t = 1, steps do
        -- Everyone hops now and then (every ~6 s), and a lot during duels.
        for i, c in ipairs(group) do
            if (t + i) % 2 == 0 then c:Jump() end
        end
        Sim.Advance(3, 3)
    end
    local total = 0
    for _, c in ipairs(group) do
        local a = c.env.JumpCounterDB.account
        total = total + (a.duelWins or 0) + (a.duelLosses or 0) + (a.duelDraws or 0)
    end
    local perPlayer = total / size
    local every = perPlayer > 0 and (HOURS * 60 / perPlayer) or 0
    table.insert(out, ("%d players: %.1f duels per player in %d h = one every %.0f min"):format(size, perPlayer, HOURS, every))
    results[size] = every
    for _, c in ipairs(group) do c.offline = true end
end
check(results[2] >= 30, "2 players: not more often than every 30 min")
check(results[6] > 0 and results[6] < results[2] * 0.6, "6 players: clearly more duels per player than 2")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
