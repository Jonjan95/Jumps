# Run the addon's main chunk in Lua 5.1 with a stand-in for the WoW API, to
# catch errors that happen while the file loads (before PLAYER_LOGIN).
# Usage: python -I loadtest.py <pylib dir> <file.lua>
import sys
sys.path.insert(0, sys.argv[1])
import lupa.lua51 as l51

src = open(sys.argv[2], encoding="utf-8").read()
rt = l51.LuaRuntime()
harness = r'''
local src = ...
local function magic()
    local m = {}
    return setmetatable(m, {
        __index = function() return magic() end,
        __call = function() return magic() end,
        __concat = function(a, b) return tostring(a) .. tostring(b) end,
        __tostring = function() return "<api>" end,
    })
end
local env = setmetatable({}, { __index = function(t, k)
    local real = _G[k]
    if real ~= nil then return real end
    local v = magic(); rawset(t, k, v); return v
end })
env._G = env
env.StaticPopupDialogs = {}
env.SlashCmdList = {}
env.UISpecialFrames = {}
env.strsplit = function(sep, s) local out = {} for p in (s .. sep):gmatch("(.-)" .. sep) do out[#out + 1] = p end return unpack(out) end
local f, err = loadstring(src, "=JumpCounter.lua")
if not f then return "compile: " .. err end
setfenv(f, env)
local ok, rerr = pcall(f, "JumpCounter")
if not ok then return "load: " .. tostring(rerr) end
if not env.SlashCmdList.JUMPCOUNTER then return "load: /jumps was not registered" end
return nil
'''
err = rt.execute(harness, src)
print("load OK" if err is None else err)
sys.exit(0 if err is None else 1)
