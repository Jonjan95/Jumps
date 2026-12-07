-- R3: three players. Two duel; the third (duels off) isn't in it, but
-- hears the result like everyone online with the addon.
local Sim, R = ...
math.randomseed(3)
local A = R.NewPlayer({ name = "Seliwen", second = "Dawn", class = "MAGE", guild = "Stonehold", bnet = 1,
    total = 28915, week = 1390, prestige = 1, points = 251, wins = 17 })
local B = R.NewPlayer({ name = "Tarvik", second = "Moss", class = "ROGUE", guild = "Stonehold", bnet = 2,
    total = 18230, week = 860, prestige = 0, points = 142, wins = 9 })
local W = R.NewPlayer({ name = "Hollis", second = "Brand", class = "PALADIN", guild = "Stonehold", bnet = 3,
    total = 47120, week = 655, prestige = 2, points = 388, wins = 31 })
R.Start({ A, B, W })
W.env.JumpCounterDB.settings.duels = false
R.Watch(A) R.Watch(B) R.Watch(W)
A:Slash("duel")
R.Play(11, 0.5)                            -- invite, accept, go; the countdown runs
local ja = R.Jumper(A, 4.2, 1.05, 34)
local jb = R.Jumper(B, 4.5, 1.3, 34)
local jw = R.Jumper(W, 2.0, 2.6, 40)      -- Hollis hops about on his own
R.Play(46, 0.25, function(t) ja(t) jb(t) jw(t) end)
return R.Result({ id = "watchers", title = "Three players: two duel, one watches", screens = "side", clients = #Sim.clients })
