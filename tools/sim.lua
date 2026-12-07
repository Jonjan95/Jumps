-- Multi-client simulator for JumpCounter. Each client gets its own copy of
-- the addon running against a fake WoW API; addon messages are routed
-- between clients (guild, whisper, Battle.net). Time is simulated.
local SRC = ...
local Sim = { clients = {}, now = 1000, errors = {}, base = 1794100000, maxLen = {} }
Sim.newSource = SRC
function Sim.read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

local function record_error(client, where, err)
    table.insert(Sim.errors, ("[%s] %s: %s"):format(client.name, where, tostring(err)))
end

---------------------------------------------------------------------------
-- Fake UI objects
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- Record mode (Sim.record = true, off by default): the layout calls the addon
-- makes (anchors, sizes, colours, textures, fonts) are kept in o._rec, so
-- tools/replay can draw the frames. They still do nothing else, and with
-- Sim.record off nothing is kept: the addon behaves exactly the same.
---------------------------------------------------------------------------
local RECORDED = {}
do
    local function rec(o) o._rec = o._rec or {} return o._rec end
    local function keep(field)
        return function(self, ...) rec(self)[field] = { n = select("#", ...), ... } end
    end
    for _, k in ipairs({ "SetColorTexture", "SetTexture", "SetVertexColor", "SetTexCoord", "SetTextColor",
        "SetStatusBarColor", "SetStatusBarTexture", "SetMinMaxValues", "SetBackdrop", "SetBackdropColor",
        "SetBackdropBorderColor", "SetAlpha", "SetFontObject", "SetJustifyH", "SetJustifyV", "SetWordWrap",
        "SetFrameStrata", "SetDrawLayer", "SetFont" }) do
        RECORDED[k] = keep(k)
    end
    function RECORDED:SetSize(w, h) local r = rec(self) r.w, r.h = w, h end
    function RECORDED:SetWidth(w) rec(self).w = w end
    function RECORDED:SetHeight(h) rec(self).h = h end
    function RECORDED:ClearAllPoints() rec(self).points = nil end
    function RECORDED:SetPoint(...)
        local r = rec(self)
        r.points = r.points or {}
        local a = { n = select("#", ...), ... }
        for i, p in ipairs(r.points) do
            if p[1] == a[1] then r.points[i] = a return end
        end
        table.insert(r.points, a)
    end
    function RECORDED:SetAllPoints(rel)
        local r = rec(self)
        r.points = { { n = 2, "TOPLEFT", rel }, { n = 2, "BOTTOMRIGHT", rel } }
    end
    function RECORDED:SetParent(p) rec(self).parent = p end
end

local function NewObject(client, kind)
    local o = { _scripts = {}, _shown = true, _text = "", _kind = kind, _checked = false, _value = 0 }
    if client then client.objects = client.objects or {}; table.insert(client.objects, o) end   -- for scenario checks
    local methods = {}
    function methods:SetScript(name, fn) self._scripts[name] = fn end
    function methods:GetScript(name) return self._scripts[name] end
    function methods:HookScript(name, fn) self._scripts[name] = fn end
    function methods:Show()
        if not self._shown then
            self._shown = true
            if self._scripts.OnShow then
                local ok, err = pcall(self._scripts.OnShow, self)
                if not ok then record_error(client, "OnShow", err) end
            end
        end
    end
    function methods:Hide() self._shown = false end
    function methods:SetShown(v) if v then self:Show() else self:Hide() end end
    function methods:IsShown() return self._shown end
    function methods:IsVisible() return self._shown end
    function methods:SetText(t) self._text = t end
    function methods:GetText() return self._text end
    function methods:SetChecked(v) self._checked = v end
    function methods:GetChecked() return self._checked end
    function methods:GetValue() return self._value end
    function methods:SetValue(v) self._value = v end
    function methods:GetWidth() return 140 end
    function methods:GetHeight() return 140 end
    function methods:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
    function methods:GetCenter() return 0, 0 end
    function methods:GetEffectiveScale() return 1 end
    function methods:GetFrameLevel() return 1 end
    function methods:GetParent() return self._parent or self end
    function methods:CreateFontString(_, layer, template)
        local fs = NewObject(client, "FontString")
        if Sim.record then fs._rec = { parent = self, layer = layer, template = template } end
        return fs
    end
    function methods:CreateTexture(_, layer, _, sub)
        local tx = NewObject(client, "Texture")
        if Sim.record then tx._rec = { parent = self, layer = layer, sublevel = sub } end
        return tx
    end
    function methods:Cancel() self._cancelled = true end
    return setmetatable(o, { __index = function(t, k)
        if methods[k] then return methods[k] end
        if k == "ScrollBar" or k == "editBox" or k == "EditBox" then
            local child = NewObject(client, k); child._parent = t; rawset(t, k, child); return child
        end
        -- Record mode (Sim.record): remember layout calls for tools/replay.
        if Sim.record and RECORDED[k] then return RECORDED[k] end
        -- Other WoW methods (Capitalized) are no-ops; plain fields are nil.
        if type(k) == "string" and k:match("^%u") then return function() end end
        return nil
    end })
end

---------------------------------------------------------------------------
-- Timers
---------------------------------------------------------------------------
local timers = {}
local function AddTimer(client, delay, fn, interval)
    local t = NewObject(client, "Timer")
    t.at, t.fn, t.interval, t.client = Sim.now + delay, fn, interval, client
    table.insert(timers, t)
    return t
end

---------------------------------------------------------------------------
-- Messaging
---------------------------------------------------------------------------
-- Record mode: every addon message, for the replay's message log.
-- to = the clients it reached, or nil when the message limit dropped it.
Sim.messages = {}
function Sim.LogMessage(from, channel, msg, to)
    if not Sim.record then return end
    local names = {}
    for _, c in ipairs(to or {}) do names[#names + 1] = c.fullName end
    table.insert(Sim.messages, { t = Sim.now, from = from.fullName, class = from.class, channel = channel,
        msg = msg, to = names, dropped = to == nil })
end

local function Deliver(to, event, ...)
    if to.offline then return end
    local args = { ... }
    to:Fire(event, unpack(args))
end

-- Optional model of the game's addon message limit (Sim.throttle = true):
-- a burst of THROTTLE_BURST messages per client, refilled at 1 per second,
-- shared by addon messages and Battle.net game data. Over the limit the
-- message is dropped (and counted in c.dropped).
local THROTTLE_BURST = 10
local function Allowed(from, tag)
    if not Sim.throttle then return true end
    local t = from.throttle or { tokens = THROTTLE_BURST, at = Sim.now }
    from.throttle = t
    t.tokens = math.min(THROTTLE_BURST, t.tokens + (Sim.now - t.at))
    t.at = Sim.now
    if t.tokens >= 1 then t.tokens = t.tokens - 1 return true end
    from.dropped[tag] = (from.dropped[tag] or 0) + 1
    from.droppedTotal = (from.droppedTotal or 0) + 1
    return false
end

local function RouteAddon(from, prefix, msg, channel, target)
    from.sent = from.sent + 1
    from.sentBy[channel] = (from.sentBy[channel] or 0) + 1
    local tag = msg:match("^[^:]+")
    from.sentTags[channel .. ":" .. tag] = (from.sentTags[channel .. ":" .. tag] or 0) + 1
    if #msg > 255 then record_error(from, "SendAddonMessage", "message over 255 bytes: " .. #msg) end
    Sim.maxLen[tag] = math.max(Sim.maxLen[tag] or 0, #msg)
    if not Allowed(from, tag) then Sim.LogMessage(from, channel, msg, nil) return 3 end
    local sender = from.fullName .. "-" .. from.realm
    local got = Sim.record and {}
    for _, c in ipairs(Sim.clients) do
        if channel == "GUILD" then
            if c.guild and c.guild == from.guild then
                if got and c ~= from and not c.offline then got[#got + 1] = c end
                Deliver(c, "CHAT_MSG_ADDON", prefix, msg, channel, sender)
            end
        elseif channel == "WHISPER" then
            local short = target:match("^[^-]+")
            if c.name == short or c.fullName == short or c.fullName == target then
                if got and not c.offline then got[#got + 1] = c end
                Deliver(c, "CHAT_MSG_ADDON", prefix, msg, channel, sender)
            end
        end
    end
    Sim.LogMessage(from, channel, msg, got)
end

local function RouteBNet(from, gameAccountID, prefix, msg)
    from.sent = from.sent + 1
    from.sentBy.BNET = (from.sentBy.BNET or 0) + 1
    local tag = msg:match("^[^:]+")
    from.sentTags["BNET:" .. tag] = (from.sentTags["BNET:" .. tag] or 0) + 1
    if #msg > 255 then record_error(from, "BNSendGameData", "message over 255 bytes: " .. #msg) end
    Sim.maxLen[tag] = math.max(Sim.maxLen[tag] or 0, #msg)
    if not Allowed(from, tag) then Sim.LogMessage(from, "BNET", msg, nil) return end
    local got = Sim.record and {}
    for _, c in ipairs(Sim.clients) do
        -- Battle.net game data only reaches actual Battle.net friends.
        local friends = false
        for _, f in ipairs(c.bnetFriends or {}) do if f == from.bnetId then friends = true end end
        if c.gameAccountID == gameAccountID and friends then
            if got and not c.offline then got[#got + 1] = c end
            Deliver(c, "BN_CHAT_MSG_ADDON", prefix, msg, "WHISPER", from.gameAccountID)
        end
    end
    Sim.LogMessage(from, "BNET", msg, got)
end

---------------------------------------------------------------------------
-- A client
---------------------------------------------------------------------------
function Sim.NewClient(o)
    local c = { name = o.name, fullName = o.fullName or o.name, realm = o.realm or "Realm", class = o.class or "PALADIN",
        faction = o.faction or "Alliance", guild = o.guild, guid = o.guid, gameAccountID = o.gameAccountID or o.bnet, bnetId = o.bnet,
        bnetFriends = o.bnetFriends or {}, friends = o.friends, guildRoster = o.guildRoster, rosterAt = o.rosterAt and (Sim.now + o.rosterAt), cantSee = o.cantSee, clockSkew = o.clockSkew, frames = {}, prints = {}, popups = {}, notices = {},
        sent = 0, sentBy = {}, sentTags = {}, dropped = {}, version = o.version or "1.8.15", level = o.level or 30 }
    local env = {}
    c.env = env
    for _, k in ipairs({ "pairs", "ipairs", "type", "tostring", "tonumber", "select", "unpack", "next",
        "pcall", "error", "setmetatable", "getmetatable", "rawget", "rawset", "string", "table", "math",
        "assert" }) do env[k] = _G[k] end
    env._G = env
    -- o.clockSkew: this computer's clock runs that many seconds ahead (time(), not server time).
    env.time = function(t) if t then return os.time(t) end return math.floor(Sim.base + Sim.now + (c.clockSkew or 0)) end
    env.date = os.date
    env.GetTime = function() return Sim.now end
    env.GetServerTime = function() return math.floor(Sim.base + Sim.now) end
    env.strsplit = function(sep, s)
        local out, start = {}, 1
        while true do
            local i = string.find(s, sep, start, true)
            if not i then table.insert(out, string.sub(s, start)) break end
            table.insert(out, string.sub(s, start, i - 1))
            start = i + 1
        end
        return unpack(out)
    end
    env.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
    env.tinsert = table.insert
    env.BreakUpLargeNumbers = function(n) return tostring(n) end
    env.GetAddOnMetadata = function(_, field)
        if field == "Version" then return c.version end
        if field == "IconTexture" then return "Interface\\Icons\\Ability_Rogue_Sprint" end
    end
    env.C_AddOns = { GetAddOnMetadata = env.GetAddOnMetadata }
    env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) table.insert(c.prints, m) end }
    env.CreateFrame = function(kind, name, parent, template)
        local f = NewObject(c, kind)
        if Sim.record then f._rec = { parent = parent, template = template, name = name } end
        f._shown = true
        table.insert(c.frames, f)
        if name then env[name] = f end
        return f
    end
    env.UIParent = NewObject(c, "UIParent")
    env.Minimap = NewObject(c, "Minimap")
    env.GameTooltip = NewObject(c, "GameTooltip")
    env.GameTooltip_Hide = function() end
    env.RaidWarningFrame = NewObject(c, "RaidWarningFrame")
    env.RaidNotice_AddMessage = function(_, text) table.insert(c.notices, text) end
    env.ChatTypeInfo = { RAID_WARNING = {} }
    env.PlaySound = function() end
    env.SOUNDKIT = {}
    env.LOCALIZED_CLASS_NAMES_MALE = { PALADIN = "Paladin", MAGE = "Mage", WARRIOR = "Warrior", ROGUE = "Rogue" }
    if Sim.record then
        for k, v in pairs({ HUNTER = "Hunter", PRIEST = "Priest", SHAMAN = "Shaman", WARLOCK = "Warlock", DRUID = "Druid" }) do
            env.LOCALIZED_CLASS_NAMES_MALE[k] = v
        end
    end
    env.RAID_CLASS_COLORS = setmetatable({}, { __index = function(_, k)
        -- Record mode: the game's class colours, so the pictures show them.
        local hex = Sim.record and Sim.CLASS_COLORS[k] or "112233"
        return { WrapTextInColorCode = function(_, s) return "|cff" .. hex .. s .. "|r" end }
    end })
    if Sim.record then
        -- A restarted game finds the addon's own images (see Media\*.lua).
        env.JumpCounter_MediaLoaded, env.JumpCounter_Media3, env.JumpCounter_Media4 = 2, 1, 1
        env.GameFontNormalHuge = NewObject(c, "Font")   -- the game has it; the counter's total uses it
    end
    env.StaticPopupDialogs = {}
    env.StaticPopup_Show = function(which, a1) table.insert(c.popups, which .. ": " .. tostring(a1))
        local d = env.StaticPopupDialogs[which]
        if d and d.OnShow then
            local dlg = NewObject(c, "Popup")
            local ok, err = pcall(d.OnShow, dlg)
            if not ok then record_error(c, "popup OnShow", err) end
        end
    end
    env.SlashCmdList = {}
    env.UISpecialFrames = {}
    env.YES, env.NO, env.OKAY = "Yes", "No", "Okay"
    env.hooksecurefunc = function(name, fn)
        if name == "JumpOrAscendStart" then c.jumpHook = fn end
        if name == "AscendStop" then c.keyUpHook = fn end
    end
    if not o.noKeyUp then env.AscendStop = function() end end
    env.C_Timer = {
        After = function(d, fn) AddTimer(c, d, fn) end,
        NewTicker = function(d, fn) return AddTimer(c, d, fn, d) end,
    }
    env.C_ChatInfo = {
        RegisterAddonMessagePrefix = function() end,
        SendAddonMessage = function(prefix, msg, channel, target) return RouteAddon(c, prefix, msg, channel, target) or 0 end,
    }
    env.BNSendGameData = function(id, prefix, msg) RouteBNet(c, id, prefix, msg) end
    env.Enum = env.Enum or {}
    env.Enum.SendAddonMessageResult = { Success = 0, AddonMessageThrottle = 3 }
    env.BNGetNumFriends = function() return #c.bnetFriends end
    env.BNET_CLIENT_WOW = "WoW"
    env.WOW_PROJECT_ID = 2
    env.C_BattleNet = {
        GetFriendNumGameAccounts = function(i) return 1 end,
        GetFriendGameAccountInfo = function(i, j)
            -- bnetFriends holds Battle.net account ids; the game account id
            -- is per game session (a restart gives a new one), like the game.
            local f = c.bnetFriends[i]
            local other
            for _, x in ipairs(Sim.clients) do
                if x.bnetId == f and (not other or other.offline) then other = x end
            end
            -- o.cantSee = { bnet ids }: Battle.net wrongly shows them offline.
            local hidden = false
            for _, h in ipairs(c.cantSee or {}) do if h == f then hidden = true end end
            return { isOnline = other and not other.offline and not hidden, gameAccountID = other and other.gameAccountID or f,
                characterName = other and not other.offline and not hidden and other.name or nil,
                clientProgram = "WoW", wowProjectID = 2 }
        end,
        GetGameAccountInfoByID = function(id)
            for _, x in ipairs(Sim.clients) do
                if x.gameAccountID == id and not x.offline then return { characterName = x.name, realmName = x.realm } end
            end
        end,
    }
    -- In-game friends list: o.friends = names as the list shows them.
    -- Online if a client with that first name is online.
    env.C_FriendList = {
        GetNumFriends = function() return #(c.friends or {}) end,
        GetFriendInfoByIndex = function(i)
            local name = c.friends[i]
            local first = name:match("^[^%s%-]+")
            local online = false
            for _, x in ipairs(Sim.clients) do
                if x.name == first and not x.offline then online = true end
            end
            return { name = name, connected = online }
        end,
    }
    -- o.guildRoster = names of other guild members (offline too), as the
    -- roster lists them; o.rosterAt = seconds until the roster has loaded.
    env.C_GuildInfo = {
        MemberExistsByName = function(n)
            if not c.guild or Sim.now < (c.rosterAt or 0) then return false end
            for _, m in ipairs(c.guildRoster or {}) do if m == n then return true end end
            return false
        end,
        GuildRoster = function() c.rosterRequests = (c.rosterRequests or 0) + 1 end,
    }
    env.GetNumGuildMembers = function()
        if not c.guild or Sim.now < (c.rosterAt or 0) then return 0 end
        return 1 + #(c.guildRoster or {})
    end
    env.C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return 300000 - (Sim.now % 3600) end }
    env.C_Map = { GetBestMapForUnit = function() return 1453 end }
    env.LE_PARTY_CATEGORY_INSTANCE = 2
    env.IsInGuild = function() return c.guild ~= nil end
    env.GetGuildInfo = function() return c.guild end
    env.IsInGroup = function() return false end
    env.IsInRaid = function() return false end
    env.GetNumGroupMembers = function() return 0 end
    env.UnitInParty = function() return false end
    env.UnitInRaid = function() return false end
    env.UnitName = function() return c.name end
    env.GetUnitName = function() return c.fullName end
    env.UnitFullName = function() return c.name end
    env.UnitPVPName = function() return c.name end
    env.UnitGUID = function() return c.guid end
    env.UnitClass = function() return c.class, c.class end
    env.UnitFactionGroup = function() return c.faction end
    env.UnitLevel = function() return c.level end
    env.UnitIsAFK = function() return false end
    env.UnitIsGhost = function() return false end
    env.UnitIsDeadOrGhost = function() return c.dead or false end
    env.UnitAffectingCombat = function() return false end
    env.UnitOnTaxi = function() return c.onTaxi or false end
    env.UnitHealth = function() return 100 end
    env.UnitHealthMax = function() return 100 end
    env.GetNormalizedRealmName = function() return c.realm end
    env.GetRealmName = function() return c.realm end
    env.GetStatistic = function() return "5" end
    env.GetMaxPlayerLevel = function() return 60 end
    env.GetShapeshiftForm = function() return 0 end
    env.GetMirrorTimerInfo = function() return nil end
    env.MIRRORTIMER_NUMTIMERS = 3
    env.GetCursorPosition = function() return 0, 0 end
    env.IsFalling = function() return c.falling or false end
    env.GetPlayerFacing = function() return c.facing end
    env.UnitPosition = function() if c.north then return c.north, c.west, 0, 0 end end
    env.IsSwimming = function() return c.swimming or false end
    env.IsSubmerged = function() return c.submerged or false end
    env.IsFlying = function() return false end
    env.IsMounted = function() return false end
    env.IsInInstance = function() return false, "none" end
    env.IsResting = function() return false end
    env.IsStealthed = function() return false end
    env.FauxScrollFrame_Update = function() end
    env.FauxScrollFrame_GetOffset = function() return 0 end
    env.FauxScrollFrame_SetOffset = function() end
    env.FauxScrollFrame_OnVerticalScroll = function(_, _, _, fn) fn() end
    env.HideUIPanel = function() end
    env.InterfaceOptions_AddCategory = function() end
    env.SendChatMessage = function() end
    if o.saved then env.JumpCounterDB = o.saved end

    local chunk, err = loadstring(o.source or SRC, "=JumpCounter.lua")
    if not chunk then record_error(c, "compile", err) return c end
    setfenv(chunk, env)
    local ok, rerr = pcall(chunk, "JumpCounter")
    if not ok then record_error(c, "load", rerr) end

    function c:Fire(event, ...)
        for _, f in ipairs(self.frames) do
            local h = f._scripts.OnEvent
            if h then
                local ok2, e2 = pcall(h, f, event, ...)
                if not ok2 then record_error(self, event, e2) end
            end
        end
    end
    function c:Slash(text)
        local ok2, e2 = pcall(env.SlashCmdList.JUMPCOUNTER, text)
        if not ok2 then record_error(self, "/jumps " .. text, e2) end
    end
    function c:Jump()
        if not self.jumpHook then record_error(self, "jump", "no jump hook") return end
        local ok2, e2 = pcall(self.jumpHook)
        if not ok2 then record_error(self, "jump", e2) end
    end
    function c:KeyUp()
        if self.keyUpHook then
            local ok2, e2 = pcall(self.keyUpHook)
            if not ok2 then record_error(self, "key up", e2) end
        end
    end
    table.insert(Sim.clients, c)
    return c
end

-- Advance simulated time, running timers and OnUpdate scripts.
function Sim.Advance(seconds, step)
    step = step or 0.1
    local target = Sim.now + seconds
    while Sim.now < target do
        Sim.now = Sim.now + step
        for _, c in ipairs(Sim.clients) do
            if not c.offline then
                for _, f in ipairs(c.frames) do
                    local u = f._scripts.OnUpdate
                    if u then
                        local ok, err = pcall(u, f, step)
                        if not ok then record_error(c, "OnUpdate", err) end
                    end
                end
            end
        end
        local due = {}
        for _, t in ipairs(timers) do
            if not t._cancelled and t.at <= Sim.now then table.insert(due, t) end
        end
        for _, t in ipairs(due) do
            if not t._cancelled and not t.client.offline then
                local ok, err = pcall(t.fn, t)
                if not ok then record_error(t.client, "timer", err) end
            end
            if t.interval then t.at = t.at + t.interval else t._cancelled = true end
        end
        local keep = {}
        for _, t in ipairs(timers) do if not t._cancelled then table.insert(keep, t) end end
        timers = keep
    end
end

Sim.CLASS_COLORS = { WARRIOR = "c69b6d", PALADIN = "f48cba", HUNTER = "aad372", ROGUE = "fff468", PRIEST = "ffffff",
    SHAMAN = "0070dd", MAGE = "3fc7eb", WARLOCK = "8788ee", DRUID = "ff7c0a" }

return Sim
