-- Jumps duel replay (dev tool, not shipped). Builds JumpCounter's duel window
-- with JumpCounter's own code (StyleBox below is copied from JumpCounter.lua
-- by tools/replay/build.py --ingame) and plays a duel recorded in the
-- simulator (Data.lua), so the game itself draws it for a recording.
--   /jdr          play (again)          /jdr stop     hide
--   /jdr speed 3  playback speed        /jdr at 28    freeze at 28 s
local D = JumpsDuelReplayData

-- @@STYLEBOX@@

-- Class colours as this game has them (the simulator's are only close).
local function Colour(text)
    return (text:gsub("{(%u+)}", function(cls)
        local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
        return c and c.colorStr and ("|c" .. c.colorStr) or "|cffffffff"
    end))
end

-- The duel window, as JumpCounter's CreateDuelFrame makes it.
local f = CreateFrame("Frame", "JumpsDuelReplayFrame", UIParent, "BackdropTemplate")
f:SetSize(250, 70)
StyleBox(f, "Jump duel")
f:SetFrameStrata("HIGH")
f:SetPoint("TOP", UIParent, "TOP", 0, -140)
f:SetMovable(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", f.StartMoving)
f:SetScript("OnDragStop", f.StopMovingOrSizing)
f.title:SetWidth(232)
f.title:SetWordWrap(false)
f.score = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
f.score:SetPoint("TOP", 0, -27)
f.time = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
f.time:SetPoint("TOP", f.score, "BOTTOM", 0, -4)
f:Hide()

local speed, clock, playing, said = 3, 0, false, {}
local function Draw(t)
    local step = D.steps[1]
    for _, s in ipairs(D.steps) do if s[1] <= t then step = s else break end end
    if step[2] then
        f.title:SetText(Colour(step[3]))
        f.score:SetText(Colour(step[4]))
        f.time:SetText(Colour(step[5]))
        f:Show()
    else
        f:Hide()
    end
    for i, n in ipairs(D.notices) do
        if n[1] <= t and not said[i] and RaidNotice_AddMessage and RaidWarningFrame then
            said[i] = true
            RaidNotice_AddMessage(RaidWarningFrame, Colour(n[2]), ChatTypeInfo["RAID_WARNING"])
        end
    end
end

f:SetScript("OnUpdate", function(_, elapsed)
    if not playing then return end
    clock = clock + elapsed * speed
    Draw(clock)
    if clock > D.length then playing = false end
end)

SLASH_JUMPSDUELREPLAY1 = "/jdr"
SlashCmdList.JUMPSDUELREPLAY = function(msg)
    local cmd, arg = (msg or ""):lower():match("^(%S*)%s*(.-)$")
    if cmd == "stop" then
        playing = false
        f:Hide()
    elseif cmd == "speed" and tonumber(arg) then
        speed = tonumber(arg)
        print("Jumps duel replay: speed " .. speed)
    elseif cmd == "at" and tonumber(arg) then
        -- A still: jump straight there; centre messages from the last 8 s show.
        clock, said, playing = tonumber(arg), {}, false
        for i, n in ipairs(D.notices) do if n[1] < clock - 8 then said[i] = true end end
        Draw(clock)
    else
        clock, said, playing = 0, {}, true
        Draw(0)
    end
end
