# Compile a Lua file with a real Lua 5.1-compatible compiler (WoW uses Lua 5.1),
# catching limits a parser misses: >200 locals, >60 upvalues, etc.
# Usage: python -I compile51.py <pylib dir> <file.lua>
import sys
sys.path.insert(0, sys.argv[1])
src = open(sys.argv[2], encoding="utf-8").read()

engines = []
try:
    import lupa.lua51 as l51
    engines.append(("lua5.1", l51))
except ImportError:
    pass
try:
    import lupa.luajit21 as lj
    engines.append(("luajit", lj))
except ImportError:
    pass
if not engines:
    import lupa
    engines.append(("lupa default", lupa))

ok = True
for name, mod in engines:
    rt = mod.LuaRuntime()
    load = rt.eval("function(s) local f, err = loadstring(s, '=JumpCounter.lua') return err end")
    err = load(src)
    print(f"{name}: {'OK' if err is None else err}")
    ok = ok and err is None
sys.exit(0 if ok else 1)
