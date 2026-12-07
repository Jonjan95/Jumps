-- R2: a tie. Both end on 22; the one who got there first wins (1.8.13).
local Sim, R = ...
math.randomseed(5)
local A = R.NewPlayer({ name = "Tarvik", second = "Moss", class = "ROGUE", guild = "Stonehold", bnet = 1,
    total = 18230, week = 860, prestige = 0, points = 142, wins = 9 })
local B = R.NewPlayer({ name = "Oswin", second = "Hale", class = "DRUID", guild = "Stonehold", bnet = 2,
    total = 22760, week = 1032, prestige = 1, points = 150, wins = 11 })
R.Start({ A, B })
R.Watch(A) R.Watch(B)
A:Slash("duel")
R.Play(11, 0.5)                            -- invite, accept, go; the countdown runs
-- 22 jumps each; Tarvik is a beat ahead all the way and lands his 22nd first.
local ja = R.Jumper(A, 4.3, 1.2, 4.3 + 21 * 1.2 + 0.1)
local jb = R.Jumper(B, 5.0, 1.17, 5.0 + 21 * 1.17 + 0.1)
R.Play(46, 0.25, function(t) ja(t) jb(t) end)
return R.Result({ id = "tie", title = "A tie, decided by who got there first", screens = "side", clients = #Sim.clients })
