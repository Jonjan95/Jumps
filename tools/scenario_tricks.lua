-- 1.8.15: tricks - the kind of jump, judged on landing: a full turn in the
-- air (360, or 720 for two), travelling backwards or sideways, a long drop
-- you survive. Shown on the counter for a moment (next to the combo),
-- counted in stats.tricks, and said in chat the first time only. Inside
-- instances the game gives no facing or position: only the drop works.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function count(c, pat)
    local n = 0
    for _, p in ipairs(c.prints) do if strip(p):find(pat) then n = n + 1 end end
    return n
end
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guid = "P-A", bnet = 1 })
A.facing, A.north, A.west = 0, 100, 100
A:Fire("PLAYER_LOGIN")
Sim.Advance(20, 0.5)
local st = A.env.JumpCounterDB.account.stats
local f = A.env.JumpCounterFrame
local function line() return f.combo._shown and strip(f.combo._text or "") or nil end
local function tricks(kind) return (st.tricks or {})[kind] or 0 end

-- One jump: `air` seconds in the air, turning `turn` radians and moving
-- (north, west) yards on the way. Lands, then stands for `rest` seconds.
local DT = 0.02
local function Jump(air, turn, north, west, rest)
    A:Jump()
    A.falling = true
    local steps = math.floor(air / DT + 0.5)
    for _ = 1, steps do
        A.facing = A.facing and (A.facing + (turn or 0) / steps) % (2 * math.pi)
        if A.north then A.north, A.west = A.north + (north or 0) / steps, A.west + (west or 0) / steps end
        Sim.Advance(DT, DT)
    end
    A.falling = false
    Sim.Advance(DT, DT)
    local shown = line()
    Sim.Advance(rest or 4, 0.1)
    return shown
end

check(Jump(0.82, 0, 6, 0) == nil and st.tricks == nil, "a normal jump forwards is no trick")
check(Jump(0.82, math.rad(200), 6, 0) == nil, "half a turn isn't one either")

check(Jump(0.82, 2 * math.pi, 6, 0) == "360!", "a full turn in the air: \"360!\" on the counter")
check(tricks("spin") == 1 and count(A, "New trick landed: 360!") == 1, "counted, and said in chat the first time")
check(line() == nil and f.session._shown ~= false, "the week / session line comes back after a moment")
check(Jump(0.82, -2 * math.pi, 6, 0) == "360!" and tricks("spin") == 2, "turning the other way counts too")
check(count(A, "New trick landed: 360!") == 1, "...without another chat line")
check(Jump(1.2, 4 * math.pi, 6, 0) == "720!" and tricks("spin2") == 1 and tricks("spin") == 2, "two full turns: 720, not also a 360")

A.facing = 0                                              -- facing north
check(Jump(0.82, 0, -5, 0) == "Backwards jump!" and tricks("back") == 1, "travelling south while facing north: backwards")
check(Jump(0.82, 0, 0, 5) == "Sideways jump!" and tricks("side") == 1, "travelling west while facing north: sideways")
check(Jump(0.82, 0, 0, -5) == "Sideways jump!" and tricks("side") == 2, "...and east")
A.facing = math.pi / 2                                    -- facing west
check(Jump(0.82, 0, 0, 5) == nil, "facing west and travelling west is forwards")
check(Jump(0.82, 0, 0, -5) == "Backwards jump!", "facing west and travelling east: backwards")
check(Jump(0.82, 0, -1, 0) == nil, "barely moving is neither")
A.facing = 0
check(Jump(0.82, 2 * math.pi, -5, 0) == "360!" and tricks("back") == 2, "spinning: no backwards on top")

check(Jump(2.0, 0, 3, 0) == "Big air!" and tricks("air") == 1, "two seconds in the air: big air")
check(Jump(2.0, 2 * math.pi, 3, 0) == "360 + Big air!", "a spin on the way down: both")
A.dead = true
check(Jump(2.5, 2 * math.pi, 3, 0) == nil and tricks("air") == 2, "landing dead: nothing")
A.dead = false

-- Next to the combo.
for _ = 1, 6 do Jump(0.82, 0, 6, 0, 0.1) end
check(Jump(0.82, 2 * math.pi, 6, 0, 0.1) == "Combo x7  360!", "with a combo running: both on the line")
Sim.Advance(5, 0.1)

-- In an instance: no facing, no position.
local before = tricks("spin")
A.facing, A.north, A.west = nil, nil, nil
check(Jump(0.82, 0, 0, 0) == nil and tricks("spin") == before, "in an instance: no turn or travel to see")
check(Jump(2.0, 0, 0, 0) == "Big air!", "...but the drop still counts")

-- The Overview row and its tooltip.
local shown = {}
local GT = A.env.GameTooltip
GT.AddLine = function(self, t) table.insert(shown, strip(t)) end
A:Slash("")
for _, fr in ipairs(A.frames) do if fr._scripts.OnEnter then pcall(fr._scripts.OnEnter, fr) end end
local body
for _, l in ipairs(shown) do if l:find("360: ") then body = l end end
check(body and body:find("Backwards jump: 2") and body:find("You've found them all"),
    "the Overview tooltip lists what you've landed")

-- 1.8.15: challenges on spins, backwards / sideways jumps and the combo.
local done = A.env.JumpCounterDB.account.done
check(not done.spin1 and not done.whirl1, "the spin challenges aren't done after a handful")
A.facing, A.north, A.west = 0, 100, 100
for _ = 1, 25 do Jump(0.82, 2 * math.pi, 6, 0, 0.1) end
check(done.spin1 ~= nil, "25 full turns: the first spin challenge")
check(done.whirl1 ~= nil and st.bestSpinRow >= 10, ("10 of them in a row: the in-a-row one (%s)"):format(tostring(st.bestSpinRow)))
check(count(A, "Challenge complete: Dizzy") == 1, "said in chat once")
Jump(0.82, 0, 6, 0, 0.1)
Jump(0.82, 2 * math.pi, 6, 0, 0.1)
local row = st.bestSpinRow
Jump(0.82, 0, 6, 0, 0.1)
check(st.bestSpinRow == row, "a jump without a spin starts the row over")
st.bestCombo = 99
for _ = 1, 3 do Jump(0.82, 0, 6, 0, 0.1) end
check(done.combo1 == nil or st.bestCombo >= 100, "the combo challenge follows the longest combo")
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
