-- The window's look (1.8.6): a header on every tab (name, rank, jump level,
-- XP bar), medals for places 1-3, the gap to the player above you under the
-- leaderboard, and the on-screen counter with level, XP bar and your place.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end
local function strip(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end

local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "P-A", bnet = 1 })
local B = Sim.NewClient({ name = "Lo", fullName = "Lo Oz", guild = "G", guid = "P-B", bnet = 2 })
A.env.JumpCounter_MediaLoaded = 2              -- A has restarted since the update, B hasn't
for _, c in ipairs({ A, B }) do c:Fire("PLAYER_LOGIN") end
Sim.Advance(20, 1)
for _ = 1, 30 do B:Jump(); Sim.Advance(0.7, 0.1) end
for _ = 1, 5 do A:Jump(); Sim.Advance(0.7, 0.1) end
Sim.Advance(70, 1)

-- Every text shown anywhere (raw and without colours).
local function Texts(c)
    local raw, plain = {}, {}
    for _, o in ipairs(c.objects) do
        if type(o._text) == "string" and o._text ~= "" then raw[o._text] = true; plain[strip(o._text)] = true end
    end
    return raw, plain
end
local function Has(set, pat) for t in pairs(set) do if t:find(pat) then return t end end end

for _, c in ipairs({ A, B }) do c:Slash("counter"); c:Slash("board") end
local rawA, plainA = Texts(A)
local rawB, plainB = Texts(B)

check(Has(plainA, "Zivv Gg$") and Has(plainA, "^Jump level 1$"), "header: name and jump level")
check(Has(plainA, "^XP 5 / 60$"), "header: XP bar says \"XP 5 / 60\"")
-- A leaderboard nobody has sorted yet opens on "This hour" (1.8.7).
check(A.env.JumpCounterDB.ui.boardMode == nil and Has(plainA, "^25 jumps this hour behind Lo Oz$"),
    "opens sorted by this hour: \"25 jumps this hour behind Lo Oz\" (" .. tostring(Has(plainA, "behind")) .. ")")
check(Has(plainB, "^In the lead, 25 jumps this hour ahead of Zivv Gg$"), "Lo: \"In the lead, 25 jumps this hour ahead of Zivv Gg\"")
check(rawA["|cff2a16001|r"] and rawA["|cff2a16002|r"], "medals: places 1 and 2 are dark numbers on a medal")
check(rawB["|cffffd1001.|r"] and rawB["|cffd0d8e62.|r"], "game not restarted: gold and silver numbers instead")
check(Has(plainA, "^#2$") and Has(plainB, "^#1$"), "counter: your place (#2 for Zivv, #1 for Lo)")
check(Has(plainA, "^Level 1$") and Has(plainA, "^Week 5   Session 5$"), "counter: level, week and session")

-- 1.8.9: no "This week" column, a "Best duel" one instead.
local headers = {}
for _, o in ipairs(A.objects) do if o._text == "Best duel" or o._text == "This week" or o._text == "Wins" then headers[o._text] = (headers[o._text] or 0) + 1 end end
check(headers["Best duel"] == 1 and headers["Wins"] == 1, "leaderboard has a \"Best duel\" column next to \"Wins\"")

-- Another column: the gap follows it, and the choice is kept.
A.env.JumpCounterDB.ui.boardMode = "all"
pcall(A.env.JumpCounterMain.Refresh, A.env.JumpCounterMain)
rawA, plainA = Texts(A)
check(Has(plainA, "^25 jumps behind Lo Oz$"), "sorted by total: \"25 jumps behind Lo Oz\"")
A.env.JumpCounterDB.ui.boardMode = "level"
local main = A.env.JumpCounterMain
check(pcall(main.Refresh, main), "sorting by level refreshes")
rawA, plainA = Texts(A)
check(Has(plainA, "^25 XP behind Lo Oz$"), "sorted by level: \"25 XP behind Lo Oz\"")
A.env.JumpCounterDB.ui.boardMode = "deaths"
pcall(main.Refresh, main)
rawA, plainA = Texts(A)
check(not Has(plainA, "behind"), "sorted by deaths: no gap line")

-- Overview tab: only the next rank and prestige line above the stats.
A.env.JumpCounterDB.ui.mainTab = "overview"
main:Hide(); main:Show()
rawA, plainA = Texts(A)
check(Has(plainA, "^Next rank: ") and not Has(plainA, "^Prestige at jump level") and not Has(plainA, "there$"), "Overview: next rank bar, no prestige line before level 100")
check(Has(plainA, "^Total jumps$") and Has(plainA, "^#2 of 2$") and Has(plainA, "^Duel rank  %-  0 wins$"), "Overview: tiles (total, place, duel rank)")
check(Has(plainA, "^Today$") and Has(plainA, "^5$") and Has(plainA, "^Best hour$"), "Overview: last 7 days chart and records")
check(Has(plainA, "^%+%d+ XP$") and Has(plainA, "^Your numbers$"), "Overview: closest challenges and the rest of the numbers")
-- Challenges tab: a bar with how many are done, rewards and progress per row.
A.env.JumpCounterDB.ui.mainTab = "challenges"
main:Hide(); main:Show()
rawA, plainA = Texts(A)
check(Has(plainA, "^%d+ / 108$") and Has(plainA, "^complete  %-  %+[%d,]+ XP earned$"), "Challenges: \"n / 100\" bar and XP earned")
check(Has(plainA, "^%+125 XP$") and Has(plainA, "^%d+ / 100$"), "Challenges: rows show the reward and progress (n / 100)")
check(Has(plainA, "^New challenges in ") and Has(plainA, "^%+100 XP$"), "Challenges: today's three with their rewards")

check(#Sim.errors == 0, "no errors")
for i, e in ipairs(Sim.errors) do if i <= 3 then table.insert(out, "  " .. e) end end
return table.concat(out, "\n")
