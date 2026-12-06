local Sim, savedSrc = ...
local env = {}
local f = assert(loadstring(savedSrc)); setfenv(f, env); f()
local db = env.JumpCounterDB
local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end
local out = { ("saved data: %d characters, %d peers"):format(count(db.chars), count(db.peers)) }
local A = Sim.NewClient({ name = "Zivv", fullName = "Zivv Gg", guild = "G", guid = "Player-1-A", saved = db })
A:Fire("PLAYER_LOGIN")
Sim.Advance(20, 0.5)
A:Slash("")
local main = A.env.JumpCounterMain
for _, mode in ipairs({ "all", "week", "rate", "level", "deaths" }) do
    A.env.JumpCounterDB.ui.boardMode = mode
    local ok, err = pcall(main.Refresh, main)
    if not ok then table.insert(Sim.errors, "refresh " .. mode .. ": " .. err) end
end
for _, fr in ipairs(A.frames) do if fr._scripts.OnEnter then pcall(fr._scripts.OnEnter, fr) end end
A:Slash("challenges"); A:Slash("settings"); A:Slash("version"); A:Slash("help")
table.insert(out, ("after login: %d peers, account %s"):format(count(A.env.JumpCounterDB.peers),
    tostring(A.env.JumpCounterDB.account and A.env.JumpCounterDB.account.id)))
for k, d in pairs(A.env.JumpCounterDB.peers) do
    table.insert(out, ("  %-34s %-22s %7s  v%s"):format(k, tostring(d.display), tostring(d.total), tostring(d.version)))
end
table.insert(out, "errors: " .. #Sim.errors)
for _, e in ipairs(Sim.errors) do table.insert(out, "  " .. e) end
return table.concat(out, "\n")
