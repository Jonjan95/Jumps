-- During a duel, how far behind is the opponent's score on your screen?
-- With the game's message limit modelled. A guild duel (with 4 more guild
-- members around) and a cross-faction Battle.net duel.
local Sim = ...
Sim.throttle = true
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end

local function run(label, A, B, others)
    -- (the others stand still, so A is paired with B)
    for i = 1, 5 do A:Jump(); B:Jump(); Sim.Advance(0.9, 0.1) end
    Sim.Advance(40, 0.5)
    local dpBefore = 0
    for _, c in ipairs(others) do dpBefore = dpBefore + (c.received and c.received.DP or 0) end
    local sentBefore = (A.sentTags["GUILD:DP"] or 0) + (A.sentTags["BNET:DP"] or 0) + (A.sentTags["WHISPER:DP"] or 0)
    A:Slash("duel")
    Sim.Advance(16, 0.25)
    local worst, sum, n = 0, 0, 0
    local function view(c)
        local t = c.env.JumpCounterDuelFrame and c.env.JumpCounterDuelFrame.score:GetText() or ""
        return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    end
    for s = 1, 58 do
        -- A jumps every 0.9 s, B a bit slower; check the views every second.
        for k = 1, 4 do
            if (s * 4 + k) % 4 == 0 then A:Jump() end
            if (s * 4 + k) % 5 == 0 then B:Jump() end
            Sim.Advance(0.25, 0.25)
        end

        local aView, bView = view(A) or "", view(B) or ""
        local aMine, aTheirs = aView:match("You (%d+)%s+%-%s+(%d+)")
        local bMine, bTheirs = bView:match("You (%d+)%s+%-%s+(%d+)")
        if aMine and bTheirs then
            local lag = math.max(tonumber(aMine) - tonumber(bTheirs), tonumber(bMine) - tonumber(aTheirs))
            worst = math.max(worst, lag); sum = sum + lag; n = n + 1
        end
    end
    Sim.Advance(40, 0.5)
    local sent = (A.sentTags["GUILD:DP"] or 0) + (A.sentTags["BNET:DP"] or 0) + (A.sentTags["WHISPER:DP"] or 0) - sentBefore
    table.insert(out, ("%s: opponent's score behind by %.1f jumps on average, %d at worst; %d progress messages from one player")
        :format(label, n > 0 and sum / n or -1, worst, sent))
    return worst, n, sent
end

-- Guild duel, 6 in the guild.
local G = {}
for i = 1, 6 do
    G[i] = Sim.NewClient({ name = "G" .. i, fullName = "Guild Mate" .. i, guild = "G", guid = "P-G" .. i, bnet = 10 + i,
        version = "1.8.13" })
end
for _, c in ipairs(G) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(30, 0.5)
local w1, n1, s1 = run("guild duel", G[1], G[2], { G[3], G[4], G[5], G[6] })
check(n1 > 40, "the duel ran")
check(w1 <= 3, "guild duel: never more than 3 jumps behind")
check(s1 <= 70, "about one progress message a second")
for _, c in ipairs(G) do c.offline = true end

-- Cross-faction Battle.net duel.
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guid = "P-A", bnet = 1, bnetFriends = { 2 }, version = "1.8.13" })
local H = Sim.NewClient({ name = "Bror", fullName = "Bror Horde", guid = "P-H", bnet = 2, bnetFriends = { 1 },
    faction = "Horde", version = "1.8.13" })
A:Fire("PLAYER_LOGIN"); H:Fire("PLAYER_LOGIN")
Sim.Advance(30, 0.5)
local w2, n2 = run("Battle.net duel", A, H, {})
check(n2 > 40 and w2 <= 3, "Battle.net duel: never more than 3 jumps behind")

local dropped = 0
for _, c in ipairs(Sim.clients) do dropped = dropped + (c.droppedTotal or 0) end
check(dropped == 0, "no messages dropped by the game's limit (" .. dropped .. ")")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
