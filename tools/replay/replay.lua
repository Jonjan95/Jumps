-- Snapshots of the addon's own windows in the simulator, for the replay
-- pictures (see docs/specs/sim-replay.md). Needs Sim.record = true before
-- the clients are made. Usage from a story:
--   local R = Replay(Sim)            -- given to the story by build.py
--   R.Watch(client, "label")         -- whose screen to show
--   R.Snap()                         -- one step: every watched screen
--   return R.Result({ id = "duel", title = "...", ... })
local Sim = ...
local R = { steps = {}, watched = {} }

-- The windows a screen shows, in drawing order.
local ROOTS = { "JumpCounterFrame", "JumpCounterDuelFrame" }

-- JSON ---------------------------------------------------------------------
local function Json(v, out)
    local t = type(v)
    if t == "nil" then out[#out + 1] = "null"
    elseif t == "boolean" then out[#out + 1] = tostring(v)
    elseif t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then out[#out + 1] = "null"
        elseif v == math.floor(v) and math.abs(v) < 1e15 then out[#out + 1] = string.format("%d", v)
        else out[#out + 1] = string.format("%.4f", v) end
    elseif t == "string" then
        out[#out + 1] = '"' .. v:gsub('[%c"\\]', function(ch)
            if ch == '"' then return '\\"' elseif ch == "\\" then return "\\\\" end
            return string.format("\\u%04x", ch:byte())
        end) .. '"'
    elseif t == "table" then
        if v[1] ~= nil or next(v) == nil then
            out[#out + 1] = "["
            for i = 1, #v do if i > 1 then out[#out + 1] = "," end Json(v[i], out) end
            out[#out + 1] = "]"
        else
            local keys = {}
            for k in pairs(v) do keys[#keys + 1] = tostring(k) end
            table.sort(keys)
            out[#out + 1] = "{"
            for i, k in ipairs(keys) do
                if i > 1 then out[#out + 1] = "," end
                Json(k, out) out[#out + 1] = ":" Json(v[k], out)
            end
            out[#out + 1] = "}"
        end
    else out[#out + 1] = "null" end
    return out
end
function R.Json(v) return table.concat(Json(v, {})) end

-- Frames -------------------------------------------------------------------
local function Args(a)
    if not a then return nil end
    local out = {}
    for i = 1, a.n or #a do out[i] = a[i] == nil and false or a[i] end
    return out
end

-- WoW's SetPoint forms, as { point, relative ("parent" / id / name), relPoint, x, y }.
local function Point(a, ids)
    local p, rel, rp, x, y = a[1], a[2], a[3], a[4], a[5]
    if type(rel) == "number" then rel, rp, x, y = nil, p, rel, rp      -- (point, x, y)
    elseif type(rp) == "number" then rp, x, y = p, rp, x end          -- (point, rel, x, y)
    rp = rp or p
    local r = "parent"
    if type(rel) == "table" then r = ids[rel] or (rel._kind == "UIParent" and "screen") or "?"
    elseif type(rel) == "string" then r = rel end
    return { p, r, rp, x or 0, y or 0 }
end

local function Shown(o)
    while o do
        if not o._shown then return false end
        local p = o._rec and o._rec.parent
        if not p or p._kind == "UIParent" then return true end
        o = p
    end
    return true
end

local function Frames(c)
    local ids, kids = {}, {}
    for i, o in ipairs(c.objects or {}) do
        ids[o] = i
        local p = o._rec and o._rec.parent
        if p then kids[p] = kids[p] or {} table.insert(kids[p], o) end
    end
    local out = {}
    local function Add(o, parentId)
        local r = o._rec or {}
        local e = { id = ids[o], parent = parentId, kind = o._kind, name = r.name, template = r.template,
            layer = r.layer, sublevel = r.sublevel, shown = o._shown, w = r.w, h = r.h }
        if r.points then
            e.points = {}
            for _, a in ipairs(r.points) do table.insert(e.points, Point(a, ids)) end
        end
        if o._kind == "FontString" or (o._text and o._text ~= "") then e.text = o._text end
        if o._kind == "StatusBar" or o._kind == "Slider" then e.value = o._value end
        for _, k in ipairs({ "SetColorTexture", "SetTexture", "SetVertexColor", "SetTexCoord", "SetTextColor",
            "SetStatusBarColor", "SetStatusBarTexture", "SetMinMaxValues", "SetBackdrop", "SetBackdropColor",
            "SetBackdropBorderColor", "SetAlpha", "SetFontObject", "SetJustifyH", "SetWordWrap", "SetFrameStrata" }) do
            if r[k] then e[k:sub(4)] = (k == "SetBackdrop") and r[k][1] or Args(r[k]) end
        end
        if e.FontObject then e.template = e.FontObject[1] end
        table.insert(out, e)
        for _, k in ipairs(kids[o] or {}) do Add(k, ids[o]) end
    end
    for _, name in ipairs(ROOTS) do
        local f = c.env[name]
        if f and Shown(f) then Add(f, nil) end
    end
    return out
end

-- Screens ------------------------------------------------------------------
-- Chat lines and centre-screen notices get the time they first appeared.
function R.Watch(c, label)
    R.seenMessages = #(Sim.messages or {})
    R.t0 = R.t0 or Sim.now                -- the story's time 0: when watching starts
    table.insert(R.watched, { c = c, label = label or c.fullName, chat = {}, seenPrints = #c.prints,
        notices = {}, seenNotices = #c.notices })
end

R.seenMessages = 0
function R.Snap(caption)
    local step = { t = Sim.now, caption = caption, screens = {}, messages = {} }
    -- Addon messages sent since the last step (Sim.messages, record mode).
    for i = R.seenMessages + 1, #(Sim.messages or {}) do
        local m = Sim.messages[i]
        step.messages[#step.messages + 1] = { m.t, m.from, m.class, m.channel, m.msg, m.to, m.dropped }
    end
    R.seenMessages = #(Sim.messages or {})
    for _, w in ipairs(R.watched) do
        local c = w.c
        if #c.prints < w.seenPrints then w.seenPrints = 0 end       -- a story cleared prints
        for i = w.seenPrints + 1, #c.prints do table.insert(w.chat, { Sim.now, c.prints[i] }) end
        w.seenPrints = #c.prints
        if #c.notices < w.seenNotices then w.seenNotices = 0 end
        for i = w.seenNotices + 1, #c.notices do table.insert(w.notices, { Sim.now, c.notices[i] }) end
        w.seenNotices = #c.notices
        local chat = {}
        for i = math.max(1, #w.chat - 5), #w.chat do chat[#chat + 1] = w.chat[i] end
        local notices = {}
        for _, n in ipairs(w.notices) do if Sim.now - n[1] < 10 then notices[#notices + 1] = n end end
        table.insert(step.screens, { label = w.label, class = c.class, frames = Frames(c), chat = chat,
            notices = notices })
    end
    table.insert(R.steps, step)
    return step
end

-- Advance the sim, one snapshot every `every` seconds (default 0.25).
-- each(t) runs before every sim tick of 0.05 s (jumps go there).
function R.Play(seconds, every, each)
    every = every or 0.25
    local t, nextSnap = 0, 0
    while t < seconds - 1e-9 do
        if each then each(t) end
        Sim.Advance(0.05, 0.05)
        t = t + 0.05
        if t >= nextSnap + every - 1e-9 then R.Snap() nextSnap = nextSnap + every end
    end
end

-- Players -------------------------------------------------------------------
-- o: name, second (second name), class, guild, bnet, friends (bnet ids),
-- and what they've done before: total, week, prestige, points (duel), wins.
function R.NewPlayer(o)
    local c = Sim.NewClient({ name = o.name, fullName = o.name .. " " .. o.second, class = o.class,
        guild = o.guild, guid = "P-" .. o.name, bnet = o.bnet, bnetFriends = o.friends,
        version = o.version or "1.8.17", saved = { ui = { shown = true, locked = true } } })
    c.seed = o
    return c
end

local function Seed(c)
    local o, db = c.seed, c.env.JumpCounterDB
    local a = db.account
    for _, ch in pairs(db.chars) do
        ch.total = (o.total or 0) + (ch.total or 0)
        if ch.weekId then ch.week = (o.week or 0) + (ch.week or 0) end
    end
    -- Stars only as far as the jumps pay for them (20,493 XP each).
    local stars = math.min(o.prestige or 0, math.floor(((o.total or 0) + (o.challengeXP or 0)) / 20493))
    a.prestige = stars
    a.prestigeSpent = stars * 20493
    a.challengeXP = o.challengeXP or 0
    a.duelPoints = o.points or 0
    a.duelWins = o.wins or 0
    db.settings.sounds = false
end

-- Log everyone in, give them their history, and let them jump a few times
-- so they know each other and count as "jumping around" (duels need it).
function R.Start(players)
    for _, c in ipairs(players) do c:Fire("PLAYER_LOGIN") end
    Sim.Advance(20, 0.5)
    for i = 1, 6 do
        for _, c in ipairs(players) do c:Jump() end
        Sim.Advance(0.9, 0.1)
    end
    for _, c in ipairs(players) do Seed(c) end
    for _, c in ipairs(players) do c:Jump() end       -- shares the seeded scores
    Sim.Advance(40, 0.5)
    for _, c in ipairs(players) do c.prints, c.notices = {}, {} end
end

-- A jumper: jumps every `gap` seconds (a number, or a function of the time
-- since it started), starting at `from`. Call it every tick with the time.
function R.Jumper(c, from, gap, stopAt)
    local nextAt = from
    return function(t)
        if t >= nextAt - 1e-9 and (not stopAt or t < stopAt) then
            c:Jump()
            local g = type(gap) == "function" and gap(t - from) or gap
            nextAt = nextAt + g
        end
    end
end

-- For each watched client, its place in `list` (client numbers in the picture).
function R.Indexes(list)
    local out = {}
    for _, w in ipairs(R.watched) do
        for i, c in ipairs(list) do if c == w.c then out[#out + 1] = i end end
    end
    return out
end

function R.Result(meta)
    meta.steps = R.steps
    meta.t0 = R.t0
    meta.errors = Sim.errors
    return R.Json(meta)
end

return R
