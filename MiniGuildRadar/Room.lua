-- UnrealWorld-compatible friend rooms: a hidden chat channel per room, addon messages on it.
-- Based on UnrealWorld Room.lua (MIT, Copyright (c) 2026 rikitikitavyy) - see LICENSE.txt.
-- The protocol is UnrealWorld's (docs/PROTOCOLS.md); the room list is account-wide (Core.Rooms),
-- whether this character takes part is per character (Core "roomJoin").
local _, ns = ...
local Core, RC, P, L = ns.Core, ns.RoomCode, ns.Player, ns.L

local Room = {}
ns.Room = Room

local PREFIX = "UnrealWorld"
local MAX_ROOMS = 5
local GONE_AFTER = 150
local JOIN_DELAY = 6
local JOIN_STEP = 1.5
local JOIN_WAIT = 8
local JOIN_TRIES = 3
local MAX_CHANNELS = 10
local RETRY_S = 2

Room.PREFIX = PREFIX
Room.MAX = MAX_ROOMS
Room.GONE_AFTER = GONE_AFTER

local FAIL_TEXT = { full = "failFull", password = "failPassword", banned = "failBanned" }

local rooms = {}     -- code -> runtime state
local leaving = {}   -- channel -> true while we leave it ourselves (its YOU_LEFT is ours)
local entered = false
Room.rooms = rooms

-- ---------------------------------------------------------------------------
-- Saved rooms (account-wide)
-- ---------------------------------------------------------------------------
local function Saved(code)
  for _, e in ipairs(Core.Rooms() or {}) do if e.code == code then return e end end
end

local function NameOf(e)
  return e.name or L.roomUnnamed:format(e.code:sub(1, 4))
end
Room.NameOf = NameOf

-- rooms run only when no other addon does them and this character takes part
local function Active()
  return not Core.Blocked("rooms") and Core.Get("roomJoin") ~= false
end

local function BlockedText()
  local by = Core.Blocked("rooms")
  return by and L.blocked:format(by) or nil
end

local function Changed()
  if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end
Room.Changed = Changed

-- ---------------------------------------------------------------------------
-- Runtime state and the channel
-- ---------------------------------------------------------------------------
local function RT(code)
  local r = rooms[code]
  if not r then
    local chan, pass = RC.Chan(code)
    r = { code = code, chan = chan, pass = pass, state = "off", tries = 0, triedAt = 0, joinedAt = -math.huge,
      members = {}, last = { at = -math.huge }, sendNow = false }
    rooms[code] = r
  end
  return r
end
Room.RT = RT

local function ChannelNum(r)
  if not r or not GetChannelName then return 0 end
  local ok, id = pcall(GetChannelName, r.chan)
  return ok and tonumber(id) or 0
end
Room.ChannelNum = ChannelNum

local function ChannelCount()
  if not GetChannelList then return 0 end
  local ok, n = pcall(function(...) return select("#", ...) end, GetChannelList())
  return ok and math.floor((n or 0) / 3) or 0
end

-- Sends on the room's channel; a message the game holds back is retried RETRY_S later.
local function Send(r, text)
  local num = ChannelNum(r)
  if num <= 0 or not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return false end
  local ok, res = pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, "CHANNEL", tostring(num))
  local sent = ok and (res == nil or res == true or res == 0
    or (Enum and Enum.SendAddonMessageResult and res == Enum.SendAddonMessageResult.Success)) or false
  if not sent then r.retryAt = GetTime() + RETRY_S end
  return sent
end
Room.Send = Send

local function TryJoin(r)
  r.tries = r.tries + 1
  r.triedAt = GetTime()
  local f = JoinPermanentChannel or JoinTemporaryChannel or JoinChannelByName
  if f then pcall(f, r.chan, r.pass) end
end

local function Connected(r)
  r.state, r.why = "on", nil
  r.joinedAt = GetTime()
  r.last.at, r.last.kind = -math.huge, nil
  r.helloAt = nil
  r.helloWanted = not Send(r, "RH")
  if not r.helloWanted then r.helloAt = GetTime() end
  r.sendNow = true
  Changed()
end

local function Fail(r, reason)
  r.state, r.why = "fail", reason
  Changed()
end

local function Start(r)
  wipe(r.members)
  r.tries, r.joinAt = 0, nil
  if ChannelNum(r) > 0 then Connected(r) return end
  r.state, r.why = "joining", nil
  TryJoin(r)
  Changed()
end

-- leaves the channel (saying goodbye first when connected); the room itself stays saved
local function Quit(r)
  if r.state == "on" then Send(r, "RB") end
  if ChannelNum(r) > 0 then
    leaving[r.chan] = true
    if LeaveChannelByName then pcall(LeaveChannelByName, r.chan) end
  elseif r.state == "joining" and LeaveChannelByName then
    pcall(LeaveChannelByName, r.chan)   -- a join still on its way
  end
  r.state, r.why, r.joinAt, r.helloWanted, r.replyAt = "off", nil, nil, nil, nil
  wipe(r.members)
end

-- every saved room not already in or on its way, JOIN_STEP apart from now + delay
local function Schedule(delay)
  local now = GetTime()
  local i = 0
  for _, e in ipairs(Core.Rooms() or {}) do
    local r = RT(e.code)
    if r.state ~= "on" and r.state ~= "joining" then
      r.joinAt = now + delay + i * JOIN_STEP
      i = i + 1
    end
  end
end

-- Create and Join bring a character that stayed out back into the rooms.
local function TurnOn()
  if Core.Get("roomJoin") == false then Core.Set("roomJoin", true) end
end

Core.On("roomJoin", function(on)
  if on then
    if entered then Schedule(0) end
  else
    for _, r in pairs(rooms) do Quit(r) end
  end
  Changed()
end)

-- ---------------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------------
Room.Pretty = RC.Pretty

local function ParseError(kind, len)
  if kind == "short" then return L.errShort:format(len) end
  if kind == "long" then return L.errLong:format(len) end
  if kind == "bad" then return L.errBad end
  if kind == "typo" then return L.errTypo end
  return L.errEmpty
end

local function Add(e)
  local list = Core.Rooms()
  list[#list + 1] = e
  TurnOn()
  Start(RT(e.code))
end

-- Returns the new code, or nil and the reason to show.
function Room.Create()
  local blocked = BlockedText()
  if blocked then return nil, blocked end
  if #Core.Rooms() >= MAX_ROOMS then return nil, L.errMax:format(MAX_ROOMS) end
  local code = RC.NewCode()
  Add({ code = code, name = RC.CleanName(L.roomDefaultName:format(P.Shown() or "?")), nameAt = GetServerTime() })
  return code
end

-- text: a code as typed or pasted ("UW-XXXX-..." or bare). Returns the code, or nil and the reason.
function Room.Join(text)
  local blocked = BlockedText()
  if blocked then return nil, blocked end
  local code, kind, len = RC.Parse(text)
  if not code then return nil, ParseError(kind, len) end
  if Saved(code) then
    TurnOn()
    local r = RT(code)
    if r.state == "fail" or r.state == "off" then Start(r) else Changed() end
    return code
  end
  if #Core.Rooms() >= MAX_ROOMS then return nil, L.errMax:format(MAX_ROOMS) end
  Add({ code = code })
  return code
end

function Room.Leave(code)
  local r = rooms[code]
  if r then
    if r.state == "on" then Send(r, "RB") end
    leaving[r.chan] = true
    if LeaveChannelByName then pcall(LeaveChannelByName, r.chan) end
    rooms[code] = nil
  end
  local list = Core.Rooms() or {}
  for i = #list, 1, -1 do if list[i].code == code then table.remove(list, i) end end
  Changed()
end

function Room.Rename(code, name)
  local e, r = Saved(code), rooms[code]
  name = RC.CleanName(name)
  if not e or not name or name == e.name then return end
  e.name, e.nameAt = name, GetServerTime()
  if r and r.state == "on" then Send(r, ("RN\t%d\t%s"):format(e.nameAt, name)) end
  Changed()
end

-- hide my place in this room (account-wide, like the room list)
function Room.SetHide(code, hide)
  local e = Saved(code)
  if not e then return end
  e.hide = hide and true or nil
  local r = rooms[code]
  if r then r.sendNow = true end
  Changed()
end

local function LiveCount(r)
  local n, now = 0, GetTime()
  for _, m in pairs(r.members) do
    if now - m.at < GONE_AFTER then n = n + 1 end
  end
  return n
end

-- for the popup: { code, name, state = "joining"|"on"|"fail"|"off", why, count, hide }
function Room.List()
  local out = {}
  local active = Active()
  for i, e in ipairs(Core.Rooms() or {}) do
    local r = rooms[e.code]
    local state = r and r.state or "off"
    if not active then state = "off" elseif state == "off" then state = "joining" end
    local why
    if state == "fail" then why = L[FAIL_TEXT[r.why] or "failUnknown"] end
    out[i] = { code = e.code, name = NameOf(e), state = state, why = why, hide = e.hide,
      count = (state == "on" and 1 or 0) + ((r and active) and LiveCount(r) or 0) }
  end
  return out
end

-- people in a room, me first
function Room.Members(code)
  local e = Saved(code)
  if not e then return {} end
  local state = "ok"
  if e.hide or P.AppearOffline() then state = "hidden" elseif P.InInstance() then state = "instance" end
  local map = state == "ok" and P.Here() or nil
  local _, class = UnitClass("player")
  return { { me = true, name = P.Shown(), class = class, level = UnitLevel("player"), state = state,
    zone = map and P.ZoneName(map) or nil, map = map } }
end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------
local events = CreateFrame("Frame")
Room.events = events
events:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE")
events:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE_USER")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LOGOUT")

local function ByChannel(base)
  for _, x in pairs(rooms) do if x.chan == base then return x end end
end
Room.ByChannel = ByChannel

events:SetScript("OnEvent", function(_, event, ...)
  if Core.Blocked("rooms") then return end
  if event == "CHAT_MSG_CHANNEL_NOTICE" or event == "CHAT_MSG_CHANNEL_NOTICE_USER" then
    local kind = ...
    local base = select(9, ...)
    if type(base) ~= "string" then return end
    base = base:upper()
    if kind == "YOU_LEFT" and leaving[base] then leaving[base] = nil return end
    local r = ByChannel(base)
    if not r or r.state == "off" then return end
    if kind == "WRONG_PASSWORD" then
      if r.state == "joining" then Fail(r, "password") end
    elseif type(kind) == "string" and kind:find("BANNED") then
      Fail(r, "banned")
    elseif kind == "YOU_LEFT" then
      if r.state == "on" then r.state, r.tries, r.triedAt = "joining", 0, GetTime() Changed() end
    elseif (kind == "YOU_JOINED" or kind == "YOU_CHANGED") and r.state == "joining" and ChannelNum(r) > 0 then
      Connected(r)
    end
  elseif event == "PLAYER_ENTERING_WORLD" then
    if not entered then
      entered = true
      if Active() then Schedule(JOIN_DELAY) end
    end
  elseif event == "PLAYER_LOGOUT" then
    for _, r in pairs(rooms) do
      if ChannelNum(r) > 0 and LeaveChannelByName then
        leaving[r.chan] = true
        pcall(LeaveChannelByName, r.chan)
      end
    end
  end
end)

Core.OnLogin(function()
  if Core.Blocked("rooms") then return end
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
  end
end)

-- ---------------------------------------------------------------------------
-- Clock: joining, retrying, hello
-- ---------------------------------------------------------------------------
local reported = false
local function Report(err)
  if reported then return end
  reported = true
  if geterrorhandler then geterrorhandler()(err) else error(err, 0) end
end

local function Step(now)
  for _, r in pairs(rooms) do
    if r.joinAt and now >= r.joinAt then Start(r) end
    if r.state == "joining" then
      if ChannelNum(r) > 0 then
        Connected(r)
      elseif now - r.triedAt > JOIN_WAIT then
        if r.tries < JOIN_TRIES then TryJoin(r)
        else Fail(r, ChannelCount() >= MAX_CHANNELS and "full" or nil) end
      end
    end
    if r.helloWanted and r.state == "on" and now >= (r.retryAt or 0) then
      if Send(r, "RH") then r.helloWanted, r.helloAt = nil, now end
    end
  end
end
Room.Step = Step

local clock = CreateFrame("Frame")
Room.clock = clock
clock:SetScript("OnUpdate", function(_, elapsed)
  RC.Stir(elapsed or 0)
  if not Active() then return end
  local ok, err = pcall(Step, GetTime())
  if not ok then Report(err) end
end)
