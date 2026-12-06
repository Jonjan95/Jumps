-- 1.8.14: the combo - counted jumps in a row with no more than 2 seconds
-- between them. Shown above the on-screen counter from 5 up; the longest is
-- kept, and a new best of 25 or more is said in chat when the combo ends.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function count(c, pat)
    local n = 0
    for _, p in ipairs(c.prints) do if strip(p):find(pat) then n = n + 1 end end
    return n
end
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1 })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-B", bnet = 2 })
A:Fire("PLAYER_LOGIN")
B:Fire("PLAYER_LOGIN")
Sim.Advance(20, 0.5)
local st = A.env.JumpCounterDB.account.stats
local text = A.env.JumpCounterFrame and A.env.JumpCounterFrame.combo
check(text ~= nil, "the counter has a combo text")
text = text or {}

for i = 1, 4 do A:Jump(); Sim.Advance(0.9, 0.1) end
check(st.bestCombo == 4 and not text._shown, "4 in a row: counted, not shown yet")
for i = 1, 26 do A:Jump(); Sim.Advance(0.9, 0.1) end
check(st.bestCombo == 30, ("30 jumps 0.9 s apart are a combo of 30 (%s)"):format(tostring(st.bestCombo)))
check(text._shown and strip(text._text or "") == "Combo x30", ("the counter shows it (%s)"):format(strip(text._text or "")))
check(count(A, "New best combo") == 0, "nothing in chat while it's running")
Sim.Advance(3, 0.1)
check(not text._shown, "2 seconds without a jump: the combo is over")
check(count(A, "New best combo: 30 jumps in a row") == 1, "the new best is said once, when it ends")

for i = 1, 4 do A:Jump(); Sim.Advance(2.5, 0.1) end
check(st.bestCombo == 30 and not text._shown, "jumps 2.5 s apart are no combo")
for i = 1, 10 do A:Jump(); Sim.Advance(1.8, 0.1) end
check(strip(text._text or "") == "Combo x10" and text._shown, "jumps 1.8 s apart are")
Sim.Advance(3, 0.1)
check(st.bestCombo == 30 and count(A, "New best combo") == 1, "a shorter combo isn't a new best")

for i = 1, 31 do A:Jump(); Sim.Advance(0.9, 0.1) end
Sim.Advance(2.5, 0.1)
A:Jump()
check(st.bestCombo == 31 and count(A, "New best combo: 31") == 1, "a longer one is, also when the next jump ends it")
-- Others see your longest combo; the session line is back when it's over.
Sim.Advance(90, 1)
local session = A.env.JumpCounterFrame.session
check(session and session._shown ~= false and not text._shown, "the week / session line is back after the combo")
local seen
for _, d in pairs(B.env.JumpCounterDB.peers) do if d.display == "Zivv Gg" then seen = d end end
check(seen and seen.combo == 31, ("a guildmate sees the longest combo (%s)"):format(tostring(seen and seen.combo)))
check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
