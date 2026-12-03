-- Minimap button: left click opens/closes the popup, drag moves it around the minimap edge.
-- Hand-made like MiniSaveRest's (no LibDBIcon); always shown.
local _, ns = ...
local Core, L = ns.Core, ns.L

local MB = {}
ns.MinimapButton = MB

local ICON = "Interface\\Icons\\INV_Misc_Spyglass_03"
local button

function MB.Place()
  if not button then return end
  local angle = math.rad(Core.Get("minimapAngle") or Core.DEFAULTS.minimapAngle)
  local w = (Minimap:GetWidth() or 0) > 0 and Minimap:GetWidth() or 140
  local h = (Minimap:GetHeight() or 0) > 0 and Minimap:GetHeight() or w
  local rx, ry = w / 2 + 5, h / 2 + 5
  local x, y = math.cos(angle), math.sin(angle)
  local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
  if shape == "SQUARE" then
    -- square minimap: push out along the diagonal, then clamp to the edge
    local diag = math.sqrt(2)
    x = math.max(-1, math.min(1, x * diag))
    y = math.max(-1, math.min(1, y * diag))
  end
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", x * rx, y * ry)
end

local function ShowTooltip(self)
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:AddLine(L.title, 1, 0.82, 0)
  local why = Core.Blocked("guildShare")
  if why then
    GameTooltip:AddLine(L.blocked:format(why), 0.6, 0.6, 0.6)
  elseif Core.Get("guildShare") then
    GameTooltip:AddLine(L.tipShareOn, 0.4, 1, 0.4)
  else
    GameTooltip:AddLine(L.tipShareOff, 1, 0.5, 0.5)
  end
  local Room = ns.Room
  if Room and Room.List and not Core.Blocked("rooms") then
    GameTooltip:AddLine(L.tipRooms:format(#Room.List(), Room.MAX or 5), 1, 1, 1)
  end
  GameTooltip:AddLine(L.tipHint, 0.6, 0.8, 1)
  GameTooltip:Show()
end

local function Create()
  if button or not Minimap then return end
  local b = CreateFrame("Button", "MiniGroupRadarMinimapButton", Minimap)
  button = b
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  -- same layout as LibDBIcon's classic button
  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  bg:SetSize(20, 20)
  bg:SetPoint("TOPLEFT", 7, -5)
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetTexture(ICON)
  icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
  icon:SetSize(17, 17)
  icon:SetPoint("TOPLEFT", 7, -6)
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")

  b:SetScript("OnDragStart", function(self)
    self.dragging = true
    GameTooltip:Hide()
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local px, py = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      Core.Set("minimapAngle", math.deg(math.atan2(py / scale - my, px / scale - mx)))
      MB.Place()
    end)
  end)
  b:SetScript("OnDragStop", function(self)
    local update = self:GetScript("OnUpdate")
    if update then update(self) end
    self:SetScript("OnUpdate", nil)
    self.dragging = false
    self.dragEnd = GetTime()
  end)
  b:SetScript("OnClick", function(self)
    if self.dragging or (self.dragEnd and GetTime() - self.dragEnd < 0.3) then return end
    if ns.UI then ns.UI.Toggle() end
  end)
  b:SetScript("OnEnter", function(self)
    if not self.dragging then ShowTooltip(self) end
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  MB.Place()
end

Core.OnLogin(Create)
