-- My own position and identity: shared by rooms and (later) guild sharing.
-- Based on UnrealWorld Guild.lua (MIT, Copyright (c) 2026 rikitikitavyy) - see LICENSE.txt.
local _, ns = ...

local P = {}
ns.Player = P

local function Realm()
  local r = GetRealmName and GetRealmName() or ""
  return type(r) == "string" and r:gsub("[%s%-]", "") or ""
end

local function Surnames()
  return RegionalUniqueNamesEnabled ~= nil and select(2, pcall(RegionalUniqueNamesEnabled)) == true
end

-- "Name-Realm" key for a sender; Forever has no realm names, so names stay as they are there
function P.Full(name)
  if type(name) ~= "string" or name == "" then return nil end
  if name:find("-", 1, true) then return name end
  local r = Realm()
  return r ~= "" and (name .. "-" .. r) or name
end

local function MyName()
  local n, s = UnitName("player")
  if type(s) == "string" and s ~= "" then
    if Surnames() then return n .. " " .. s end
    return n .. "-" .. s
  end
  return n
end

-- my name as other players see it ("Name Surname" on Forever)
function P.Shown()
  local n, s = UnitName("player")
  if Surnames() and type(s) == "string" and s ~= "" then return n .. " " .. s end
  return n
end

function P.IsMe(full)
  if type(full) ~= "string" then return false end
  if full == P.Full(MyName()) then return true end
  local short = Ambiguate and Ambiguate(full, "none")
  local n = Surnames() and MyName() or UnitName("player")
  return short ~= nil and n ~= nil and short == n
end

function P.InInstance()
  local ok, inside = pcall(IsInInstance)
  return ok and inside == true
end

-- map, x, y of where I stand; nil inside instances or when the game has no position
function P.Here()
  if P.InInstance() then return nil end
  local okB, best = pcall(C_Map.GetBestMapForUnit, "player")
  if not okB or type(best) ~= "number" then return nil end
  local okP, pos = pcall(C_Map.GetPlayerMapPosition, best, "player")
  if not okP or not pos then return nil end
  local okX, x, y = pcall(pos.GetXY, pos)
  if not okX or type(x) ~= "number" or type(y) ~= "number" then return nil end
  if issecretvalue and (issecretvalue(x) or issecretvalue(y)) then return nil end
  if x <= 0 and y <= 0 then return nil end
  return best, x, y
end

-- my class file name ("HUNTER") and level, as the location messages carry them
function P.ClassLevel()
  local _, class = UnitClass("player")
  class = type(class) == "string" and class or ""
  return class, tonumber(UnitLevel("player")) or 0
end

-- Battle.net "Appear Offline": rooms then show me as hidden. Checked at most every 5 s.
local offline = { at = -math.huge, on = false }
function P.AppearOffline()
  local now = GetTime()
  if now - offline.at < 5 then return offline.on end
  offline.at = now
  local info
  if C_BattleNet and C_BattleNet.GetAccountInfoByGUID and UnitGUID then
    local ok, r = pcall(C_BattleNet.GetAccountInfoByGUID, UnitGUID("player"))
    if ok and type(r) == "table" then info = r end
  end
  if not info and BNGetInfo and C_BattleNet and C_BattleNet.GetAccountInfoByID then
    local ok, account = pcall(BNGetInfo)
    local isSelf = ok and account and (not BNIsSelf or select(2, pcall(BNIsSelf, account)) == true)
    if isSelf then
      local ok2, r = pcall(C_BattleNet.GetAccountInfoByID, account)
      if ok2 and type(r) == "table" then info = r end
    end
  end
  local on = false
  if info then
    local game = type(info.gameAccountInfo) == "table" and info.gameAccountInfo or nil
    on = info.appearOffline == true or (game and game.isAppearOffline == true) or false
  end
  offline.on = on
  return on
end

function P.ZoneName(map)
  if type(map) ~= "number" or not (C_Map and C_Map.GetMapInfo) then return nil end
  local ok, info = pcall(C_Map.GetMapInfo, map)
  return ok and type(info) == "table" and info.name or nil
end

-- Forever names have two parts ("Name Surname"); addons and the roster write the gap as a space or a
-- hyphen, in any case. NameKey makes those the same; MainName is the first part alone.
function P.NameKey(name) return (name:lower():gsub("[%s%-]+", " ")) end
function P.MainName(name) return (name:match("^[^%s%-]+") or name):lower() end
