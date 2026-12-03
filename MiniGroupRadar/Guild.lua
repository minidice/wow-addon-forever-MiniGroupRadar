-- Guild locations.
-- Sending: my location to my guild in the OpenMap format (prefix OpenMapLoc), which UnrealWorld,
-- GuildHelper, MapUtils and OpenMap-compatible addons all read. Message format and timings follow
-- OpenMap's Friends.lua (MIT, see LICENSE.txt).
-- Receiving: every guild location format used on Forever; the parser table is based on UnrealWorld
-- Guild.lua's READ table (MIT, Copyright (c) 2026 rikitikitavyy - see LICENSE.txt), plus class/level and Kinship.
local _, ns = ...
local Core, P, L = ns.Core, ns.Player, ns.L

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

-- ---------------------------------------------------------------------------
-- Receiving
-- ---------------------------------------------------------------------------
local GONE_AFTER = 150   -- a person not heard from for this long is dropped
local KIN_PARTS, KIN_WAIT = 30, 30

local live = {}     -- full name -> { full, short, me, map, x, y, class, level, at, src }
local roster = {}   -- name key -> { class, level } (see NameKey)
local rosterMain = {}   -- main name -> { class, level }, or false when two members share it
local kin = {}      -- Kinship long messages being put together: "sender#id" -> { total, count, parts, at }
Guild.test = false  -- /mgr test: my own echo shows too (this session only)

local function Changed()
  if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end

local function Num(s) return tonumber(s) end
local function Class(s) return type(s) == "string" and s ~= "" and s:upper() or nil end

-- Kinship: "P:map:x:y:..." (thousandths), or "D:id:part:parts:chunk" pieces that join into "k=v;" pairs
-- (c class, l level, mp map, px / py thousandths; "~HH" is an escaped byte)
local function KinshipRead(t, full)
  local kind, body = t:match("^(%u):(.*)$")
  if kind == "P" then
    local m, x, y = body:match("^(%d+):(%d+):(%d+)")
    if not m then return end
    return Num(m), Num(x) / 1000, Num(y) / 1000
  end
  if kind ~= "D" then return end
  local id, part, total, chunk = body:match("^(%d+):(%d+):(%d+):(.*)$")
  part, total = Num(part), Num(total)
  if not id or total < 1 or total > KIN_PARTS or part < 1 or part > total then return end
  local now = GetTime()
  for k, e in pairs(kin) do if now - e.at > KIN_WAIT then kin[k] = nil end end
  local key = full .. "#" .. id
  local e = kin[key]
  if not e then e = { total = total, count = 0, parts = {}, at = now } kin[key] = e end
  if e.total ~= total or e.parts[part] then return end
  e.parts[part], e.count = chunk, e.count + 1
  if e.count < total then return end
  kin[key] = nil
  local f = {}
  for pair in table.concat(e.parts):gmatch("[^;]+") do
    local k, v = pair:match("^(%w+)=(.*)$")
    if k then f[k] = (v:gsub("~(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
  end
  local x, y = Num(f.px), Num(f.py)
  if not x or not y then return end
  return Num(f.mp), x / 1000, y / 1000, Class(f.c), Num(f.l)
end

-- prefix -> function(text, sender) returning map, x, y, class, level (x, y 0..1), or "stop"
local READ = {
  UnrealWorld = function(t)
    if t == "P0" then return "stop" end
    local m, x, y = t:match("^P1\t(%d+)\t([%d%.]+)\t([%d%.]+)")
    return Num(m), Num(x), Num(y)
  end,
  OpenMapLoc = function(t)
    if t:sub(1, 2) == "L0" then return "stop" end
    local m, x, y, c, l = t:match("^L1\t(%d+)\t([%d%.]+)\t([%d%.]+)\t?(%a*)\t?(%d*)")
    return Num(m), Num(x), Num(y), Class(c), Num(l)
  end,
  MapUtils = function(t)   -- GuildHelper and MapUtils
    local m, x, y, c, l = t:match("^G(%d+):(%d+):(%d+):?(%a*):?(%d*)")
    if not m then return end
    return Num(m), Num(x) / 10000, Num(y) / 10000, Class(c), Num(l)
  end,
  GMD1 = function(t)       -- GuildMapDots
    local m, x, y, c = t:match("^P|(%d+)|(%d+)|(%d+)|?(%a*)")
    if not m then return end
    return Num(m), Num(x) / 10000, Num(y) / 10000, Class(c)
  end,
  GuildMapEx1 = function(t)   -- GuildMap
    local f = {}
    for v in (t .. ","):gmatch("([^,]*),") do f[#f + 1] = v end
    return Num(f[8]), Num(f[6]), Num(f[7]), Class(f[4]), Num(f[3])
  end,
  GQHMAP = function(t)     -- GuildAtlas
    if t == "0" then return "stop" end
    local m, x, y = t:match("^1;(%d+);([%d%.]+);([%d%.]+)$")
    return Num(m), Num(x), Num(y)
  end,
  GCF1 = function(t)       -- GuildCrest
    local m, x, y, c, l = t:match("^1~POS~[^~]*~(%d+)~([%d%.]+)~([%d%.]+)~(%u+)~(%d+)~%d+$")
    return Num(m), Num(x), Num(y), Class(c), Num(l)
  end,
  Kinship = KinshipRead,
}
Guild.READ = READ

-- Forever names have two parts (name + surname), written "Name Surname" or "Name-Surname" depending on
-- where they come from: compare them without case, with a space or hyphen alike
local NameKey, MainName = ns.Player.NameKey, ns.Player.MainName

-- roster entry for a sender: the whole name first, else the main name when only one member has it
local function RosterOf(name)
  if type(name) ~= "string" then return nil end
  return roster[NameKey(name)] or rosterMain[MainName(name)] or nil
end

local function Reading()
  return Core.Get("guildShow") == true and not Core.Blocked("guildShow")
end

local function Heard(prefix, text, channel, sender)
  local read = READ[prefix]
  -- (before login the addons that block this aren't known yet)
  if not started or not read or channel ~= "GUILD" or type(text) ~= "string" or #text > 255 or not Reading() then return end
  local full = P.Full(sender)
  if not full then return end
  local me = P.IsMe(full)
  if me and not Guild.test then return end
  local map, x, y, class, level = read(text, full)
  if map == "stop" then
    if live[full] then live[full] = nil Changed() end
    return
  end
  if type(map) ~= "number" or type(x) ~= "number" or type(y) ~= "number" or x ~= x or y ~= y
    or x <= 0 or y <= 0 or x > 1 or y > 1 then return end
  local r = RosterOf(sender) or {}
  local old = live[full]
  local m = {
    full = full, sender = sender, me = me or nil, short = Ambiguate and Ambiguate(full, "none") or full:match("^[^-]+"),
    map = map, x = x, y = y, class = class or r.class, level = level or r.level, at = GetTime(), src = prefix,
  }
  live[full] = m
  -- the window shows name and zone: redraw only when those change (a big guild sends many messages)
  if not old or old.map ~= m.map or old.class ~= m.class then Changed() end
end

local function ReadRoster()
  roster, rosterMain = {}, {}
  if not Reading() or not (GetNumGuildMembers and GetGuildRosterInfo) then return end
  local n = tonumber((GetNumGuildMembers())) or 0
  for i = 1, n do
    local ok, name, _, _, level, _, _, _, _, _, _, class = pcall(GetGuildRosterInfo, i)
    if ok and type(name) == "string" and name ~= "" then
      local r = { class = Class(class), level = tonumber(level) }
      roster[NameKey(name)] = r
      local main = MainName(name)
      if rosterMain[main] == nil then rosterMain[main] = r else rosterMain[main] = false end
    end
  end
  local filled = false
  for _, m in pairs(live) do
    local r = RosterOf(m.sender)
    if r and ((not m.class and r.class) or (not m.level and r.level)) then
      m.class, m.level = m.class or r.class, m.level or r.level
      filled = true
    end
  end
  if filled then Changed() end
end

local function AskRoster()
  if not IsInGuild() then return end
  if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster)
  elseif GuildRoster then pcall(GuildRoster) end
end

-- guild members sharing their location, by name:
-- { me, name, class, level, zone, map, x, y, at, src }
function Guild.Members()
  local now, out = GetTime(), {}
  for _, m in pairs(live) do
    if now - m.at <= GONE_AFTER then
      out[#out + 1] = { me = m.me, name = m.me and P.Shown() or m.short, class = m.class, level = m.level,
        zone = P.ZoneName(m.map), map = m.map, x = m.x, y = m.y, at = m.at, src = m.src }
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end

-- /mgr test: made-up guild members around me, so one person can see the list and the map dots work.
-- Read locally through three of the real formats; nothing made-up is ever sent.
local function Around(x, dx) return math.min(0.99, math.max(0.01, x + dx)) end
local function FakeNames() return { L.testMage, L.testWarrior, L.testHunter } end

local function HearFakes()
  if not Guild.test then return end
  local map, x, y = P.Here()
  if not map then return end
  Heard("OpenMapLoc", ("L1	%d	%.4f	%.4f	MAGE	30"):format(map, Around(x, 0.04), Around(y, 0.02)), "GUILD", L.testMage)
  Heard("MapUtils", ("G%d:%d:%d:WARRIOR:44:MiniGroupRadar:0:Alliance"):format(map,
    math.floor(Around(x, -0.03) * 10000 + 0.5), math.floor(Around(y, 0.04) * 10000 + 0.5)), "GUILD", L.testWarrior)
  Heard("GCF1", ("1~POS~0~%d~%.4f~%.4f~HUNTER~25~1"):format(map, Around(x, 0.02), Around(y, -0.05)), "GUILD", L.testHunter)
end

function Guild.SetTest(on)
  Guild.test = on and true or false
  if Guild.test then
    HearFakes()
  else
    for full, m in pairs(live) do if m.me then live[full] = nil end end
    for _, name in ipairs(FakeNames()) do
      local full = P.Full(name)
      if full then live[full] = nil end
    end
  end
  Changed()
end

local function Sweep()
  local now, gone = GetTime(), false
  for full, m in pairs(live) do
    if now - m.at > GONE_AFTER then live[full] = nil gone = true end
  end
  if gone then Changed() end
end

-- ---------------------------------------------------------------------------
-- Clock and events
-- ---------------------------------------------------------------------------
local reported = false
local function Safe(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok and not reported then
    reported = true
    if geterrorhandler then geterrorhandler()(err) else error(err, 0) end
  end
end

Core.On("guildShare", function() Safe(Guild.Tick, true) end)
Core.On("guildShow", function(on)
  if not on then live = {} kin = {} Changed() end
end)
Core.OnLogin(function()
  started = true
  live = {}
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    for prefix in pairs(READ) do pcall(C_ChatInfo.RegisterAddonMessagePrefix, prefix) end
  end
  AskRoster()
end)

local events = CreateFrame("Frame")
Guild.events = events
events:RegisterEvent("CHAT_MSG_ADDON")
events:RegisterEvent("GUILD_ROSTER_UPDATE")
events:RegisterEvent("PLAYER_GUILD_UPDATE")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event, ...)
  if event == "CHAT_MSG_ADDON" then
    Safe(Heard, ...)
  elseif event == "GUILD_ROSTER_UPDATE" then
    Safe(ReadRoster)
  elseif event == "PLAYER_GUILD_UPDATE" then
    if not IsInGuild() and next(live) then live = {} Changed() end
    AskRoster()
  elseif event == "PLAYER_ENTERING_WORLD" then
    AskRoster()
  end
end)

local tickIn = 0
local clock = CreateFrame("Frame")
Guild.clock = clock
clock:SetScript("OnUpdate", function(_, elapsed)
  tickIn = tickIn - (elapsed or 0)
  if tickIn > 0 then return end
  tickIn = TICK
  Safe(Guild.Tick, false)
  Safe(HearFakes)
  Safe(Sweep)
end)
