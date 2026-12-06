-- Scenario: the crown (most jumps this hour), across factions.
local Sim = ...
local out = {}
local function log(s) table.insert(out, s) end
local function check(cond, what) log((cond and "PASS  " or "FAIL  ") .. what) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|c%u+", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
local function printed(c, pat)
    for _, p in ipairs(c.prints) do if strip(p):find(pat) then return true end end
    return false
end
local function jumps(c, n) for i = 1, n do c:Jump(); Sim.Advance(0.9, 0.1) end end

-- Start 20 minutes into an hour (crown news is quiet before that), so the
-- hour doesn't end mid-test either.
local now = Sim.base + Sim.now
Sim.Advance(3600 - now % 3600 + 1205, 1)

local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "Player-1-A", bnet = 101,
    bnetFriends = { 104 }, class = "PALADIN" })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "Player-1-B", bnet = 102, class = "HUNTER" })
local C = Sim.NewClient({ name = "Bror", fullName = "Bror Horde", guid = "Player-1-C", bnet = 104,
    bnetFriends = { 101 }, faction = "Horde", class = "SHAMAN" })
for _, c in ipairs({ A, B, C }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)

-- Below 25 jumps nobody holds it.
jumps(B, 10)
Sim.Advance(40, 0.5)
check(not printed(A, "took the crown"), "no crown below 25 jumps")

-- Lo reaches 30 and takes the crown.
jumps(B, 20)
Sim.Advance(40, 0.5)
check(printed(A, "Lo Oz took the crown with 30 jumps"), "Zivv sees Lo take the crown")
check(printed(B, "You took the crown"), "Lo is told they took the crown")

-- Zivv passes Lo (after the 5-minute news gap).
Sim.Advance(310, 1)
for _, c in ipairs({ A, B, C }) do c.prints = {} end
jumps(A, 40)
Sim.Advance(40, 0.5)
check(printed(A, "You took the crown"), "Zivv takes the crown")
check(printed(B, "Zivv Gg took your crown"), "Lo is told Zivv took their crown")

-- The leaderboard's "This hour" tab and tooltips work.
for _, c in ipairs({ A, B, C }) do
    c:Slash("board")
    c.env.JumpCounterDB.ui.boardMode = "hour"
    local main = c.env.JumpCounterMain
    if main then
        local ok, err = pcall(main.Refresh, main)
        if not ok then table.insert(Sim.errors, c.name .. " hour tab: " .. err) end
    end
    for _, f in ipairs(c.frames) do
        if f._scripts.OnEnter then pcall(f._scripts.OnEnter, f) end
    end
end

-- The hour ends.
for _, c in ipairs({ A, B, C }) do c.prints = {} end
local xpBefore = A.env.JumpCounterDB.account.crownXP or 0
now = Sim.base + Sim.now
Sim.Advance(3600 - now % 3600 + 15, 1)
local a = A.env.JumpCounterDB.account
check(a.crowns == 1, "Zivv won 1 crown")
check((a.crownXP or 0) - xpBefore == 50, "...and 50 bonus XP")
check(a.done and a.done.crown1, "...and the first crown challenge")
check(printed(A, "You won the crown with 40 jumps"), "Zivv is told they won the hour")
check(printed(B, "Zivv Gg won the crown with 40 jumps"), "Lo sees who won the hour")
check(printed(C, "Zivv Gg won the crown"), "Bror (Horde, Battle.net) sees who won the hour")
check(not printed(B, "You won the crown"), "Lo didn't win")

-- New hour: everyone starts from 0, nobody holds it yet.
for _, c in ipairs({ A, B, C }) do c.prints = {} end
jumps(B, 5)
Sim.Advance(60, 1)
check(not printed(A, "took the crown"), "fresh hour: no crown yet")
local loAtZ
for k, d in pairs(A.env.JumpCounterDB.peers) do if (d.display or k):find("Lo Oz", 1, true) then loAtZ = d end end
check(loAtZ and loAtZ.hour == 5, "Lo's hour count starts over (" .. tostring(loAtZ and loAtZ.hour) .. ")")
-- Early in the hour the crown changes hands without chat lines.
for _, c in ipairs({ A, B, C }) do c.prints = {} end
jumps(B, 30)
Sim.Advance(40, 0.5)
check(not printed(A, "took the crown") and not printed(B, "You took the crown"),
    "no 'took the crown' lines in the hour's first 20 minutes")
-- Crowns won are shared.
Sim.Advance(120, 1)
local zAtLo
for k, d in pairs(B.env.JumpCounterDB.peers) do if (d.display or k):find("Zivv Gg", 1, true) then zAtLo = d end end
check(zAtLo and zAtLo.crowns == 1, "Lo sees Zivv's crown count")

check(#Sim.errors == 0, "no Lua errors")
for i, e in ipairs(Sim.errors) do if i <= 5 then log("ERR " .. e) end end
return table.concat(out, "\n")
