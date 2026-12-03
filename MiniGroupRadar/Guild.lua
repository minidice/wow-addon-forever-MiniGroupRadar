-- Shares my location with my guild in the OpenMap format (prefix OpenMapLoc), which UnrealWorld,
-- GuildHelper, MapUtils and OpenMap-compatible addons all read. Message format and timings follow
-- OpenMap's Friends.lua (MIT, see LICENSE.txt). Receiving guild locations comes later.
local _, ns = ...
local Core, P = ns.Core, ns.Player

local Guild = {}
ns.Guild = Guild

local PREFIX = "OpenMapLoc"
local TICK = 2           -- seconds between checks
local SEND_EVERY = 10    -- while moving
local STILL_EVERY = 60   -- standing still
local MOVED = 0.002      -- map units that count as a move
local RETRY_S = 2        -- after a send the game refused

local sharing = false    -- others are showing my place (an L1 went out and no L0 since)
local last = { at = -math.huge }
local retryAt = -math.huge
local started = false

local function Send(text)
  if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return false end
  local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, "GUILD")
  local sent = ok and (res == nil or res == true or res == 0
    or (Enum and Enum.SendAddonMessageResult and res == Enum.SendAddonMessageResult.Success)) or false
  if not sent then retryAt = GetTime() + RETRY_S end
  return sent
end

local function Forget()
  sharing = false
  last = { at = -math.huge }
end

-- the goodbye: they stop showing where I was
local function Stop()
  if sharing and Send("L0") then Forget() end
end

-- force: send now whatever the timing (sharing was just turned on)
function Guild.Tick(force)
  if not started then return end
  local now = GetTime()
  if not force and now < retryAt then return end   -- (a setting change goes at once)
  -- no guild to tell; the guild can also vanish for a moment (loading screens), so a goodbye still owed stays owed
  if not IsInGuild() then last = { at = -math.huge } return end
  if Core.Get("guildShare") ~= true or Core.Blocked("guildShare") or P.AppearOffline() then Stop() return end
  local m, x, y = P.Here()
  if not m then Stop() return end
  local moved = m ~= last.map or math.abs(x - last.x) > MOVED or math.abs(y - last.y) > MOVED
  if not force and now - last.at < (moved and SEND_EVERY or STILL_EVERY) then return end
  local class, level = P.ClassLevel()
  if Send(("L1\t%d\t%.4f\t%.4f\t%s\t%d"):format(m, x, y, class, level)) then
    sharing = true
    last.map, last.x, last.y, last.at = m, x, y, now
  end
end

function Guild.Sharing() return sharing end

local reported = false
local function Run(force)
  local ok, err = pcall(Guild.Tick, force)
  if not ok and not reported then
    reported = true
    if geterrorhandler then geterrorhandler()(err) else error(err, 0) end
  end
end

Core.On("guildShare", function() Run(true) end)
Core.OnLogin(function() started = true end)

local tickIn = 0
local clock = CreateFrame("Frame")
Guild.clock = clock
clock:SetScript("OnUpdate", function(_, elapsed)
  tickIn = tickIn - (elapsed or 0)
  if tickIn > 0 then return end
  tickIn = TICK
  Run(false)
end)
