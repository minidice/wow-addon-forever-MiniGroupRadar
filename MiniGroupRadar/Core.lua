-- Per-character settings, conflict detection with other location addons, change notifications.
local ADDON, ns = ...

local Core = {}
ns.Core = Core

Core.DEFAULTS = {
  guildShow = true,     -- show guild members on the map
  guildShare = true,    -- share my location with the guild (user decision: on by default)
  roomJoin = true,      -- this character joins the (account-wide) friend rooms
  roomState = {},       -- room code -> "hide" | "off": this character's status in that group (online if absent)
  welcomed = false,     -- first-login notice already shown
  minimapAngle = 225,   -- minimap button angle in degrees
  dotStyle = 2,         -- map dots: how group and guild differ (Pins.lua, /mgr style)
  foldGroup = false,    -- the window's group part folded away
  foldGuild = false,    -- the window's guild part folded away
  -- framePos = nil     -- popup position { point, x, y }
}

-- Addons that already do a feature: while one is enabled ours stays off (docs/PLAN.md §2).
-- Checked in this order; the first enabled one is named as the reason.
local CONFLICTS = {
  { name = "UnrealWorld", features = { "guildShow", "guildShare", "rooms", "roomJoin" } },
  { name = "GuildHelper", features = { "guildShow", "guildShare" } },
  { name = "MapUtils", features = { "guildShow", "guildShare" } },
  { name = "OpenMap", features = { "guildShow", "guildShare" } },
}

local blocked = {}
local listeners = {}
local loginCallbacks = {}

local function IsLoaded(name)
  local fn = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  return fn ~= nil and fn(name) and true or false
end

local function DetectConflicts()
  blocked = {}
  for _, c in ipairs(CONFLICTS) do
    if IsLoaded(c.name) then
      for _, feature in ipairs(c.features) do blocked[feature] = blocked[feature] or c.name end
    end
  end
end

local function Copy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = Copy(x) end
  return t
end

-- feature: "guildShow" | "guildShare" | "rooms". Returns the blocking addon's name or nil.
function Core.Blocked(feature)
  return blocked[feature]
end

-- The saved variables keep the addon's earlier name (MiniGuildRadarDB / MiniGuildRadarCharDB) on purpose:
-- test builds were called MiniGuildRadar, and their saved files carry over by renaming the file alone.

-- Joined friend rooms, account-wide (every character joins the same rooms):
-- { { code, name, nameAt }, ... }, at most 5, in popup order. (My status per group is per character: roomState.)
function Core.Rooms()
  return MiniGuildRadarDB and MiniGuildRadarDB.rooms
end

function Core.Get(key)
  return Core.db and Core.db[key]
end

-- Saves and notifies listeners. A blocked feature is not changed: returns false.
function Core.Set(key, value)
  if blocked[key] then return false end
  Core.db[key] = value
  for _, fn in ipairs(listeners[key] or {}) do fn(value) end
  return true
end

function Core.On(key, fn)
  listeners[key] = listeners[key] or {}
  table.insert(listeners[key], fn)
end

-- Runs fn at PLAYER_LOGIN, after conflicts are known, in registration order.
function Core.OnLogin(fn)
  table.insert(loginCallbacks, fn)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")

-- First-login notice: sharing is on by default, so the popup opens once (expanded, with a notice
-- line) the first time this character is in a guild with sharing not blocked by another addon.
function Core.ShouldWelcome()
  return Core.db ~= nil and not Core.db.welcomed and Core.db.guildShare == true and IsInGuild()
    and not Core.Blocked("guildShare") and true or false
end

local function StopWaiting()
  events:UnregisterEvent("PLAYER_GUILD_UPDATE")
  events:UnregisterEvent("PLAYER_REGEN_ENABLED")
end

local function TryWelcome()
  if not Core.db or Core.db.welcomed or Core.Blocked("guildShare") or not Core.db.guildShare then
    StopWaiting()
    return
  end
  if not IsInGuild() then
    events:RegisterEvent("PLAYER_GUILD_UPDATE")    -- guild info may come late, or they join later
    return
  end
  if InCombatLockdown() then
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    return
  end
  StopWaiting()
  Core.db.welcomed = true
  if ns.UI then ns.UI.Open({ expanded = true, notice = true }) end
end

Core.OnLogin(function() C_Timer.After(5, TryWelcome) end)

events:SetScript("OnEvent", function(_, event, arg1)
  if event == "PLAYER_GUILD_UPDATE" or event == "PLAYER_REGEN_ENABLED" then
    TryWelcome()
  elseif event == "ADDON_LOADED" and arg1 == ADDON then
    MiniGuildRadarCharDB = MiniGuildRadarCharDB or {}
    for k, v in pairs(Core.DEFAULTS) do
      if MiniGuildRadarCharDB[k] == nil then MiniGuildRadarCharDB[k] = Copy(v) end
    end
    Core.db = MiniGuildRadarCharDB
    -- earlier test builds kept "hide my location" as roomHide = { [code] = true }
    if type(Core.db.roomHide) == "table" then
      for code, on in pairs(Core.db.roomHide) do
        if on and Core.db.roomState[code] == nil then Core.db.roomState[code] = "hide" end
      end
      Core.db.roomHide = nil
    end
    MiniGuildRadarDB = MiniGuildRadarDB or {}
    MiniGuildRadarDB.rooms = MiniGuildRadarDB.rooms or {}
  elseif event == "PLAYER_LOGIN" then
    DetectConflicts()
    for _, fn in ipairs(loginCallbacks) do fn() end
  end
end)
Core.events = events
