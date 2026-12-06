-- Replays a real /jumps trace recorded in game (jumptrace1.txt: Zivv hopping
-- on land and mashing jump at a water surface, 1.8.4 test build) through the
-- addon: the game state each frame, every press and every key release.
-- The recording has 43 real jumps: 26 on land, 9 out of swimming and 8 hops
-- straight back out of the water (key still down when touching the surface).
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end

-- jumptrace2.txt: running and mashing jump on land, 48 counted in game. It
-- also has 3 tiny hops (0.03-0.13 s in the air, jumping against a ledge)
-- that are too soon after a counted jump and rightly not counted.
local function Replay(file, n, expected, what)
    local A = Sim.NewClient({ name = "Zivv" .. n, fullName = "Zivv Gg" .. n, guid = "P-A" .. n, bnet = n })
    A:Fire("PLAYER_LOGIN")
    Sim.Advance(5, 0.1)
    local function Total() for _, d in pairs(A.env.JumpCounterDB.chars) do return d.total end end
    local offset
    local t0 = Total()
    for line in Sim.read(file):gmatch("[^\n]+") do
        local t, rest = line:match("^(%d+%.%d+) (.*)$")
        if t then
            t = tonumber(t)
            if not offset then offset = Sim.now + 0.01 - t end
            local at = t + offset
            if at > Sim.now then Sim.Advance(at - Sim.now, at - Sim.now) end
            if rest:find("^fall=") then
                local f, s, m = rest:match("fall=(%d) swim=(%d) sub=(%d)")
                A.falling, A.swimming, A.submerged = f == "1", s == "1", m == "1"
                Sim.Advance(0.001, 0.001)       -- the frame's OnUpdate
            elseif rest:find("^PRESS") then
                A.falling = rest:find("fall=true") ~= nil
                A.swimming = rest:find("swimNow=true") ~= nil
                A:Jump()
            end
        end
    end
    Sim.Advance(1, 0.05)
    local got = Total() - t0
    check(got == expected, ("%s: %d counted (%d)"):format(what, expected, got))
    A.offline = true
end
Replay("jumptrace1.txt", 1, 43, "trace 1 (land + water surface) counts all 43 real jumps")
-- 1.8.10: that trace also has three jumps pressed on the very frame of a
-- landing (the air time doubles, with no frame on the ground in between),
-- which 1.8.4 skipped. Two are counted now; the third came down after only
-- 0.41 s and the jump after it falls inside the 0.5 s minimum.
Replay("jumptrace2.txt", 2, 50, "trace 2 (running on land): the 48 counted in game plus 2 jumps pressed on a landing frame")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
