-- R5: a win that crosses a duel rank (Challenger -> Rival at 320 points).
local Sim, R = ...
math.randomseed(9)
local A = R.NewPlayer({ name = "Brannoc", second = "Vell", class = "WARRIOR", guild = "Stonehold", bnet = 1,
    total = 31840, week = 1214, prestige = 1, points = 309, wins = 22 })
local B = R.NewPlayer({ name = "Hollis", second = "Brand", class = "PALADIN", guild = "Stonehold", bnet = 2,
    total = 47120, week = 655, prestige = 2, points = 330, wins = 31 })
R.Start({ A, B })
R.Watch(A) R.Watch(B)
A:Slash("duel")
R.Play(11, 0.5)                            -- invite, accept, go; the countdown runs
local ja = R.Jumper(A, 4.2, 0.98, 34)
local jb = R.Jumper(B, 4.4, 1.08, 34)
R.Play(46, 0.25, function(t) ja(t) jb(t) end)
return R.Result({ id = "rank", title = "Duel rank up", screens = "side", clients = #Sim.clients })
