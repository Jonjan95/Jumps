-- Two players who are only on each other's in-game friends list (no guild,
-- no Battle.net), with Forever's two-part names. The friends list may show
-- a name differently from how whispers arrive. Does "this hour" stay live?
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
for _, format in ipairs({ "first name", "full name", "full name-realm" }) do
    local function shown(n, full)
        if format == "first name" then return n end
        if format == "full name" then return full end
        return full .. "-Realm"
    end
    local now = Sim.base + Sim.now
    Sim.Advance(3600 - now % 3600 + 5, 1)
    local S = Sim.NewClient({ name = "Systemets", fullName = "Systemets Stamkund", guid = "P-S" .. format,
        friends = { shown("Akropil", "Akropil Resotrange") } })
    local K = Sim.NewClient({ name = "Akropil", fullName = "Akropil Resotrange", guid = "P-K" .. format,
        friends = { shown("Systemets", "Systemets Stamkund") } })
    S:Fire("PLAYER_LOGIN"); K:Fire("PLAYER_LOGIN")
    Sim.Advance(20, 0.5)
    for m = 1, 10 do
        for s = 1, 60 do S:Jump(); if s % 2 == 0 then K:Jump() end Sim.Advance(1, 0.5) end
    end
    local hid = math.floor((Sim.base + Sim.now) / 3600)
    local function seen(viewer, name)
        for _, d in pairs(viewer.env.JumpCounterDB.peers) do
            if d.display == name and d.hourId == hid then return d.hour or 0 end
        end
        return 0
    end
    local sReal, kReal = S.env.JumpCounterDB.account.hour, K.env.JumpCounterDB.account.hour
    local kSeesS, sSeesK = seen(K, "Systemets Stamkund"), seen(S, "Akropil Resotrange")
    table.insert(out, ("[%s] Systemets %d, Akropil sees %d | Akropil %d, Systemets sees %d")
        :format(format, sReal, kSeesS, kReal, sSeesK))
    check(sReal - kSeesS <= 40 and kReal - sSeesK <= 40, "friends list shows " .. format .. ": both stay live")
    S.offline, K.offline = true, true
end
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
