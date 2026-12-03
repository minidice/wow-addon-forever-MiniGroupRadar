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
local TICK = 2
local SEND_EVERY = 10
local STILL_EVERY = 60
local MOVED = 0.002
local GONE_AFTER = 150
local FORGET_AFTER = 600
local SETTLE = 10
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

-- my status in each group, per character: "online" (default, not stored) | "hide" | "off".
-- "All groups offline" (roomJoin off) leaves these alone, so turning it back on restores them.
local function States()
  local t = Core.Get("roomState")
  if type(t) ~= "table" and Core.db then
    t = {}
    Core.db.roomState = t
  end
  return t or {}
end
local function Mine(code)
  local s = States()[code]
  return (s == "hide" or s == "off") and s or "online"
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
  leaving[r.chan] = nil   -- (re)joining: a YOU_LEFT from now on is news, not our own leave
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
    if r.state ~= "on" and r.state ~= "joining" and Mine(e.code) ~= "off" then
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
    States()[code] = nil   -- entering the code again: back online in that group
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
    -- flag only a channel we are in: no YOU_LEFT would ever clear the flag otherwise
    if ChannelNum(r) > 0 then leaving[r.chan] = true end
    if LeaveChannelByName then pcall(LeaveChannelByName, r.chan) end
    rooms[code] = nil
  end
  local list = Core.Rooms() or {}
  for i = #list, 1, -1 do if list[i].code == code then table.remove(list, i) end end
  States()[code] = nil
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

-- my status in one group, this character only: "online" | "hide" | "off"
function Room.State(code)
  return Mine(code)
end

function Room.SetState(code, s)
  if not Saved(code) then return end
  if s ~= "hide" and s ~= "off" then s = nil end
  local before = Mine(code)
  States()[code] = s
  local r = rooms[code]
  if s == "off" then
    if r then Quit(r) end            -- out of this group's channel only
  elseif before == "off" then
    if Active() then Start(RT(code)) end
  elseif r then
    r.sendNow = true                 -- hide / show at once
  end
  Changed()
end

local function Live(m, now)
  return now - m.at < GONE_AFTER
end

local function LiveCount(r)
  local n, now = 0, GetTime()
  for _, m in pairs(r.members) do
    if Live(m, now) then n = n + 1 end
  end
  return n
end

-- for the popup: { code, name, state = "joining"|"on"|"fail"|"off", why, count, mine, hide }
function Room.List()
  local out = {}
  local active = Active()
  for i, e in ipairs(Core.Rooms() or {}) do
    local r = rooms[e.code]
    local mine = Mine(e.code)
    local state = r and r.state or "off"
    if not active or mine == "off" then state = "off" elseif state == "off" then state = "joining" end
    local why
    if state == "fail" then why = L[FAIL_TEXT[r.why] or "failUnknown"] end
    out[i] = { code = e.code, name = NameOf(e), state = state, why = why, mine = mine, hide = mine == "hide" or nil,
      count = (state == "on" and 1 or 0) + ((r and state ~= "off") and LiveCount(r) or 0) }
  end
  return out
end

-- ---------------------------------------------------------------------------
-- My position out
-- ---------------------------------------------------------------------------
-- "h" hidden, "i" in an instance, "u" no place, or "map", map, x, y
local function MyState(e)
  if (e and Mine(e.code) == "hide") or P.AppearOffline() then return "h" end
  if P.InInstance() then return "i" end
  local m, x, y = P.Here()
  if not m then return "u" end
  return "map", m, x, y
end

local function MyClassLevel()
  local _, class = UnitClass("player")
  class = type(class) == "string" and class or ""
  return class, tonumber(UnitLevel("player")) or 0
end

-- every 10 s while moving, every 60 s standing still or unchanged, at once when asked (sendNow)
local function Tick(r)
  if r.state ~= "on" then return end
  if r.retryAt and GetTime() < r.retryAt then return end
  local kind, m, x, y = MyState(Saved(r.code))
  local now, last = GetTime(), r.last
  if kind == "map" then
    local moved = last.kind ~= "map" or m ~= last.map or math.abs(x - last.x) > MOVED or math.abs(y - last.y) > MOVED
    if not r.sendNow and last.kind == "map" and now - last.at < (moved and SEND_EVERY or STILL_EVERY) then return end
  elseif not r.sendNow and last.kind == kind and now - last.at < STILL_EVERY then
    return
  end
  local class, level = MyClassLevel()
  local text
  if kind == "map" then
    text = ("R1\t%d\t%.4f\t%.4f\t%s\t%d"):format(m, x, y, class, level)
  else
    text = ("R0\t%s\t%d\t%s"):format(class, level, kind)
  end
  if Send(r, text) then
    last.kind, last.map, last.x, last.y, last.at = kind, m, x, y, now
    r.sendNow = false
  end
end

-- ---------------------------------------------------------------------------
-- Messages in
-- ---------------------------------------------------------------------------
local function Member(r, full, class, level)
  local m = r.members[full]
  if not m then
    m = { full = full, short = Ambiguate and Ambiguate(full, "none") or full:match("^[^-]+") }
    r.members[full] = m
  end
  if type(class) == "string" and class ~= "" then m.class = class end
  m.level = tonumber(level) or m.level or 0
  return m
end

local function Announce(m, r)
  if not (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage) then return end
  local e = Saved(r.code)
  DEFAULT_CHAT_FRAME:AddMessage("|cffffd100MiniGroupRadar|r: "
    .. L.roomJoinedChat:format(m.short or m.full, e and NameOf(e) or ""), 0.5, 0.83, 1)
end

local function RoomOf(localID, name, target)
  for _, r in pairs(rooms) do
    if r.state == "on" then
      local num = ChannelNum(r)
      if (num > 0 and tonumber(localID) == num) or (type(name) == "string" and name:upper() == r.chan)
        or (type(target) == "string" and target:upper() == r.chan) then
        return r
      end
    end
  end
end

local function ReplySoon(r)
  r.replyAt = r.replyAt or (GetTime() + 0.6 + math.random() * 1.6)
end

local function Heard(prefix, text, channel, sender, target, _, localID, name)
  if prefix ~= PREFIX or channel ~= "CHANNEL" or type(text) ~= "string" or #text > 255 then return end
  if issecretvalue and (issecretvalue(text) or issecretvalue(sender)) then return end
  local r = RoomOf(localID, name, target)
  if not r then return end
  local full = P.Full(sender)
  if not full or P.IsMe(full) then return end
  local word = text:sub(1, 2)
  if word == "RB" then
    if r.members[full] then r.members[full] = nil Changed() end
    return
  elseif word == "RH" then
    ReplySoon(r)
    return
  elseif word == "RN" then
    local at, nm = text:match("^RN\t(%d+)\t(.+)$")
    at, nm = tonumber(at), RC.CleanName(nm)
    local e = Saved(r.code)
    -- the server clock is shared: a time from the future would lock the name for good
    if e and at and nm and at > (e.nameAt or 0) and at <= GetServerTime() + 300 then
      e.name, e.nameAt = nm, at
      Changed()
    end
    return
  end
  local m = r.members[full]
  local fresh = not m or (GetTime() - m.at > GONE_AFTER)
  if word == "R1" then
    local mp, x, y, class, level = text:match("^R1\t(%d+)\t([%d%.]+)\t([%d%.]+)\t(%u*)\t(%d+)")
    mp, x, y = tonumber(mp), tonumber(x), tonumber(y)
    if not (mp and x and y) or x <= 0 or y <= 0 or x > 1 or y > 1 then return end
    m = Member(r, full, class, level)
    if mp > 0 and mp == math.floor(mp) then
      m.kind, m.map, m.x, m.y = "map", mp, x, y
    else
      m.kind, m.map, m.x, m.y = "unk", nil, nil, nil
    end
  elseif word == "R0" then
    local class, level, w = text:match("^R0\t(%u*)\t(%d+)\t(%a)")
    if not w then return end
    m = Member(r, full, class, level)
    m.kind = (w == "i" and "inst") or (w == "h" and "hid") or "unk"
    m.map, m.x, m.y = nil, nil, nil
  else
    return
  end
  m.at = GetTime()
  if fresh then
    ReplySoon(r)
    if r.helloAt and GetTime() - r.helloAt > SETTLE then Announce(m, r) end
  end
  Changed()
end
Room.Heard = Heard

-- ---------------------------------------------------------------------------
-- Members
-- ---------------------------------------------------------------------------
local STATE_OF = { map = "ok", unk = "ok", inst = "instance", hid = "hidden" }

-- people in a room, me first, then by name; members not heard from for 150 s are left out
-- { me, name, class, level, zone, state = "ok"|"instance"|"hidden", map, x, y, at }
function Room.Members(code)
  local e = Saved(code)
  if not e then return {} end
  local kind, map, x, y = MyState(e)
  local class, level = MyClassLevel()
  local out = { { me = true, name = P.Shown(), class = class, level = level,
    state = (kind == "h" and "hidden") or (kind == "i" and "instance") or "ok",
    zone = map and P.ZoneName(map) or nil, map = map, x = x, y = y, at = GetTime() } }
  local r = rooms[e.code]
  if not r or not Active() or Mine(e.code) == "off" then return out end
  local now, others = GetTime(), {}
  for _, m in pairs(r.members) do
    if Live(m, now) then
      others[#others + 1] = { name = m.short or m.full, class = m.class, level = m.level,
        state = STATE_OF[m.kind] or "ok", zone = m.map and P.ZoneName(m.map) or nil,
        map = m.map, x = m.x, y = m.y, at = m.at }
    end
  end
  table.sort(others, function(a, b) return a.name < b.name end)
  for _, o in ipairs(others) do out[#out + 1] = o end
  return out
end

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------
local events = CreateFrame("Frame")
Room.events = events
events:RegisterEvent("CHAT_MSG_ADDON")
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
  if event == "CHAT_MSG_ADDON" then
    if Active() then Heard(...) end
  elseif event == "CHAT_MSG_CHANNEL_NOTICE" or event == "CHAT_MSG_CHANNEL_NOTICE_USER" then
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
-- Chat: invites, room codes as links, the game's channel notices and password prompt
-- ---------------------------------------------------------------------------
local LINK = "addon:MiniGroupRadar:room:"
local LINK_COLOR = "|cff80d4ff"

local function OpenChat(text)
  if ChatFrameUtil and ChatFrameUtil.OpenChat then ChatFrameUtil.OpenChat(text)
  elseif ChatFrame_OpenChat then ChatFrame_OpenChat(text) end
end

function Room.Invite(code)
  OpenChat(L.roomInviteText:format(RC.Pretty(code)))
end

-- "UW-XXXX-XXXX-XXXX-XXXX" (dashes optional) with a good check character -> a clickable link
local function Linkify(msg)
  if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) or not msg:find("[Uu][Ww]") then return end
  local changed = false
  local out = msg:gsub("[Uu][Ww]%-?(%w%w%w%w)%-?(%w%w%w%w)%-?(%w%w%w%w)%-?(%w%w%w%w)", function(a, b, c, d)
    local code = RC.Parse(a .. b .. c .. d)
    if not code then return nil end
    changed = true
    return LINK_COLOR .. "|H" .. LINK .. code .. "|h[" .. L.roomLink:format(RC.Pretty(code)) .. "]|h|r"
  end)
  if changed then return out end
end
Room.Linkify = Linkify

local function OursChannel(name)
  if type(name) ~= "string" then return false end
  name = name:upper()
  for _, e in ipairs(Core.Rooms() or {}) do
    if type(e.code) == "string" and RC.Chan(e.code) == name then return true end
  end
  return false
end

local AddFilter = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
if AddFilter then
  local function Codes(_, _, msg, ...)
    if Core.Blocked("rooms") then return false end
    local new = Linkify(msg)
    if new then return false, new, ... end
    return false
  end
  for _, e in ipairs({ "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID",
    "CHAT_MSG_RAID_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_GUILD",
    "CHAT_MSG_OFFICER", "CHAT_MSG_CHANNEL", "CHAT_MSG_COMMUNITIES_CHANNEL" }) do
    pcall(AddFilter, e, Codes)
  end
  -- room channels are hidden plumbing: their join/leave/list notices stay out of chat
  local function Quiet(_, _, ...)
    if Core.Blocked("rooms") then return false end
    return RC.IsRoomChannel((select(9, ...))) and true or false
  end
  for _, e in ipairs({ "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER", "CHAT_MSG_CHANNEL_JOIN",
    "CHAT_MSG_CHANNEL_LEAVE", "CHAT_MSG_CHANNEL_LIST" }) do
    pcall(AddFilter, e, Quiet)
  end
  pcall(AddFilter, "CHAT_MSG_CHANNEL_NOTICE", function(_, _, kind, ...)
    if kind ~= "WRONG_PASSWORD" or Core.Blocked("rooms") then return false end
    return OursChannel((select(8, ...)))
  end)
end

-- we join with the password ourselves; the game's prompt for it would only confuse
if StaticPopup_Show and StaticPopup_Hide and hooksecurefunc then
  hooksecurefunc("StaticPopup_Show", function(which, arg1, _, data)
    if which ~= "CHAT_CHANNEL_PASSWORD" or Core.Blocked("rooms") then return end
    if OursChannel(data or arg1) then StaticPopup_Hide("CHAT_CHANNEL_PASSWORD", data) end
  end)
end

-- a clicked room link: the popup opens with the code filled in; the player presses Join
local function LinkClicked(link)
  if Core.Blocked("rooms") or type(link) ~= "string" or link:sub(1, #LINK) ~= LINK then return end
  local code = RC.Parse(link:sub(#LINK + 1))
  if code and ns.UI and ns.UI.OpenWithCode then ns.UI.OpenWithCode(code) end
end
if EventRegistry and EventRegistry.RegisterCallback then
  EventRegistry:RegisterCallback("SetItemRef", function(_, link) LinkClicked(link) end, Room)
elseif SetItemRef and hooksecurefunc then
  hooksecurefunc("SetItemRef", function(link) LinkClicked(link) end)
end

-- ---------------------------------------------------------------------------
-- Clock: joining, retrying, hello, replies, my position, forgetting members
-- ---------------------------------------------------------------------------
local reported = false
local function Report(err)
  if reported then return end
  reported = true
  if geterrorhandler then geterrorhandler()(err) else error(err, 0) end
end

local tickIn, sweepIn = 0, 5
local function Step(now, elapsed)
  tickIn = tickIn - elapsed
  local tick = tickIn <= 0
  if tick then tickIn = TICK end
  sweepIn = sweepIn - elapsed
  local sweep = sweepIn <= 0
  if sweep then sweepIn = 5 end
  local gone = false
  for _, r in pairs(rooms) do
    if r.joinAt and now >= r.joinAt then Start(r) end
    -- the channel went away without a notice we acted on: back to joining
    if tick and r.state == "on" and ChannelNum(r) <= 0 then
      r.state, r.tries, r.triedAt, r.helloWanted = "joining", 0, now, nil
      Changed()
    end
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
    if r.replyAt and now >= r.replyAt then
      r.replyAt = nil
      r.sendNow = true
      local e = Saved(r.code)
      if r.state == "on" and e and e.name and (e.nameAt or 0) > 0 then
        Send(r, ("RN\t%d\t%s"):format(e.nameAt, e.name))
      end
    end
    if tick or r.sendNow then Tick(r) end
    if sweep then
      for full, m in pairs(r.members) do
        if now - m.at > FORGET_AFTER then r.members[full] = nil gone = true
        elseif now - m.at > GONE_AFTER and not m.lost then m.lost = true gone = true end
        if now - m.at <= GONE_AFTER then m.lost = nil end
      end
    end
  end
  if gone then Changed() end
end

local clock = CreateFrame("Frame")
Room.clock = clock
clock:SetScript("OnUpdate", function(_, elapsed)
  elapsed = elapsed or 0
  RC.Stir(elapsed)
  if not Active() then return end
  local ok, err = pcall(Step, GetTime(), elapsed)
  if not ok then Report(err) end
end)
