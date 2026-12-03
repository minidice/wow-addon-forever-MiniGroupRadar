-- World map pins: group members and guild members sharing their location, one dot per person, drawn
-- on Blizzard's WorldMapFrame (which Leatrix Maps keeps) through a map data provider.
-- The pin template (Pins.xml) uses MiniGroupRadarPinMixin, so this file loads before it.
local _, ns = ...
local Core, L, Player = ns.Core, ns.L, ns.Player

local Pins = {}
ns.Pins = Pins

local TEMPLATE = "MiniGroupRadarPinTemplate"
local REFRESH = 2   -- seconds between redraws while the map is open (people move)
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"   -- a built-in white disc
local SQUARE = "Interface\\Buttons\\WHITE8X8"                       -- turned 45 degrees: a diamond
local STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"    -- the game's raid-marker star
local DARK = { 0.11, 0.086, 0.063, 0.92 }    -- outline and the line between ring and dot
local BRONZE = { 0.66, 0.57, 0.40 }          -- every ring: group and guild differ by shape, not colour
local TIP = { group = { 0.33, 0.66, 0.76 }, guild = { 0.44, 0.7, 0.44 } }   -- tooltip text only

-- How group and guild differ on the map (/mgr style 1-4, a sample to choose from):
-- 1 group circle / guild diamond, 2 group ringed / guild dot only, 3 group large / guild small, 4 star on group.
-- Sizes are diameters in map pixels.
local function Look(style, kind)
  local look = { shape = "circle", ring = true, scale = 1, star = false }
  if kind == "guild" then
    if style == 1 then look.shape = "diamond"
    elseif style == 2 then look.ring = false
    elseif style == 3 then look.scale = 0.7 end
  elseif style == 4 then
    look.star = true
  end
  return look
end
Pins.Look = Look
local SOURCE = {
  UnrealWorld = "srcUnrealWorld", OpenMapLoc = "srcOpenMapLoc", MapUtils = "srcMapUtils", GMD1 = "srcGMD1",
  GuildMapEx1 = "srcGuildMapEx1", GQHMAP = "srcGQHMAP", GCF1 = "srcGCF1", Kinship = "srcKinship",
}

-- x, y of a position (map, x, y) on the viewed map, or nil when it isn't on it.
-- Nothing on the world (Azeroth) or cosmic maps.
function Pins.Place(map, x, y, view)
  if type(map) ~= "number" or type(view) ~= "number" or type(x) ~= "number" or type(y) ~= "number" then return nil end
  local okI, info = pcall(C_Map.GetMapInfo, view)
  local kind = okI and type(info) == "table" and info.mapType or nil
  local T = Enum and Enum.UIMapType
  if T and (kind == T.World or kind == T.Cosmic) then return nil end
  if map == view then return x, y end
  if not (C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return nil end
  local ok, continent, world = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
  if not ok or continent == nil or not world then return nil end
  -- world positions only mean the same place on the same continent
  local okV, viewContinent = pcall(C_Map.GetWorldPosFromMapPos, view, CreateVector2D(0.5, 0.5))
  if not okV or viewContinent ~= continent then return nil end
  local ok2, _, pos = pcall(C_Map.GetMapPosFromWorldPos, continent, world, view)
  if not ok2 or not pos then return nil end
  local px, py = pos:GetXY()
  if type(px) ~= "number" or type(py) ~= "number" or px ~= px or py ~= py
    or px < 0 or px > 1 or py < 0 or py > 1 then return nil end
  return px, py
end

-- party and raid members (the game draws them already), as name keys. Unit names come as
-- (name, surname); a lone name also matches when the unit has no surname.
local function MyGroupKeys()
  local keys = {}
  local raid = IsInRaid and IsInRaid()
  for i = 1, raid and 40 or 4 do
    local ok, n, s = pcall(UnitName, (raid and "raid" or "party") .. i)
    if ok and type(n) == "string" and n ~= "" then
      if type(s) == "string" and s ~= "" then keys[Player.NameKey(n .. " " .. s)] = true
      else keys[Player.NameKey(n)] = true end
    end
  end
  return keys
end

-- Everyone to draw, one entry per name: group members (every connected group), then guild members.
-- { name, me, class, level, zone, map, x, y, kind = "group"|"guild", groups = { room names }, src }
function Pins.People()
  local out, byName = {}, {}
  local test = ns.Guild and ns.Guild.test
  local mine = MyGroupKeys()
  local function Add(m, kind, room, src)
    if type(m) ~= "table" or type(m.name) ~= "string" then return end
    if m.me and not test then return end
    if type(m.map) ~= "number" or type(m.x) ~= "number" or type(m.y) ~= "number" then return end
    local key = Player.NameKey(m.name)
    if not m.me and mine[key] then return end
    local p = byName[key]
    if not p then
      p = { name = m.name, me = m.me, map = m.map, x = m.x, y = m.y, zone = m.zone, kind = kind }
      byName[key] = p
      out[#out + 1] = p
    end
    p.class, p.level = p.class or m.class, p.level or m.level
    if room then
      p.groups = p.groups or {}
      p.groups[#p.groups + 1] = room
    end
    if src then p.src = src end
  end
  local R = ns.Room
  if R and R.List and R.Members and not Core.Blocked("rooms") then
    for _, r in ipairs(R.List() or {}) do
      if r.state == "on" then
        for _, m in ipairs(R.Members(r.code) or {}) do Add(m, "group", r.name) end
      end
    end
  end
  -- /mgr test: one made-up group member near me (shown here only, never sent)
  if test and not Core.Blocked("rooms") then
    local map, x, y = Player.Here()
    if map then
      local function Around(v, d) return math.min(0.99, math.max(0.01, v + d)) end
      Add({ name = L.testGroupie, class = "PALADIN", level = 20, zone = Player.ZoneName(map),
        map = map, x = Around(x, -0.04), y = Around(y, -0.03) }, "group", L.testGroupName)
    end
  end
  if ns.Guild then
    for _, m in ipairs(ns.Guild.Members()) do Add(m, "guild", nil, m.src) end
  end
  return out
end

-- People placed on the viewed map: { data = person, x, y }
function Pins.ForMap(view)
  local out = {}
  for _, p in ipairs(Pins.People()) do
    local x, y = Pins.Place(p.map, p.x, p.y, view)
    if x then out[#out + 1] = { data = p, x = x, y = y } end
  end
  return out
end

-- ---------------------------------------------------------------------------
-- The pin
-- ---------------------------------------------------------------------------
MiniGroupRadarPinMixin = CreateFromMixins(MapCanvasPinMixin)
local Pin = MiniGroupRadarPinMixin

-- one tinted, sized and placed layer of the dot
local function Layer(self, layer, sub)
  local t = self:CreateTexture(nil, layer, nil, sub)
  t:SetTexture(CIRCLE)
  return t
end

local function Place(t, size, x, y)
  t:SetSize(size, size)
  t:ClearAllPoints()
  t:SetPoint("CENTER", t:GetParent(), "CENTER", x or 0, y or 0)
end

-- a vertical colour gradient: clients take colour objects or the bare numbers; failing both, one colour
local function Gradient(t, top, bottom)
  local ok = CreateColor and pcall(t.SetGradient, t, "VERTICAL",
    CreateColor(bottom[1], bottom[2], bottom[3], 1), CreateColor(top[1], top[2], top[3], 1))
  if not ok then ok = pcall(t.SetGradient, t, "VERTICAL", bottom[1], bottom[2], bottom[3], top[1], top[2], top[3]) end
  if not ok then t:SetVertexColor((top[1] + bottom[1]) / 2, (top[2] + bottom[2]) / 2, (top[3] + bottom[3]) / 2, 1) end
end

function Pin:OnLoad()
  self:UseFrameLevelType("PIN_FRAME_LEVEL_AREA_POI")
  self:SetScalingLimits(1, 1.0, 1.2)
  self:SetSize(22, 22)
  -- back to front: shadow, dark outline, ring, dark line, the class dot (shaded round), its shine, star
  self.shadow = Layer(self, "BACKGROUND")
  self.outline = Layer(self, "BORDER", 0)
  self.ring = Layer(self, "BORDER", 1)
  self.sep = Layer(self, "BORDER", 2)
  self.dot = Layer(self, "ARTWORK", 0)
  self.shine = Layer(self, "ARTWORK", 1)
  self.star = self:CreateTexture(nil, "OVERLAY")
  self.star:SetTexture(STAR)
  -- (the map hooks OnEnter/OnLeave to OnMouseEnter/OnMouseLeave itself, and refuses pins that set them)
  if self.EnableMouseMotion then self:EnableMouseMotion(true) else self:EnableMouse(true) end
end

function Pin:OnMouseEnter() self:ShowTip() end
function Pin:OnMouseLeave() GameTooltip:Hide() end

-- (the map asks pins to let the middle button through; that call is protected in combat, and a dot
-- doesn't need it: the same no-op other world map pin libraries use)
function Pin:SetPassThroughButtons() end

function Pin:Paint(data)
  local look = Look(Core.Get("dotStyle"), data.kind)
  local s = look.scale
  local diamond = look.shape == "diamond"
  local outer = look.ring and 22 or 14   -- with no ring the outline hugs the dot
  self:SetSize(22 * s, 22 * s)
  -- frame: a disc, or a square turned 45 degrees (the same reach: 28 corner to corner)
  for _, t in ipairs({ self.shadow, self.outline, self.ring, self.sep }) do
    t:SetTexture(diamond and SQUARE or CIRCLE)
    t:SetRotation(diamond and math.pi / 4 or 0)
  end
  local k = diamond and 0.9 or 1
  Place(self.shadow, (outer + 1) * k * s, 1.5 * s, -2 * s)
  self.shadow:SetVertexColor(0, 0, 0, 0.43)
  Place(self.outline, outer * k * s)
  self.outline:SetVertexColor(DARK[1], DARK[2], DARK[3], DARK[4])
  Place(self.ring, 20 * k * s)
  self.ring:SetVertexColor(BRONZE[1], BRONZE[2], BRONZE[3], 1)
  Place(self.sep, 14 * k * s)
  self.sep:SetVertexColor(DARK[1], DARK[2], DARK[3], DARK[4])
  self.ring:SetShown(look.ring)
  self.sep:SetShown(look.ring)
  -- the class dot: the game's class colour, lit from the top-left like the shadow says
  local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[data.class or ""]
  local r, g, b = 0.8, 0.8, 0.8
  if c then r, g, b = c.r, c.g, c.b end
  Place(self.dot, 12 * s)
  Gradient(self.dot, { math.min(1, r * 1.2), math.min(1, g * 1.2), math.min(1, b * 1.2) }, { r * 0.72, g * 0.72, b * 0.72 })
  self.shine:SetSize(4.4 * s, 3.2 * s)
  self.shine:ClearAllPoints()
  self.shine:SetPoint("CENTER", self, "CENTER", -1.6 * s, 2.8 * s)
  self.shine:SetVertexColor(1, 1, 1, 0.35)
  Place(self.star, 10, 8, 8)
  self.star:SetShown(look.star)
end

function Pin:OnAcquired(data, x, y)
  self.data = data
  self:SetPosition(x, y)
  self:Paint(data)
  self:Show()
end

function Pin:OnReleased()
  self.data = nil
end

function Pin:ShowTip()
  local d = self.data
  if not d then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[d.class or ""]
  GameTooltip:AddLine(d.me and (d.name .. " " .. L.you) or d.name, c and c.r or 1, c and c.g or 1, c and c.b or 1)
  local className = d.class and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[d.class] or d.class)
  local level = type(d.level) == "number" and d.level > 0 and d.level or nil   -- 0: not known
  if level and className then
    GameTooltip:AddLine(L.pinLevel:format(level, className), 1, 1, 1)
  elseif className then
    GameTooltip:AddLine(className, 1, 1, 1)
  end
  if d.zone then GameTooltip:AddLine(d.zone, 0.8, 0.8, 0.8) end
  if d.groups then GameTooltip:AddLine(L.pinGroups:format(table.concat(d.groups, ", ")), TIP.group[1], TIP.group[2], TIP.group[3]) end
  if d.src then
    GameTooltip:AddLine(L.pinGuild:format(L[SOURCE[d.src] or ""] or d.src), TIP.guild[1], TIP.guild[2], TIP.guild[3])
  end
  GameTooltip:Show()
end

-- ---------------------------------------------------------------------------
-- The map's data provider
-- ---------------------------------------------------------------------------
local provider = CreateFromMixins(MapCanvasDataProviderMixin)
Pins.provider = provider

function provider:RemoveAllData()
  local map = self:GetMap()
  if map then map:RemoveAllPinsByTemplate(TEMPLATE) end
end

function provider:RefreshAllData()
  self:RemoveAllData()
  local map = self:GetMap()
  if not map then return end
  for _, p in ipairs(Pins.ForMap(map:GetMapID())) do map:AcquirePin(TEMPLATE, p.data, p.x, p.y) end
end

function provider:OnMapChanged()
  self:RefreshAllData()
end

local reported = false
local function Refresh()
  local ok, err = pcall(provider.RefreshAllData, provider)
  if not ok and not reported then
    reported = true
    if geterrorhandler then geterrorhandler()(err) end
  end
end

local attached = false
local function Attach()
  if attached or not (WorldMapFrame and WorldMapFrame.AddDataProvider) then return end
  attached = true
  WorldMapFrame:AddDataProvider(provider)
end
Core.OnLogin(Attach)
Core.On("dotStyle", function() if attached and WorldMapFrame:IsShown() then Refresh() end end)

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")   -- (should the world map load after us)
events:SetScript("OnEvent", function(_, _, name)
  if name == "Blizzard_WorldMap" then Attach() end
end)

local wait = 0
local clock = CreateFrame("Frame")
Pins.clock = clock
clock:SetScript("OnUpdate", function(_, elapsed)
  wait = wait - (elapsed or 0)
  if wait > 0 then return end
  wait = REFRESH
  if not (attached and WorldMapFrame:IsShown()) then return end
  -- not while a dot's tooltip is up: redrawing would pull the dot out from under the mouse
  local owner = GameTooltip:IsShown() and GameTooltip:GetOwner()
  if owner and owner.pinTemplate == TEMPLATE then return end
  Refresh()
end)
