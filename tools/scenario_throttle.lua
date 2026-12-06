-- With the game's addon message limit modelled (10 burst, 1/s): how many
-- messages get dropped, and does a Battle.net friend who restarts the game
-- mid-hour (like after installing an update) still see the leader's count?
local Sim = ...
Sim.throttle = true
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local now = Sim.base + Sim.now
Sim.Advance(3600 - now % 3600 + 5, 1)
-- Leader Zivv: in a guild of 6, Battle.net friends with Bror and Xan.
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1, bnetFriends = { 4, 5 } })
local G = {}
for i = 1, 5 do
    G[i] = Sim.NewClient({ name = "G" .. i, fullName = "Guild Mate" .. i, guild = "G", guid = "P-G" .. i, bnet = 10 + i })
end
local B = Sim.NewClient({ name = "Bror", fullName = "Bror Horde", guid = "P-B", bnet = 4, bnetFriends = { 1, 5 }, faction = "Horde" })
local X = Sim.NewClient({ name = "Xan", fullName = "Xan Ex", guild = "H", guid = "P-X", bnet = 5, bnetFriends = { 1, 4 }, faction = "Horde" })
local all = { A, B, X }
for _, g in ipairs(G) do table.insert(all, g) end
for _, c in ipairs(all) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)

local function shownFor(viewer)
    for _, d in pairs(viewer.env.JumpCounterDB.peers) do
        if d.display == "Zivv Gg" and d.hourId == math.floor((Sim.base + Sim.now) / 3600) then return d.hour or 0 end
    end
    return 0
end
local worstB = 0
for minute = 1, 20 do
    for s = 1, 60 do
        A:Jump()
        if s % 5 == 0 then for _, c in ipairs(all) do if c ~= A then c:Jump() end end end
        Sim.Advance(1, 0.5)
    end
    if minute == 8 then
        -- Bror restarts the game (installing an update): a fresh client with
        -- the same saved data and a new Battle.net game account id.
        B.offline = true
        local saved = B.env.JumpCounterDB
        B = Sim.NewClient({ name = "Bror", fullName = "Bror Horde", guid = "P-B", bnet = 4, gameAccountID = 40,
            bnetFriends = { 1, 5 }, faction = "Horde" })
        B.env.JumpCounterDB = saved
        all[2] = B
        B:Fire("PLAYER_LOGIN")
    end
    worstB = math.max(worstB, (A.env.JumpCounterDB.account.hour or 0) - shownFor(B))
end
local real = A.env.JumpCounterDB.account.hour or 0
table.insert(out, ("Zivv this hour: %d   Bror sees: %d   Xan sees: %d   (Bror worst lag %d)")
    :format(real, shownFor(B), shownFor(X), worstB))
local dropped = 0
for _, c in ipairs(all) do
    dropped = dropped + (c.droppedTotal or 0)
    if (c.droppedTotal or 0) > 0 then
        local parts = {}
        for tag, n in pairs(c.dropped) do table.insert(parts, tag .. "=" .. n) end
        table.insert(out, ("  %-6s sent %4d, dropped %3d (%s)"):format(c.name, c.sent, c.droppedTotal, table.concat(parts, " ")))
    end
end
check(dropped == 0, "no messages dropped by the game's limit (" .. dropped .. ")")
check(real - shownFor(B) <= 40, "Battle.net friend Bror sees Zivv's count (within 40)")
check(real - shownFor(X) <= 40, "Battle.net friend Xan sees Zivv's count (within 40)")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
