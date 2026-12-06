# Usage: python -I runsim.py <pylib> <addon.lua> <sim.lua> <scenario.lua>
import sys
sys.path.insert(0, sys.argv[1])
import lupa.lua51 as l51
read = lambda p: open(p, encoding="utf-8").read()
rt = l51.LuaRuntime()
load = rt.eval("function(src, name) local f, e = loadstring(src, name) if not f then error(e) end return f end")
sim = load(read(sys.argv[3]), "=sim.lua")(read(sys.argv[2]))
print(load(read(sys.argv[4]), "=scenario.lua")(sim))
