-- Scenario: three guild members (Alliance) and a Horde brother who is only a
-- Battle.net friend of Zivv. Login, sync, UI, commands, a duel, relays.
local Sim = ...
local out = {}
local function log(s) table.insert(out, s) end
local function check(cond, what) log((cond and "PASS  " or "FAIL  ") .. what) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|c%u+", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function printed(c, pat)
    for _, p in ipairs(c.prints) do if strip(p):find(pat) then return true end end
    return false
end
local function peerBy(c, name)
    for k, d in pairs(c.env.JumpCounterDB.peers) do
        if (d.display or k):find(name, 1, true) then return d, k end
    end
end

local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "Player-1-A", bnet = 101,
    bnetFriends = { 104 }, class = "PALADIN" })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "Player-1-B", bnet = 102, class = "HUNTER" })
local D = Sim.NewClient({ name = "Akropil", fullName = "Akropil Restorange", guild = "G", guid = "Player-1-D",
    bnet = 103, class = "DRUID" })
local C = Sim.NewClient({ name = "Bror", fullName = "Bror Horde", guid = "Player-1-C", bnet = 104,
    bnetFriends = { 101 }, faction = "Horde", class = "SHAMAN" })
local all = { A, B, D, C }

for _, c in ipairs(all) do c:Fire("PLAYER_LOGIN") end
check(#Sim.errors == 0, "all four log in without errors")
for _, c in ipairs(all) do
    check(c.env.SlashCmdList.JUMPCOUNTER ~= nil, c.name .. ": /jumps registered")
end

-- Everyone jumps a bit, then time passes so scores go out.
for i = 1, 30 do
    for _, c in ipairs(all) do c:Jump() end
    Sim.Advance(0.5, 0.1)
end
Sim.Advance(60, 0.5)
check(peerBy(A, "Lo Oz") ~= nil, "Zivv sees Lo Oz (guild)")
check(peerBy(A, "Bror Horde") ~= nil, "Zivv sees Bror Horde (Battle.net)")
check(peerBy(B, "Zivv Gg") ~= nil, "Lo Oz sees Zivv Gg (guild)")
local bror = peerBy(A, "Bror Horde")
check(bror and bror.faction == "H", "Bror shows as Horde for Zivv")
local lo = peerBy(A, "Lo Oz")
check(lo and lo.faction == "A", "Lo Oz shows as Alliance for Zivv")

-- Relays: give it the guild relay interval plus jitter.
Sim.Advance(14 * 60, 1)
local bAtC = peerBy(C, "Lo Oz")
check(bAtC ~= nil, "Bror (Horde, not in guild) sees Lo Oz via Zivv")
check(bAtC and bAtC.hops == 1, "...marked as passed along (hops 1)")
local cAtB = peerBy(B, "Bror Horde")
check(cAtB ~= nil, "Lo Oz sees Bror Horde via the guild")
check(cAtB and cAtB.faction == "H", "...with Horde faction")
check(peerBy(C, "Akropil") ~= nil, "Bror sees Akropil too")

-- UI: open the window on each tab, hover rows, run commands.
for _, c in ipairs(all) do
    c:Slash("")
    c:Slash("challenges")
    c:Slash("settings")
    c:Slash("board")
    local main = c.env.JumpCounterMain
    if main then
        for _, mode in ipairs({ "all", "week", "rate", "level", "deaths" }) do
            c.env.JumpCounterDB.ui.boardMode = mode
            local ok, err = pcall(main.Refresh, main)
            if not ok then table.insert(Sim.errors, c.name .. " refresh " .. mode .. ": " .. err) end
        end
        c.env.JumpCounterDB.ui.boardMode = "all"
    end
    -- hover every row button
    for _, f in ipairs(c.frames) do
        if f._scripts.OnEnter then pcall(f._scripts.OnEnter, f) end
    end
    for _, cmd in ipairs({ "help", "version", "debug", "debug", "update", "counter", "counter", "minimap",
        "minimap", "lock", "lock", "name", "share", "bogus" }) do c:Slash(cmd) end
end
check(#Sim.errors == 0, "window, tabs, tooltips and commands run without errors")

-- Duel between Zivv and Lo Oz.
for _, c in ipairs(all) do c.prints = {} end
for i = 1, 4 do A:Jump(); B:Jump(); Sim.Advance(0.5, 0.1) end
Sim.Advance(35, 0.5)              -- scores go out so both count as active
A:Slash("duel")
check(printed(A, "Challenging"), "Zivv: /jumps duel invites someone")
Sim.Advance(1, 0.1)
local opp = A.env and nil
check(#A.notices > 0 or printed(A, "JUMP DUEL"), "Zivv gets the JUMP DUEL announcement")
local invited
for _, c in ipairs({ B, D }) do if printed(c, "JUMP DUEL") then invited = c end end
check(invited ~= nil, "the opponent gets the JUMP DUEL announcement")
Sim.Advance(16, 0.1)             -- countdown
if invited then
    for i = 1, 60 do
        A:Jump()
        if i % 2 == 0 then invited:Jump() end
        Sim.Advance(0.9, 0.1)
    end
end
Sim.Advance(120, 0.5)            -- rest of the duel + final scores
check(printed(A, "You won the jump duel"), "Zivv is told they won")
check(invited and printed(invited, "won the jump duel"), "the opponent is told they lost")
local watcher = (invited == B) and D or B
check(printed(watcher, "Jump duel: .*Zivv Gg.*beat"), "a third guild member sees the result")
check((A.env.JumpCounterDB.account.duelWins or 0) == 1, "Zivv's duel win is saved")

-- "Stuck" jump spam: presses every 0.25 s count at most twice a second.
do
    local before = A.env.JumpCounterDB.account and 0
    local total0 = 0
    for _, c in pairs(A.env.JumpCounterDB.chars) do total0 = total0 + (c.total or 0) end
    local t0 = Sim.now
    for i = 1, 40 do A:Jump(); Sim.Advance(0.25, 0.05) end        -- spam, ~4 presses a second
    local elapsed = Sim.now - t0
    local total1 = 0
    for _, c in pairs(A.env.JumpCounterDB.chars) do total1 = total1 + (c.total or 0) end
    local counted = total1 - total0
    local most = math.floor(elapsed / 0.5) + 1      -- JUMP_MIN_INTERVAL (0.5 s since 1.8.5)
    check(counted <= most, ("40 spammed presses in %.1f s count as %d (at most %d allowed)"):format(elapsed, counted, most))
    Sim.Advance(1, 0.05)
    total1 = 0
    for _, c in pairs(A.env.JumpCounterDB.chars) do total1 = total1 + (c.total or 0) end
    for i = 1, 20 do A:Jump(); Sim.Advance(0.83, 0.01) end        -- normal bunny-hopping
    local total2 = 0
    for _, c in pairs(A.env.JumpCounterDB.chars) do total2 = total2 + (c.total or 0) end
    check(total2 - total1 == 20, "20 normal jumps (0.83 s apart) all count: " .. (total2 - total1))
end

-- A guild member who logs in late should still reach Bror (Horde) through Zivv.
local E = Sim.NewClient({ name = "Kort", fullName = "Kort Slutningo", guild = "G", guid = "Player-1-E",
    bnet = 105, class = "MAGE" })
E:Fire("PLAYER_LOGIN")
for i = 1, 5 do E:Jump(); Sim.Advance(0.5, 0.1) end
Sim.Advance(60, 1)
check(peerBy(A, "Kort") ~= nil, "Zivv sees late joiner Kort")
local t0 = Sim.now
local seenAt
for i = 1, 40 do
    Sim.Advance(60, 1)
    if peerBy(C, "Kort") then seenAt = Sim.now - t0 break end
end
check(seenAt ~= nil and seenAt <= 15 * 60, "Bror sees late joiner Kort within 15 min (took "
    .. tostring(seenAt and math.floor(seenAt / 60) or "never") .. " min)")
check(#Sim.errors == 0, "no errors after the late joiner")

-- Second duel right away is blocked by the cooldown for random duels.
log("")
log("messages sent: " .. A.sent .. " (Zivv), " .. B.sent .. " (Lo), " .. D.sent .. " (Akropil), " .. C.sent .. " (Bror)")
for _, c in ipairs(all) do
    local parts = {}
    for k, v in pairs(c.sentTags) do table.insert(parts, k .. "=" .. v) end
    table.sort(parts)
    log("  " .. c.name .. ": " .. table.concat(parts, " "))
end
log("")
log("errors: " .. #Sim.errors)
for i, e in ipairs(Sim.errors) do if i <= 15 then log("  " .. e) end end
return table.concat(out, "\n")
