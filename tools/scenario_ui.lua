-- The main window, twice: "Native" acts like a client that has Blizzard's
-- frame templates (ButtonFrameTemplate, PanelTabButtonTemplate, ...),
-- "Plain" like one without them (fallback look). Open every tab, sort by
-- every column, hide completed challenges, hover everything.
local Sim = ...
local out = {}
local function check(c, w) table.insert(out, (c and "PASS  " or "FAIL  ") .. w) end

local N = Sim.NewClient({ name = "Native", fullName = "Native Look", guild = "G", guid = "P-N", bnet = 1, version = "1.8.2" })
local P = Sim.NewClient({ name = "Plain", fullName = "Plain Look", guild = "G", guid = "P-P", bnet = 2, version = "1.8.2" })

-- Give N the template parts real WoW would create.
local e = N.env
local orig = e.CreateFrame
local tabSet, portraitSet = {}, 0
e.CreateFrame = function(kind, name, parent, template)
    local f = orig(kind, name, parent, template)
    if template == "ButtonFrameTemplate" then
        rawset(f, "Inset", orig("Frame"))
        rawset(f, "CloseButton", orig("Button"))
        rawset(f, "TitleText", f:CreateFontString())
        rawset(f, "PortraitContainer", { portrait = f:CreateTexture() })
    elseif template == "PanelTabButtonTemplate" then
        rawset(f, "Left", f:CreateTexture())
        rawset(f, "LeftActive", f:CreateTexture())
    end
    return f
end
e.PanelTemplates_SetNumTabs = function(frame, n) frame.numTabs = n end
e.PanelTemplates_SetTab = function(frame, i) table.insert(tabSet, i) end
e.PanelTemplates_TabResize = function() end
e.SetPortraitTexture = function() portraitSet = portraitSet + 1 end

for _, c in ipairs({ N, P }) do c:Fire("PLAYER_LOGIN") end
for i = 1, 30 do N:Jump(); P:Jump(); Sim.Advance(0.9, 0.1) end
Sim.Advance(40, 0.5)

for _, c in ipairs({ N, P }) do
    local env = c.env
    local before = #Sim.errors
    c:Slash("")
    local main = env.JumpCounterMain
    check(main and main:IsShown(), c.name .. ": /jumps opens the window")
    -- Click every bottom tab.
    for i, id in ipairs({ "overview", "board", "challenges", "settings" }) do
        local tab = env["JumpCounterMainTab" .. i]
        if tab and tab._scripts.OnClick then pcall(tab._scripts.OnClick, tab) end
        check(env.JumpCounterDB.ui.mainTab == id, c.name .. ": tab " .. i .. " opens " .. id)
    end
    -- Sort by every column.
    c:Slash("board")
    for _, mode in ipairs({ "all", "hour", "week", "rate", "level", "deaths", "duels", "wins", "bogus" }) do
        env.JumpCounterDB.ui.boardMode = mode
        local ok, err = pcall(main.Refresh, main)
        if not ok then table.insert(Sim.errors, c.name .. " sort " .. mode .. ": " .. err) end
    end
    -- Challenges with and without completed ones.
    c:Slash("challenges")
    for _, h in ipairs({ true, false }) do
        env.JumpCounterDB.ui.hideDone = h
        local ok, err = pcall(main.Refresh, main)
        if not ok then table.insert(Sim.errors, c.name .. " hideDone: " .. err) end
    end
    -- Hover and click everything that reacts (except closing/prestige popups).
    for _, f in ipairs(c.frames) do
        if f._scripts.OnEnter then pcall(f._scripts.OnEnter, f) end
        if f._scripts.OnLeave then pcall(f._scripts.OnLeave, f) end
    end
    -- Old saved tab names still work.
    env.JumpCounterDB.ui.mainTab = "nonsense"
    main:Hide(); main:Show()
    check(env.JumpCounterDB.ui.mainTab == "overview", c.name .. ": unknown saved tab falls back to Overview")
    c:Slash("")   -- toggle closed
    check(not main:IsShown(), c.name .. ": /jumps again closes it")
    check(#Sim.errors == before, c.name .. ": no Lua errors")
end
check(#tabSet > 0, "Native: Blizzard tab selection is used")
check(portraitSet > 0, "Native: your portrait is shown")
check(N.env.JumpCounterMain.TitleText:GetText() == "Jumps", "Native: window title")
for i, err in ipairs(Sim.errors) do if i <= 5 then table.insert(out, "  " .. err) end end
return table.concat(out, "\n")
