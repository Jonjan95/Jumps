-- Jumps duel replay (dev tool, not shipped). Plays a duel recorded in the
-- simulator (Data.lua) in JumpCounter's own windows, so the game itself draws
-- them for a recording: each player's duel window and on-screen counter, on a
-- black panel, laid out like the client cards of the replay pictures.
-- StyleBox and CreateCounterFrame below are copied from JumpCounter.lua by
-- tools/replay/build.py --ingame.
--   /jdr          show the panel, play after 2 s     /jdr stop     hide it
--   /jdr speed 3  playback speed                     /jdr at 28    freeze at 28 s
-- Drag the panel to move it.
local D = JumpsDuelReplayData

-- @@STYLEBOX@@

-- JumpCounter's on-screen counter, made by its own code (with stand-ins for
-- what it reads from the addon: saved settings, the leaderboard window).
local function NewCounter(name)
    local JumpCounterDB = { ui = { shown = true } }
    local boardFrame = { IsShown = function() return false end, Show = function() end, Hide = function() end }
    local counterFrame
    local function UpdateCounter() end
    local function MakeMovable() end
    -- @@COUNTER@@
    CreateCounterFrame()
    return counterFrame
end

-- JumpCounter's duel window, as its CreateDuelFrame makes it.
local function NewDuel(name)
    local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetSize(250, 70)
    StyleBox(f, "Jump duel")
    f:SetFrameStrata("HIGH")
    f.title:SetWidth(232)
    f.title:SetWordWrap(false)
    f.score = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    f.score:SetPoint("TOP", 0, -27)
    f.time = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.time:SetPoint("TOP", f.score, "BOTTOM", 0, -4)
    f:Hide()
    return f
end

-- Class colours as this game has them (the simulator's are only close).
local function Colour(text)
    return (text:gsub("{(%u+)}", function(cls)
        local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
        return c and c.colorStr and ("|c" .. c.colorStr) or "|cffffffff"
    end))
end

-- The panel: plain black, two columns (one per player) like the cards.
local CARD = 284
local panel = CreateFrame("Frame", "JumpsDuelReplayPanel", UIParent)
panel:SetSize(40 + CARD * #D.clients - 10 - 24, 40 + 86 + 78)
panel:SetPoint("CENTER", 0, -60)
panel:SetFrameStrata("LOW")
local black = panel:CreateTexture(nil, "BACKGROUND")
black:SetAllPoints()
black:SetColorTexture(0, 0, 0, 1)
panel:SetMovable(true)
panel:EnableMouse(true)
panel:RegisterForDrag("LeftButton")
panel:SetScript("OnDragStart", panel.StartMoving)
panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
panel:Hide()

-- Windows in Data order: per client, duel then counter. Each with its texts
-- and bars in the order JumpCounter makes them.
local windows = {}
for i = 1, #D.clients do
    local duel = NewDuel("JumpsDuelReplayDuel" .. i)
    duel:SetParent(panel)
    duel:SetFrameStrata("HIGH")
    duel:ClearAllPoints()
    duel:SetPoint("TOPLEFT", panel, "TOPLEFT", 20 + (i - 1) * CARD, -20)
    local counter = NewCounter("JumpsDuelReplayCounter" .. i)
    counter:SetParent(panel)
    counter:SetFrameStrata("MEDIUM")
    counter:ClearAllPoints()
    counter:SetPoint("TOPLEFT", duel, "TOPLEFT", 35, -86)
    counter:Hide()
    windows[#windows + 1] = { frame = duel, texts = { duel.title, duel.score, duel.time }, bars = {} }
    windows[#windows + 1] = { frame = counter, bars = { counter.bar },
        texts = { counter.title, counter.level, counter.place, counter.total, counter.session, counter.combo } }
end

local speed, clock, playing, wait = 3, 0, false, 0
local function Draw(t)
    local step
    for _, s in ipairs(D.steps) do if s[1] <= t then step = s else break end end
    for k, w in ipairs(windows) do
        local data = step and step[k + 1]
        if k % 2 == 1 and not step then data = nil                        -- duel windows: not before the first step
        elseif not step then data = D.steps[1][k + 1] end                 -- counters: as at the start
        if data and data[1] then
            for j, fs in ipairs(w.texts) do
                local d = data[2][j]
                if d then fs:SetText(Colour(d[2])); fs:SetShown(d[1]) end
            end
            for j, bar in ipairs(w.bars) do
                local d = data[3][j]
                if d then bar:SetMinMaxValues(d[1], d[2]); bar:SetValue(d[3]) end
            end
            w.frame:Show()
        else
            w.frame:Hide()
        end
    end
end

panel:SetScript("OnUpdate", function(_, elapsed)
    if not playing then return end
    if wait > 0 then wait = wait - elapsed return end
    clock = clock + elapsed * speed
    Draw(clock)
    if clock > D.length then playing = false end
end)

SLASH_JUMPSDUELREPLAY1 = "/jdr"
SlashCmdList.JUMPSDUELREPLAY = function(msg)
    local cmd, arg = (msg or ""):lower():match("^(%S*)%s*(.-)$")
    if cmd == "stop" then
        playing = false
        panel:Hide()
    elseif cmd == "speed" and tonumber(arg) then
        speed = tonumber(arg)
        print("Jumps duel replay: speed " .. speed)
    elseif cmd == "at" and tonumber(arg) then
        clock, playing = tonumber(arg), false
        panel:Show()
        Draw(clock)
    else
        -- The counters first, then 2 s to settle before the duel starts.
        clock, playing, wait = 0, true, 2
        panel:Show()
        Draw(clock)
    end
end
