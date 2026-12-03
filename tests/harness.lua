-- Stubbed WoW Forever API for MiniGroupRadar tests. Run through tests/run_tests.py (Lua 5.1 via lupa).
-- Each *_test.lua does dofile("tests/harness.lua") and then H.Load(...).
local realPrint = print

H = {
  loaded = {},                                            -- addon name -> true when "enabled"
  state = { inGuild = false, inCombat = false, locale = "koKR" },
  after = {},                                             -- pending C_Timer.After callbacks
  printed = {},                                           -- addon print() output
  cursor = { 1800, 1100 },
  failures = 0,
  count = 0,
}
H.ALL = { "Locale.lua", "Core.lua", "RoomCode.lua", "Player.lua", "Room.lua", "Guild.lua", "Pins.lua", "Minimap.lua", "UI.lua" }
-- everything but the real Room.lua, for tests that seed a fake ns.Room
H.NO_ROOM = { "Locale.lua", "Core.lua", "RoomCode.lua", "Player.lua", "Guild.lua", "Pins.lua", "Minimap.lua", "UI.lua" }
H.now = 1000
H.serverTime = 1700000000
H.rand = 0.5
H.clocks = {}
H.channels = {}       -- channel name -> number (the game's GetChannelName)
H.channelCount = 0    -- how many chat channels the client has (GetChannelList)
H.sendResult = true
H.mapNames = {}

function H.check(name, cond)
  H.count = H.count + 1
  if not cond then
    H.failures = H.failures + 1
    realPrint("FAIL: " .. name)
  end
end

function H.done()
  realPrint(string.format("%d/%d passed", H.count - H.failures, H.count))
  return H.failures
end

-- ---------------------------------------------------------------------------
-- Widgets
-- ---------------------------------------------------------------------------
local eventFrames = {}   -- ordered: registration order, like the game

local function Text6(s)  -- 6 px per character (UTF-8 aware)
  local _, n = tostring(s or ""):gsub("[^\128-\191]", "")
  return n * 6
end

local methods = {
  SetScript = function(self, name, fn)
    self._scripts[name] = fn
    if name == "OnUpdate" and fn then
      for _, f in ipairs(H.clocks) do if f == self then return end end
      H.clocks[#H.clocks + 1] = self
    end
  end,
  GetScript = function(self, name) return self._scripts[name] end,
  HookScript = function(self, name, fn)
    local old = self._scripts[name]
    self._scripts[name] = function(...) if old then old(...) end fn(...) end
  end,
  RegisterEvent = function(self, e)
    self._events[e] = true
    for _, f in ipairs(eventFrames) do if f == self then return end end
    eventFrames[#eventFrames + 1] = self
  end,
  UnregisterEvent = function(self, e) self._events[e] = nil end,
  UnregisterAllEvents = function(self) self._events = {} end,
  IsEventRegistered = function(self, e) return self._events[e] == true end,
  Show = function(self)
    if not self._shown then
      self._shown = true
      if self._scripts.OnShow then self._scripts.OnShow(self) end
    end
  end,
  Hide = function(self)
    if self._shown then
      self._shown = false
      if self._scripts.OnHide then self._scripts.OnHide(self) end
    end
  end,
  SetShown = function(self, v) if v then self:Show() else self:Hide() end end,
  IsShown = function(self) return self._shown end,
  IsVisible = function(self)
    local f = self
    while f do
      if not f._shown then return false end
      f = f._parent
    end
    return true
  end,
  SetSize = function(self, w, h) self._w, self._h = w, h end,
  SetAlpha = function(self, a) self._alpha = a end,
  GetAlpha = function(self) return self._alpha or 1 end,
  SetWidth = function(self, w) self._w = w end,
  SetHeight = function(self, h) self._h = h end,
  GetWidth = function(self) return self._w or 0 end,
  GetHeight = function(self) return self._h or 0 end,
  GetSize = function(self) return self._w or 0, self._h or 0 end,
  SetPoint = function(self, ...)
    self._points = self._points or {}
    self._points[#self._points + 1] = { ... }
  end,
  ClearAllPoints = function(self) self._points = {} end,
  GetPoint = function(self, i)
    local p = self._points and self._points[i or 1]
    if p then return unpack(p) end
  end,
  GetNumPoints = function(self) return self._points and #self._points or 0 end,
  GetCenter = function(self) return self._cx or 500, self._cy or 300 end,
  GetEffectiveScale = function() return 1 end,
  GetScale = function() return 1 end,
  GetFrameLevel = function() return 1 end,
  GetParent = function(self) return self._parent end,
  GetName = function(self) return self._name end,
  GetObjectType = function(self) return self._kind end,
  SetText = function(self, t) self._text = t end,
  SetFormattedText = function(self, fmt, ...) self._text = fmt:format(...) end,
  GetText = function(self) return self._text end,
  GetStringWidth = function(self) return Text6(self._text) end,
  GetUnboundedStringWidth = function(self) return Text6(self._text) end,
  -- 12 px a line; a wrapping string with a width breaks into lines of that width
  GetStringHeight = function(self)
    if not self._text or self._text == "" then return 0 end
    if self._wrap and (self._w or 0) > 0 then return 12 * math.ceil(Text6(self._text) / self._w) end
    return 12
  end,
  SetWordWrap = function(self, v) self._wrap = v and true or false end,
  SetTextColor = function(self, r, g, b, a) self._color = { r, g, b, a } end,
  GetTextColor = function(self) local c = self._color or { 1, 1, 1, 1 } return c[1], c[2], c[3], c[4] end,
  SetVertexColor = function(self, r, g, b, a) self._vertex = { r, g, b, a } end,
  SetTexture = function(self, t) self._texture = t end,
  -- the colour-object form, or the six numbers (bottom, then top) of older clients
  SetGradient = function(self, o, a, b, ...)
    local x = { ... }
    if type(a) == "table" then self._gradient = { o, { a.r, a.g, a.b }, { b.r, b.g, b.b } }
    else self._gradient = { o, { a, b, x[1] }, { x[2], x[3], x[4] } } end
  end,
  SetRotation = function(self, r) self._rotation = r end,
  GetTexture = function(self) return self._texture end,
  SetColorTexture = function(self, r, g, b, a) self._texture = "color" end,
  SetDesaturated = function(self, v) self._desaturated = v and true or false end,
  IsDesaturated = function(self) return self._desaturated == true end,
  SetChecked = function(self, v) self._checked = v and true or false end,
  GetChecked = function(self) return self._checked == true end,
  Enable = function(self) self._enabled = true end,
  Disable = function(self) self._enabled = false end,
  SetEnabled = function(self, v) self._enabled = v and true or false end,
  IsEnabled = function(self) return self._enabled ~= false end,
  GetLeft = function(self) return self._left end,
  GetTop = function(self) return self._top end,
  SetUserPlaced = function(self, v) self._userPlaced = v end,
  -- like the client: StartMoving marks a named frame user-placed; the drop re-anchors it
  StartMoving = function(self) self._userPlaced = true end,
  StopMovingOrSizing = function(self)
    self._points = { { "BOTTOMLEFT", UIParent, "BOTTOMLEFT", self._left or 0, (self._top or 0) - (self._h or 0) } }
  end,
  SetClampedToScreen = function(self, v) self._clamped = v end,
  IsClampedToScreen = function(self) return self._clamped end,
  SetFocus = function(self) self._focus = true end,
  ClearFocus = function(self) self._focus = false end,
  HasFocus = function(self) return self._focus == true end,
  HighlightText = function(self) self._highlighted = true end,
  IsMouseOver = function() return false end,
  GetFontString = function(self)
    if not self._fs then self._fs = self:CreateFontString() end
    return self._fs
  end,
  CreateFontString = function(self, name)
    local f = H.NewObject("FontString", name, self)
    return f
  end,
  CreateTexture = function(self, name)
    return H.NewObject("Texture", name, self)
  end,
  CreateAnimationGroup = function(self) return H.NewObject("AnimationGroup", nil, self) end,
}

function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a } end

function H.NewObject(kind, name, parent)
  local o = { _kind = kind, _name = name, _parent = parent, _shown = true, _scripts = {}, _events = {} }
  return setmetatable(o, {
    __index = function(_, k)
      if methods[k] then return methods[k] end
      -- unknown widget methods (capitalised) are no-ops; plain fields are nil like in the game
      if type(k) == "string" and k:match("^%u") then return function() end end
      return nil
    end,
  })
end

function CreateFrame(frameType, name, parent, template)
  local f = H.NewObject(frameType, name, parent)
  f._template = template
  template = template or ""
  if template:find("CheckButtonTemplate") then
    f.Text = f:CreateFontString()
    f.text = f.Text
  end
  if name then _G[name] = f end
  return f
end

-- Click like the game: a disabled button ignores it; a check button flips before OnClick.
function H.Click(btn, button)
  if not btn:IsEnabled() then return end
  if btn._kind == "CheckButton" then btn._checked = not btn._checked end
  local fn = btn._scripts.OnClick
  if fn then fn(btn, button or "LeftButton") end
end

function H.Fire(event, ...)
  for _, f in ipairs(eventFrames) do
    if f._events[event] and f._scripts.OnEvent then f._scripts.OnEvent(f, event, ...) end
  end
end

-- Moves time forward, running every OnUpdate script in steps of at most 0.5 s.
function H.Advance(dt)
  while dt > 1e-9 do
    local d = math.min(0.5, dt)
    H.now = H.now + d
    dt = dt - d
    for _, f in ipairs(H.clocks) do
      local fn = f._scripts.OnUpdate
      if fn and f:IsShown() then fn(f, d) end
    end
  end
end

function H.RunTimers()
  local due = H.after
  H.after = {}
  for _, fn in ipairs(due) do fn() end
end

-- ---------------------------------------------------------------------------
-- Globals
-- ---------------------------------------------------------------------------
UIParent = H.NewObject("Frame", "UIParent")
UIParent._w, UIParent._h = 1920, 1080
Minimap = H.NewObject("Frame", "Minimap")
Minimap._w, Minimap._h = 140, 140
Minimap._cx, Minimap._cy = 1800, 950
GameTooltip = H.NewObject("GameTooltip", "GameTooltip")
GameTooltip.SetOwner = function(self, owner, anchor) self._owner, self._lines = owner, {} end
GameTooltip.GetOwner = function(self) return self._owner end
GameTooltip.AddLine = function(self, text) self._lines[#self._lines + 1] = text end
GameTooltip.AddDoubleLine = function(self, l, r) self._lines[#self._lines + 1] = l .. "=" .. r end
GameTooltip.SetText = function(self, text) self._lines = { text } end
GameTooltip._lines = {}
for _, n in ipairs({ "GameFontNormal", "GameFontNormalLarge", "GameFontHighlight", "GameFontHighlightSmall",
  "GameFontNormalSmall", "GameFontDisable", "GameFontDisableSmall", "GameFontRedSmall" }) do
  _G[n] = H.NewObject("Font", n)
end
RAID_CLASS_COLORS = {
  HUNTER = { r = 0.67, g = 0.83, b = 0.45, colorStr = "ffabd473" },
  MAGE = { r = 0.25, g = 0.78, b = 0.92, colorStr = "ff3fc7eb" },
  WARRIOR = { r = 0.78, g = 0.61, b = 0.43, colorStr = "ffc79c6e" },
}
NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
tinsert = table.insert
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function GetCursorPosition() return H.cursor[1], H.cursor[2] end
function GetLocale() return H.state.locale end
function IsInGuild() return H.state.inGuild end
-- guild roster: H.roster = { { name = "Name", class = "MAGE", level = 30, online = true }, ... }
H.roster, H.rosterAsked = {}, 0
function GetNumGuildMembers() return #H.roster, #H.roster end
function GetGuildRosterInfo(i)
  local r = H.roster[i]
  if not r then return nil end
  return r.name, "Member", 1, r.level or 1, r.class or "", "", "", "", r.online ~= false, 0, r.class
end
C_GuildInfo = { GuildRoster = function() H.rosterAsked = H.rosterAsked + 1 end }
function InCombatLockdown() return H.state.inCombat end
function GetTime() return H.now end
function GetServerTime() return H.serverTime end
time = function() return H.serverTime end
function debugprofilestop() return H.now * 1000 end
function GetFramerate() return 60 end
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
math.random = function(a, b)   -- deterministic: H.rand for floats, the low end for ranges
  if a == nil then return H.rand end
  if b == nil then return 1 end
  return a
end
C_AddOns = { IsAddOnLoaded = function(name) return H.loaded[name] == true end }

-- the player
-- the player is 추적자 의문; other units come from H.units[unit] = { name, surname }
function UnitName(unit)
  if unit and unit ~= "player" then
    local u = H.units and H.units[unit]
    if u then return u[1], u[2] end
    return nil
  end
  return "추적자", "의문"
end
function IsInRaid() return H.raid == true end
function GetNumGroupMembers() local n = 0 for _ in pairs(H.units or {}) do n = n + 1 end return n end
function UnitClass() return "사냥꾼", "HUNTER" end
function UnitLevel() return 20 end
function UnitGUID() return "Player-1-00000001" end
function UnitFactionGroup() return "Alliance", "Alliance" end
function RegionalUniqueNamesEnabled() return true end
function GetRealmName() return "" end
function Ambiguate(name) return (name:gsub("%-.*$", "")) end
function IsInInstance() return H.state.inInstance == true, H.state.inInstance and "party" or "none" end
C_Map = {
  GetBestMapForUnit = function() return H.state.map end,
  GetPlayerMapPosition = function()
    if H.state.x == nil then return nil end
    return { GetXY = function() return H.state.x, H.state.y end }
  end,
  GetMapInfo = function(id)
    local n = H.mapNames[id]
    if n then return { mapID = id, name = n, mapType = H.mapTypes[id] or 3 } end
  end,
  -- H.mapRects[id] = { continent, left, top, right, bottom } in world units
  GetWorldPosFromMapPos = function(id, pos)
    local r = H.mapRects[id]
    if not r then return nil end
    local x, y = pos:GetXY()
    return r[1], CreateVector2D(r[2] + x * (r[4] - r[2]), r[3] + y * (r[5] - r[3]))
  end,
  GetMapPosFromWorldPos = function(continent, pos, id)
    -- (like the real call with a map given: it does not check the map is on that continent)
    local r = H.mapRects[id]
    if not r then return nil end
    local wx, wy = pos:GetXY()
    return id, CreateVector2D((wx - r[2]) / (r[4] - r[2]), (wy - r[3]) / (r[5] - r[3]))
  end,
}
H.mapRects, H.mapTypes = {}, {}
Enum = Enum or {}
Enum.UIMapType = { Cosmic = 0, World = 1, Continent = 2, Zone = 3, Dungeon = 4, Micro = 5, Orphan = 6 }
function CreateVector2D(x, y) return { x = x, y = y, GetXY = function(v) return v.x, v.y end } end
function Mixin(obj, ...)
  for i = 1, select("#", ...) do
    for k, v in pairs((select(i, ...))) do obj[k] = v end
  end
  return obj
end
function CreateFromMixins(...) return Mixin({}, ...) end
LOCALIZED_CLASS_NAMES_MALE = { HUNTER = "사냥꾼", MAGE = "마법사", WARRIOR = "전사" }

-- The world map: a data provider gets OnAdded(map); AcquirePin makes a pin from the template's mixin
-- (the XML template is not loaded here) and calls OnLoad once and OnAcquired every time.
MapCanvasDataProviderMixin = {
  OnAdded = function(self, map) self.owningMap = map end,
  GetMap = function(self) return self.owningMap end,
  OnMapChanged = function(self) self:RefreshAllData() end,
  RefreshAllData = function() end,
  RemoveAllData = function() end,
}
MapCanvasPinMixin = {
  OnMouseEnter = function() end,
  OnMouseLeave = function() end,
  DisableInheritedMotionScriptsWarning = function() return false end,
  SetPosition = function(self, x, y) self._x, self._y = x, y end,
  GetPosition = function(self) return self._x, self._y end,
  UseFrameLevelType = function() end,
  SetScalingLimits = function() end,
}
local function NewWorldMap()
  local map = H.NewObject("Frame", "WorldMapFrame")
  map._shown = false
  map.providers, map.pins = {}, {}
  map.GetMapID = function() return H.viewMap end
  map.AddDataProvider = function(self, p) self.providers[#self.providers + 1] = p p:OnAdded(self) end
  -- like MapCanvasMixin: pins come from a pool (OnLoad once), a new pin must not have set its own
  -- OnEnter/OnLeave (the map asserts that) and gets OnMouseEnter/OnMouseLeave as those scripts
  map.free, map.made = {}, 0
  map.AcquirePin = function(self, template, ...)
    self.free[template] = self.free[template] or {}
    local pin = table.remove(self.free[template])
    if not pin then
      local mixin = _G[template:gsub("Template$", "Mixin")]
      pin = Mixin(CreateFrame("Frame", nil, self), mixin)
      if pin.OnLoad then pin:OnLoad() end
      self.made = self.made + 1
      if not pin:DisableInheritedMotionScriptsWarning() then
        assert(pin:GetScript("OnEnter") == nil, "pin set its own OnEnter")
        assert(pin:GetScript("OnLeave") == nil, "pin set its own OnLeave")
      end
      pin:SetScript("OnEnter", pin.OnMouseEnter)
      pin:SetScript("OnLeave", pin.OnMouseLeave)
    end
    pin.pinTemplate, pin.owningMap = template, self
    pin:Show()
    pin:OnAcquired(...)
    self.pins[#self.pins + 1] = pin
    return pin
  end
  map.RemoveAllPinsByTemplate = function(self, template)
    for i = #self.pins, 1, -1 do
      local pin = self.pins[i]
      if pin.pinTemplate == template then
        pin:Hide()
        if pin.OnReleased then pin:OnReleased() end
        table.remove(self.pins, i)
        self.free[template] = self.free[template] or {}
        table.insert(self.free[template], pin)
      end
    end
  end
  return map
end
H.NewWorldMap = NewWorldMap

-- addon messages and chat channels
C_ChatInfo = {
  RegisterAddonMessagePrefix = function(p) H.prefixes[p] = true return true end,
  SendAddonMessage = function(prefix, text, kind, target)
    if H.sendResult then H.sent[#H.sent + 1] = { prefix, text, kind, target } end
    return H.sendResult
  end,
}
function GetChannelName(name)
  local n = H.channels[name]
  if n then return n, name end
  return 0
end
function JoinPermanentChannel(name, pass) H.joined[#H.joined + 1] = { name, pass } end
-- H.asyncLeave: like the real client, the channel stays until the server confirms (the test drops it)
function LeaveChannelByName(name)
  H.left[#H.left + 1] = name
  if not H.asyncLeave then H.channels[name] = nil end
end
function GetChannelList()
  local t = {}
  for i = 1, H.channelCount do t[#t + 1] = i; t[#t + 1] = "C" .. i; t[#t + 1] = false end
  return unpack(t)
end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) H.chatLines[#H.chatLines + 1] = text end }

function hooksecurefunc(a, b, c)
  local tbl, name, fn = _G, a, b
  if type(a) == "table" then tbl, name, fn = a, b, c end
  local orig = tbl[name]
  tbl[name] = function(...)
    local r = { orig(...) }
    fn(...)
    return unpack(r)
  end
end

-- Chat hooks start fresh on every H.Load (a new load would otherwise stack hooks).
local function ResetChatStubs()
  H.sent, H.joined, H.left, H.chatLines, H.popups = {}, {}, {}, {}, {}
  H.filters, H.callbacks, H.prefixes, H.clocks = {}, {}, {}, {}
  H.chatOpened = nil
  ChatFrame_AddMessageEventFilter = function(event, fn)
    H.filters[event] = H.filters[event] or {}
    table.insert(H.filters[event], fn)
  end
  ChatFrame_OpenChat = function(text) H.chatOpened = text end
  EventRegistry = {
    RegisterCallback = function(_, name, fn)
      H.callbacks[name] = H.callbacks[name] or {}
      table.insert(H.callbacks[name], fn)
    end,
  }
  StaticPopup_Show = function(which, a1, a2, data) H.popups[#H.popups + 1] = { "show", which, a1, data } end
  StaticPopup_Hide = function(which, data) H.popups[#H.popups + 1] = { "hide", which, data } end
  SetItemRef = function() end
end
ResetChatStubs()
C_Timer = {
  After = function(_, fn) H.after[#H.after + 1] = fn end,
  NewTicker = function() return { Cancel = function() end } end,
}
print = function(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
  H.printed[#H.printed + 1] = table.concat(parts, " ")
end

-- ---------------------------------------------------------------------------
-- Loader
-- ---------------------------------------------------------------------------
-- Loads addon files fresh. H.loaded, H.state and MiniGuildRadarCharDB keep what the test set.
-- ns may be passed in to pre-seed modules (e.g. a fake ns.Room).
-- opts.noLogin: stop after ADDON_LOADED (the test fires PLAYER_LOGIN itself)
function H.Load(files, ns, opts)
  for i = #eventFrames, 1, -1 do eventFrames[i] = nil end
  H.after, H.printed = {}, {}
  ResetChatStubs()
  UISpecialFrames, SlashCmdList = {}, {}
  for k in pairs(_G) do
    if type(k) == "string" and (k:match("^MiniGroupRadar") and k ~= "MiniGuildRadarCharDB" and k ~= "MiniGuildRadarDB" or k:match("^SLASH_")) then
      _G[k] = nil
    end
  end
  ns = ns or {}
  WorldMapFrame = NewWorldMap()
  H.units, H.raid = {}, false
  for _, file in ipairs(files) do
    local chunk = assert(loadfile("MiniGroupRadar/" .. file))
    chunk("MiniGroupRadar", ns)
  end
  H.Fire("ADDON_LOADED", "MiniGroupRadar")
  if not (opts and opts.noLogin) then H.Fire("PLAYER_LOGIN") end
  return ns
end
