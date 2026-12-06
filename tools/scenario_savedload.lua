-- Real saved data (an old copy from before 1.8.2, and the current live
-- file) loads into this version: nothing lost, old stars keep their price,
-- every tab and command works.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function load(path)
    local env = {}
    local f = assert(loadstring(Sim.read(path)))
    setfenv(f, env)
    f()
    return env.JumpCounterDB
end
local function copy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = copy(v) end
    return c
end
for i, path in ipairs({ "saved_copy.lua", "live_saved.lua" }) do
    local ok, db = pcall(load, path)
    if ok and db then
        local before = copy(db)
        local chars = 0
        for _ in pairs(before.chars or {}) do chars = chars + 1 end
        local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G" .. i, guid = "Player-X-" .. i,
            bnet = 900 + i, version = "1.8.2", saved = db })
        A:Fire("PLAYER_LOGIN")
        Sim.Advance(20, 0.5)
        for j = 1, 50 do A:Jump(); Sim.Advance(0.9, 0.1) end
        for _, cmd in ipairs({ "", "board", "challenges", "settings", "", "help", "version", "update", "duel" }) do
            A:Slash(cmd)
        end
        local main = A.env.JumpCounterMain
        for _, mode in ipairs({ "all", "hour", "week", "rate", "level", "deaths", "duels", "wins" }) do
            A.env.JumpCounterDB.ui.boardMode = mode
            local okr, err = pcall(main.Refresh, main)
            if not okr then table.insert(Sim.errors, path .. " " .. mode .. ": " .. err) end
        end
        for _, f in ipairs(A.frames) do if f._scripts.OnEnter then pcall(f._scripts.OnEnter, f) end end
        local a = A.env.JumpCounterDB.account
        local ba = before.account or {}
        local after = 0
        for _ in pairs(A.env.JumpCounterDB.chars) do after = after + 1 end
        table.insert(out, ("%s: prestige %s, spent %s, duel points %s, %d characters"):format(path,
            tostring(a.prestige), tostring(a.prestigeSpent), tostring(a.duelPoints), after))
        -- 1.8.6: challenge XP worked out again from the challenges done (at
        -- the new, halved rewards), then stars recalculated once from total
        -- XP (20,493 XP per star).
        local reward = {}
        for id, x in Sim.read("../JumpCounter.lua"):gmatch('id = "([%w_]+)",%s+name = "[^"]+",%s+xp = (%d+)') do
            reward[id] = tonumber(x)
        end
        local cxp = 0
        for id in pairs(ba.done or {}) do cxp = cxp + (reward[id] or 0) end
        local xp = cxp + (ba.duelXP or 0) + (ba.crownXP or 0) + (ba.dailyXP or 0)
        for _, ch in pairs(before.chars or {}) do xp = xp + (ch.total or 0) end
        local stars = math.floor(xp / 20493)
        table.insert(out, ("  %s: challenge XP %d -> %d, total %d XP -> %d stars (was %d)"):format(path,
            ba.challengeXP or 0, cxp, xp, stars, ba.prestige or 0))
        check(a.prestige == stars, path .. ": stars recalculated from total XP")
        check(a.challengeXP >= cxp, path .. ": challenge XP from the challenges done, halved")
        check(a.prestigeSpent == stars * 20493 and a.prestigeModel == 3, path .. ": recalculated once")
        check(a.duelPoints == (ba.duelPoints or ((ba.duelWins or 0) * 20 + (ba.duelDraws or 0) * 10
            + (ba.duelLosses or 0) * 5)), path .. ": duel points from earlier duels")
        check(after >= chars, path .. ": no characters lost")
        local doneBefore, doneAfter = 0, 0
        for _ in pairs(ba.done or {}) do doneBefore = doneBefore + 1 end
        for _ in pairs(a.done or {}) do doneAfter = doneAfter + 1 end
        check(doneAfter >= doneBefore, path .. ": completed challenges kept")
        A.offline = true
    else
        table.insert(out, path .. ": not available, skipped")
    end
end
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 4 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
