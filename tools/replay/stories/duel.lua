-- R1: a jump duel, both players' screens side by side.
local Sim, R = ...
math.randomseed(11)
local A = R.NewPlayer({ name = "Brannoc", second = "Vell", class = "WARRIOR", guild = "Stonehold", bnet = 1,
    total = 31840, week = 1214, prestige = 1, points = 236, wins = 14 })
local B = R.NewPlayer({ name = "Seliwen", second = "Dawn", class = "MAGE", guild = "Stonehold", bnet = 2,
    total = 28915, week = 1390, prestige = 1, points = 251, wins = 17 })
R.Start({ A, B })
A.env.JumpCounterDB.settings.duels, B.env.JumpCounterDB.settings.duels = true, true
R.Watch(A) R.Watch(B)
A:Slash("duel")
R.Play(11, 0.5)                            -- invite, accept, go; the countdown runs
-- Brannoc starts fast and tires; Seliwen starts slow and finishes strong.
local ja = R.Jumper(A, 4.2, function(e) return 0.9 + e * 0.012 end, 34)
local jb = R.Jumper(B, 4.6, function(e) return 1.25 - e * 0.016 end, 34)
R.Play(46, 0.25, function(t) ja(t) jb(t) end)
return R.Result({ id = "duel", title = "Jump duel", screens = "side", clients = #Sim.clients })
