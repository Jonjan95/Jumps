-- Scenario: someone installs the addon mid-hour. Do they see this hour's
-- jumpers (and the crown holder) right away?
local Sim = ...
local out = {}
local function log(s) table.insert(out, s) end
local function check(cond, what) log((cond and "PASS  " or "FAIL  ") .. what) end
local function jumps(c, n) for i = 1, n do c:Jump(); Sim.Advance(0.9, 0.1) end end
local function hourOf(c, name)
    for k, d in pairs(c.env.JumpCounterDB.peers) do
        if (d.display or k):find(name, 1, true) then return d.hour, d.hourId end
    end
end

local now = Sim.base + Sim.now
Sim.Advance(3600 - now % 3600 + 5, 1)

local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "Player-1-A", bnet = 101, class = "PALADIN" })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "Player-1-B", bnet = 102, class = "HUNTER" })
for _, c in ipairs({ A, B }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 0.5)
jumps(A, 40)
jumps(B, 30)
Sim.Advance(120, 1)

-- Case 1: the others keep jumping when the newcomer arrives.
local N = Sim.NewClient({ name = "Ny", fullName = "Ny Spelare", guild = "G", guid = "Player-1-N", bnet = 103, class = "MAGE" })
N:Fire("PLAYER_LOGIN")
Sim.Advance(30, 0.5)
log("newcomer after 30 s (others idle): Zivv=" .. tostring((hourOf(N, "Zivv Gg"))) .. " Lo=" .. tostring((hourOf(N, "Lo Oz"))))
check(hourOf(N, "Zivv Gg") == 40, "newcomer sees Zivv's 40 jumps this hour while Zivv stands still")
check(hourOf(N, "Lo Oz") == 30, "newcomer sees Lo's 30 jumps this hour")

-- Idle players who only answered the newcomer aren't "jumping right now":
-- no duel with them.
Sim.Advance(400, 1)                -- everyone idle for over 5 minutes
N.prints = {}
N:Slash("duel")
local nobody = false
for _, p in ipairs(N.prints) do if p:find("Nobody to duel") then nobody = true end end
check(nobody, "idle players aren't picked for a duel")
-- Once Lo jumps again, Lo can be picked.
jumps(B, 5)
Sim.Advance(40, 0.5)
N.prints = {}
N:Slash("duel")
local challenged = false
for _, p in ipairs(N.prints) do if p:find("Challenging") and p:find("Lo Oz") then challenged = true end end
check(challenged, "a player who jumps again can be picked")
check(#Sim.errors == 0, "no Lua errors")
for i, e in ipairs(Sim.errors) do if i <= 5 then log("ERR " .. e) end end
return table.concat(out, "\n")
