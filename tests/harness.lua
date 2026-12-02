-- Stubbed WoW Forever API for MiniGuildRadar tests. Run through tests/run_tests.py (Lua 5.1 via lupa).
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
H.ALL = { "Locale.lua", "Core.lua", "Minimap.lua", "UI.lua" }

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
  SetScript = function(self, name, fn) self._scripts[name] = fn end,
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
  GetStringHeight = function(self) return self._text and self._text ~= "" and 12 or 0 end,
  SetTextColor = function(self, r, g, b, a) self._color = { r, g, b, a } end,
  GetTextColor = function(self) local c = self._color or { 1, 1, 1, 1 } return c[1], c[2], c[3], c[4] end,
  SetVertexColor = function(self, r, g, b, a) self._vertex = { r, g, b, a } end,
  SetTexture = function(self, t) self._texture = t end,
  GetTexture = function(self) return self._texture end,
  SetColorTexture = function(self, r, g, b, a) self._texture = "color" end,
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
function InCombatLockdown() return H.state.inCombat end
function GetTime() return 1000 end
C_AddOns = { IsAddOnLoaded = function(name) return H.loaded[name] == true end }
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
function H.Load(files, ns)
  for i = #eventFrames, 1, -1 do eventFrames[i] = nil end
  H.after, H.printed = {}, {}
  UISpecialFrames, SlashCmdList = {}, {}
  for k in pairs(_G) do
    if type(k) == "string" and (k:match("^MiniGuildRadar") and k ~= "MiniGuildRadarCharDB" or k:match("^SLASH_")) then
      _G[k] = nil
    end
  end
  ns = ns or {}
  for _, file in ipairs(files) do
    local chunk = assert(loadfile("MiniGuildRadar/" .. file))
    chunk("MiniGuildRadar", ns)
  end
  H.Fire("ADDON_LOADED", "MiniGuildRadar")
  H.Fire("PLAYER_LOGIN")
  return ns
end
