-- 1.8.10: players who've gone quiet drop off the leaderboard - 14 days for
-- anyone, 3 days for rows from versions before 1.1.0 (no account id). That
-- also clears a leftover row for a friend's alt ("Small Nose", listed by the
-- account as just "Small"). A shared first name alone never removes a row.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local now = math.floor(Sim.base + Sim.now)
local day = 86400
local function row(display, acct, daysAgo, extra)
    local r = { total = 100, class = "MAGE", display = display, acct = acct, seen = now - daysAgo * day,
        guid = "G-" .. display, version = acct and "1.8.8" or "0.7.0" }
    for k, v in pairs(extra or {}) do r[k] = v end
    return r
end
local saved = { account = { id = "zacct", prestigeModel = 3, challengeXP = 0, done = {}, stats = {} }, chars = {},
    ui = {}, settings = {}, peers = {
        ["Flint-Realm"] = row("Flint Looz", "flint", 0.1, { characters = "Lo Oz=35386,Flint Looz=15389,Small=123" }),
        ["Small-Realm"] = row("Small Nose", nil, 4),            -- Flint's alt, from before accounts
        ["Small2-Realm"] = row("Small Feet", nil, 1),           -- another player with the same first name
        ["Other-Realm"] = row("Other Nose", nil, 1),            -- someone else, old version, seen yesterday
        ["Don-Realm"] = row("Don Holmyz", nil, 4.4),            -- old version, quiet for 4 days
        ["Away-Realm"] = row("Away Tenday", "away", 10),        -- on holiday
        ["Gone-Realm"] = row("Gone Longago", "gone", 20),       -- quit
    } }
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1, saved = saved })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-B", bnet = 2 })
A:Fire("PLAYER_LOGIN"); B:Fire("PLAYER_LOGIN")
local peers = A.env.JumpCounterDB.peers
check(peers["Don-Realm"] == nil, "an old-version player quiet for 4 days is gone at login")
check(peers["Gone-Realm"] == nil, "a player quiet for 20 days is gone")
check(peers["Away-Realm"] ~= nil, "a player quiet for 10 days is still there")
check(peers["Other-Realm"] ~= nil, "an old-version player seen yesterday is still there")
-- A score arrives (Lo jumps): leftover rows are checked.
for _ = 1, 3 do B:Jump(); Sim.Advance(1, 0.1) end
Sim.Advance(60, 1)
check(peers["Small-Realm"] == nil, "\"Small Nose\" (old version, quiet for 4 days) is gone")
check(peers["Small2-Realm"] ~= nil, "\"Small Feet\", another player with the same first name, stays - although Flint's account lists a \"Small\"")
check(peers["Flint-Realm"] ~= nil and peers["Other-Realm"] ~= nil, "Flint and the unrelated \"Other Nose\" stay")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
