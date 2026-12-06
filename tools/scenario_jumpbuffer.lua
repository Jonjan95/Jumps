-- Jump detection against a model of the game built from a real /jumps trace
-- (see scenario_tracereplay.lua for the recording itself):
--   * on land, only a press while on the ground jumps; a key still held when
--     you land does NOT jump again
--   * at the water surface, a key still held when you come back down onto the
--     water hops you straight out again ("submerged" for one frame, never
--     "swimming"); released before that, you land in the water and swim
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end

local DT = 1 / 120                    -- ~107 fps in the trace
local AIR = 0.82                      -- a flat-ground jump
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guid = "P-A", bnet = 1 })
A:Fire("PLAYER_LOGIN")
A.falling, A.keyHeld, A.landAt, A.air, A.realJumps = false, false, 0, AIR, 0

local function GameJump(c)
    c.falling, c.swimming, c.submerged, c.landAt = true, false, false, Sim.now + c.air
    c.realJumps = c.realJumps + 1
end
-- One frame: the game moves the player, then the addon's OnUpdate runs.
local function Frame()
    local c = A
    if c.rehopNext then
        c.rehopNext = nil
        GameJump(c)                                    -- straight back out of the water
    elseif c.falling and Sim.now >= c.landAt then
        if c.water then
            c.submerged = true
            if c.keyHeld then c.rehopNext = true      -- touching the surface with the key down
            else c.falling, c.swimming = false, true end
        else
            c.falling = false
        end
    end
    Sim.Advance(DT, DT)
end
local function Wait(sec) for _ = 1, math.floor(sec / DT + 0.5) do Frame() end end
local function Press(c)
    c.keyHeld = true
    if not c.falling then GameJump(c) end             -- the game jumps first, then our hook runs
    c:Jump()
end
local function Release(c) c.keyHeld = false; c:KeyUp() end
local function Tap(c, holdFor) Press(c); Wait(holdFor or 0.1); Release(c) end
local function Total() for _, d in pairs(A.env.JumpCounterDB.chars) do return d.total end end
Wait(2)

-- 1. Pressing after landing.
local t0, r0 = Total(), A.realJumps
for _ = 1, 10 do Tap(A); Wait(AIR + 0.15 - 0.1) end
Wait(1)
check(Total() - t0 == 10 and A.realJumps - r0 == 10, ("pressing after landing: 10 jumps, 10 counted (%d)"):format(Total() - t0))

-- 2. Mashing (5 presses a second, as in the trace): every real jump counts, nothing extra.
t0, r0 = Total(), A.realJumps
for _ = 1, 50 do Tap(A, 0.09); Wait(0.09) end
Wait(1)
check(Total() - t0 == A.realJumps - r0, ("mashing on land: %d real jumps, %d counted"):format(A.realJumps - r0, Total() - t0))

-- 3. Key held through the landing: no new jump in game, none counted.
t0, r0 = Total(), A.realJumps
for _ = 1, 5 do Tap(A); Wait(AIR - 0.1 - 0.05); Tap(A, 0.2); Wait(0.5) end
check(A.realJumps - r0 == 5 and Total() - t0 == 5, ("held through landing adds nothing (%d real, %d counted)"):format(A.realJumps - r0, Total() - t0))

-- 4. Stuck against a tree or wall: tiny hops that land early (0.3 s, and the
--    0.1 s ones from the trace). They count no faster than normal jumps do:
--    at most one per 0.82 s - so no more than real jumping in a 30 s duel.
for _, air in ipairs({ 0.3, 0.1 }) do
    Wait(1)
    t0, r0 = Total(), A.realJumps
    A.air = air
    local started = Sim.now
    while Sim.now - started < 30 do Tap(A, 0.05); Wait(0.1) end
    A.air = AIR
    Wait(1)
    check(Total() - t0 <= 37 and Total() - t0 >= 30 and A.realJumps - r0 > 60,
        ("stuck hops of %.1f s for 30 s: %d hops, %d counted (a normal jumper gets 36)"):format(
            air, A.realJumps - r0, Total() - t0))
end
-- ...and normal jumping right after is counted in full again.
Wait(1)
t0, r0 = Total(), A.realJumps
for _ = 1, 10 do Tap(A); Wait(AIR + 0.05 - 0.1) end
Wait(1)
check(Total() - t0 == 10 and A.realJumps - r0 == 10, ("normal jumps after being stuck: 10 counted (%d)"):format(Total() - t0))

-- 5. Running uphill: you land sooner (0.70 s at 10 degrees, 0.55 s at 20). Every jump counts.
for _, air in ipairs({ 0.70, 0.55 }) do
    A.air = air
    t0, r0 = Total(), A.realJumps
    for _ = 1, 10 do Tap(A); Wait(air + 0.06 - 0.1) end
    Wait(1)
    check(A.realJumps - r0 == 10 and Total() - t0 == 10,
        ("uphill, %.2f s in the air: 10 counted (%d real, %d counted)"):format(air, A.realJumps - r0, Total() - t0))
end
A.air = AIR

-- 6. Water surface: mashing, so some hops start from swimming and some straight
--    off the surface with the key still down. Every real hop counts.
A.water, A.air, A.swimming, A.submerged, A.falling = true, 0.95, true, true, false
Wait(1)
for _, pattern in ipairs({ { 0.09, 0.09 }, { 0.1, 0.08 }, { 0.12, 0.06 } }) do
    t0, r0 = Total(), A.realJumps
    for _ = 1, 60 do Tap(A, pattern[1]); Wait(pattern[2]) end
    Wait(2)
    check(r0 ~= A.realJumps and Total() - t0 == A.realJumps - r0,
        ("water mashing (%.2f/%.2f): %d real hops, %d counted"):format(pattern[1], pattern[2], A.realJumps - r0, Total() - t0))
end
-- 7. Slow surface hops (press once you're swimming again).
t0, r0 = Total(), A.realJumps
for _ = 1, 10 do Tap(A); Wait(1.1) end
check(A.realJumps - r0 == 10 and Total() - t0 == 10, ("slow surface hops: 10 counted (%d)"):format(Total() - t0))
-- 8. Jumping into the water from land (no press at the touch): no extra count.
A.water, A.swimming, A.submerged = false, false, false
Wait(1)
t0 = Total()
Tap(A); A.water = true; Wait(2)
check(Total() - t0 == 1, ("jumping in from the shore counts once (%d)"):format(Total() - t0))
A.water, A.swimming, A.submerged = false, false, false

-- 9. Under water (water breathing, or holding your breath - no difference):
--    pressing jump just swims you up, you never leave the water. Nothing counts.
A.water, A.swimming, A.submerged, A.falling = true, true, true, false
local gameJump = GameJump
GameJump = function() end                        -- under water a press doesn't hop
Wait(1)
t0 = Total()
for _ = 1, 30 do Tap(A, 0.1); Wait(0.15) end
Wait(1)
check(Total() - t0 == 0, ("mashing jump under water counts nothing (%d)"):format(Total() - t0))
GameJump = gameJump
A.water, A.swimming, A.submerged = false, false, false

-- 10. Netted, stunned or sitting (1.8.10): the key press is reported, but the
--     character doesn't leave the ground. One press may slip through; the
--     rest count nothing - and real jumps afterwards all count again.
A.air = AIR                                             -- (on land again)
Wait(2)
t0, r0 = Total(), A.realJumps
GameJump = function() end
for _ = 1, 40 do Tap(A, 0.08); Wait(0.17) end           -- 10 seconds of spamming
GameJump = gameJump
check(Total() - t0 <= 1, ("40 presses while held in place: %d counted (was 20)"):format(Total() - t0))
Wait(1)
t0, r0 = Total(), A.realJumps
for _ = 1, 10 do Tap(A); Wait(AIR + 0.05 - 0.1) end
Wait(1)
check(Total() - t0 == 10 and A.realJumps - r0 == 10, ("free again: 10 jumps, 10 counted (%d)"):format(Total() - t0))
-- ...and a second time, the same.
GameJump = function() end
t0 = Total()
for _ = 1, 20 do Tap(A, 0.08); Wait(0.17) end
GameJump = gameJump
check(Total() - t0 <= 1, ("held in place again: %d counted"):format(Total() - t0))
Wait(1)
t0 = Total()
for _ = 1, 5 do Tap(A); Wait(AIR + 0.05 - 0.1) end
Wait(1)
check(Total() - t0 == 5, ("and free again: 5 of 5 (%d)"):format(Total() - t0))

-- 11. A jump pressed on the very frame you land (1.8.10): the game jumps again
--     at once, and the addon never sees a frame on the ground - the press
--     looks like one in mid-air. It's counted when you do land.
Wait(2)
t0, r0 = Total(), A.realJumps
for _ = 1, 5 do
    Press(A); Wait(0.1); Release(A)                 -- a normal jump...
    Wait(AIR - 0.1 - DT)
    A.landAt = Sim.now + A.air                      -- ...lands and takes off again in the same frame
    A.realJumps = A.realJumps + 1
    A.keyHeld = true; A:Jump()                      -- (the press, seen while still "falling")
    Wait(0.1); Release(A)
    Wait(AIR + 0.3)
end
check(A.realJumps - r0 == 10 and Total() - t0 == 10,
    ("5 jumps each followed by one on the landing frame: %d real, %d counted"):format(A.realJumps - r0, Total() - t0))
-- Mashing through one normal jump adds nothing...
Wait(1)
t0, r0 = Total(), A.realJumps
Press(A); Wait(0.08); Release(A)
for _ = 1, 4 do Wait(0.09); A.keyHeld = true; A:Jump(); Wait(0.08); Release(A) end
Wait(1)
check(A.realJumps - r0 == 1 and Total() - t0 == 1, ("mashing during one jump: 1 counted (%d)"):format(Total() - t0))
-- ...and neither does mashing during a long fall (2.5 s).
A.air = 2.5
t0, r0 = Total(), A.realJumps
Press(A); Wait(0.08); Release(A)
for _ = 1, 13 do Wait(0.09); A.keyHeld = true; A:Jump(); Wait(0.08); Release(A) end
A.air = AIR
Wait(1.5)
check(A.realJumps - r0 == 1 and Total() - t0 == 1, ("mashing during a long fall: 1 counted (%d)"):format(Total() - t0))

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
