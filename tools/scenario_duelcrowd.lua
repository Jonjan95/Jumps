-- A duel in a group of 11 who are nearly all Battle.net friends (and half of
-- them guildmates), everyone jumping, with the game's message limit: the
-- opponent's score must not stand still and catch up at the end.
local Sim = ...
Sim.throttle = true
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end

local N = 11
local P = {}
for i = 1, N do
    local friends = {}
    for j = 1, N do if j ~= i then friends[#friends + 1] = j end end
    P[i] = Sim.NewClient({ name = "P" .. i, fullName = "P" .. i .. " Pal", guild = i <= 6 and "G" or nil,
        guid = "P-" .. i, bnet = i, bnetFriends = friends })
end
for _, c in ipairs(P) do c:Fire("PLAYER_LOGIN") end
local function Second()
    for k = 1, 4 do
        for i, c in ipairs(P) do if (k + i) % 4 == 0 then c:Jump() end end
        Sim.Advance(0.25, 0.25)
    end
end
for _ = 1, 240 do Second() end

local function View(c)
    local f = c.env.JumpCounterDuelFrame
    local t = f and f:IsShown() and f.score:GetText() or ""
    t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local a, b = t:match("You (%d+)%s+%-%s+(%d+)")
    return tonumber(a), tonumber(b)
end
local function Opp(c)
    local l = c.env.JumpCounterDB.account.duelLive
    return l and l.opp.acct
end
local function ByAcct(id) for _, c in ipairs(P) do if c.env.JumpCounterDB.account.id == id then return c end end end

local duels, worst, frozen, lateStart = 0, 0, 0, 0
for round = 1, 6 do
    local A = P[(round * 4) % N + 1]
    A:Slash("duel")
    local B
    local line = {}
    local still, last = 0, nil
    for s = 1, 60 do
        Second()
        B = B or (Opp(A) and ByAcct(Opp(A)))
        local live = A.env.JumpCounterDB.account.duelLive
        if B and live then
            local t = math.floor(Sim.base + Sim.now) - live.start
            if t >= 0 and t < 30 then
                local am, at = View(A)
                local bm, bt = View(B)
                if am and bm then
                    local lag = math.max(am - bt, bm - at)
                    worst = math.max(worst, lag)
                    line[#line + 1] = lag
                else line[#line + 1] = "x"; lateStart = lateStart + 1 end
            end
        end
    end
    if #line > 0 then duels = duels + 1 end
    table.insert(out, ("duel %d, jumps behind each second: %s"):format(round, table.concat(line, " ")))
    for _, c in ipairs(P) do c.env.JumpCounterDB.account.lastDuelEnd = 0; c.env.JumpCounterDB.account.duelPairs = {} end
    for _ = 1, 60 do Second() end
end
check(duels >= 3, "duels happened (" .. duels .. " of 6)")
check(lateStart == 0, "both are in the duel from the first second (" .. lateStart .. " seconds missed)")
check(worst <= 4, "the opponent's score is never more than 4 jumps behind (" .. worst .. ")")
local dropped = 0
for _, c in ipairs(P) do dropped = dropped + (c.droppedTotal or 0) end
table.insert(out, "dropped messages: " .. dropped)
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
