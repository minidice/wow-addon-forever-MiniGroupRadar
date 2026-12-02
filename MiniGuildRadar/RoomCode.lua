-- Room codes and room names: pure functions, no game state.
-- Based on UnrealWorld Room.lua (MIT, Copyright (c) 2026 rikitikitavyy) - see LICENSE.txt.
-- The code format is UnrealWorld's friend-room protocol (docs/PROTOCOLS.md).
local _, ns = ...

local RC = {}
ns.RoomCode = RC

local ALPHA = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
local NAME_MAX = 32
RC.ALPHA = ALPHA

local VAL = {}
for i = 1, #ALPHA do VAL[ALPHA:sub(i, i)] = i - 1 end

-- a small mixing pool, stirred with time and input, on top of math.random
local pool = 2463534242
local function Stir(x)
  x = tonumber(x) or 0
  local f = math.floor(math.abs(x) * 1000003) % 4294967296
  pool = (pool * 1664525 + 1013904223 + f) % 4294967296
end
local function Rand32()
  Stir(debugprofilestop and debugprofilestop() or 0)
  Stir(GetTime and GetTime() or 0)
  pool = (pool * 1664525 + 1013904223) % 4294967296
  return (math.random(0, 31) + math.floor(pool / 134217728)) % 32
end
RC.Stir = Stir

-- 16th character: sum of (2i-1) * value over the first 15, mod 32
function RC.CheckChar(body)
  local s = 0
  for i = 1, 15 do s = s + (2 * i - 1) * VAL[body:sub(i, i)] end
  s = s % 32
  return ALPHA:sub(s + 1, s + 1)
end

-- rand(): 0..31; defaults to the stirred pool
function RC.NewCode(rand)
  if not rand then
    Stir(time and time() or 0)
    if GetCursorPosition then local x, y = GetCursorPosition() Stir(x) Stir(y) end
    if GetFramerate then Stir(GetFramerate()) end
    rand = Rand32
  end
  local t = {}
  for i = 1, 15 do
    local v = rand() % 32
    t[i] = ALPHA:sub(v + 1, v + 1)
  end
  local body = table.concat(t)
  return body .. RC.CheckChar(body)
end

function RC.Pretty(code)
  return "UW-" .. code:sub(1, 4) .. "-" .. code:sub(5, 8) .. "-" .. code:sub(9, 12) .. "-" .. code:sub(13, 16)
end

-- Returns code, or nil plus "empty" | "bad" | "short" | "long" | "typo" and the cleaned length.
function RC.Parse(text)
  if type(text) ~= "string" then return nil, "empty", 0 end
  local s = (text:upper():gsub("[^%w]", ""))
  if #s ~= 16 and s:sub(1, 2) == "UW" then s = s:sub(3) end
  if #s == 0 then return nil, "empty", 0 end
  for i = 1, #s do if not VAL[s:sub(i, i)] then return nil, "bad", #s end end
  if #s < 16 then return nil, "short", #s end
  if #s > 16 then return nil, "long", #s end
  if RC.CheckChar(s:sub(1, 15)) ~= s:sub(16) then return nil, "typo", 16 end
  return s
end

-- chat channel name and password of a room
function RC.Chan(code)
  return "UW" .. code:sub(1, 8), code:sub(9, 16)
end

function RC.IsRoomChannel(name)
  return type(name) == "string" and #name == 10 and name:upper():match("^UW[" .. ALPHA .. "]+$") ~= nil
end

-- no "|", control characters become spaces, trimmed, at most 32 characters (UTF-8)
function RC.CleanName(s)
  if type(s) ~= "string" then return nil end
  -- ASCII control characters only: "%c" follows the C library's locale and can eat UTF-8 bytes
  s = s:gsub("|", ""):gsub("[%z\1-\31\127]", " "):gsub("^%s+", ""):gsub("%s+$", "")
  local out, n = {}, 0
  for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    n = n + 1
    if n > NAME_MAX then break end
    out[n] = ch
  end
  s = table.concat(out)
  return s ~= "" and s or nil
end
