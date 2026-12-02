-- The one small popup: rooms on top, a collapsible settings section with two check boxes below.
-- Opened from the minimap button or /mgr. No Interface Options panel.
local _, ns = ...
local Core, L = ns.Core, ns.L

local UI = {}
ns.UI = UI

local W, PAD = 240, 10
local DEFAULT_POS = { "CENTER", 0, 100 }
local BACKDROP = {
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 16,
  insets = { left = 4, right = 4, top = 4, bottom = 4 },
}
local PLUS = "|TInterface\\Buttons\\UI-PlusButton-Up:14:14|t "
local MINUS = "|TInterface\\Buttons\\UI-MinusButton-Up:14:14|t "

UI.expanded = false
UI.showNotice = false

local frame

local function Font(parent, template)
  return parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
end

local function ApplyPosition()
  local p = Core.Get("framePos") or DEFAULT_POS
  frame:ClearAllPoints()
  frame:SetPoint(p[1], UIParent, p[1], p[2], p[3])
end

-- ---------------------------------------------------------------------------
-- Settings section
-- ---------------------------------------------------------------------------
local function SyncCheck(cb)
  local why = Core.Blocked(cb.key)
  cb:SetChecked(Core.Get(cb.key) and true or false)
  if why then
    cb:Disable()
    cb.label:SetTextColor(0.5, 0.5, 0.5)
  else
    cb:Enable()
    cb.label:SetTextColor(1, 1, 1)
  end
end

local function BlockedReason()
  local a, b = Core.Blocked("guildShare"), Core.Blocked("guildShow")
  if a and b and a ~= b then return L.blocked:format(a) .. "\n" .. L.blocked:format(b) end
  local why = a or b
  return why and L.blocked:format(why) or nil
end

local function CheckBox(key, text)
  local cb = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
  cb:SetSize(24, 24)
  cb.key = key
  cb.label = Font(frame)
  cb.label:SetText(text)
  cb.label:SetJustifyH("LEFT")
  cb:SetScript("OnClick", function(self)
    if not Core.Set(self.key, self:GetChecked() and true or false) then
      SyncCheck(self)   -- refused (blocked): put the box back
    end
  end)
  return cb
end

-- ---------------------------------------------------------------------------
-- Layout: stack sections top to bottom and size the frame to fit
-- ---------------------------------------------------------------------------
local function Place(widget, x, y)
  widget:ClearAllPoints()
  widget:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
end

local function Layout()
  local y = -30   -- below the title

  -- first-login notice
  UI.notice:SetShown(UI.showNotice)
  if UI.showNotice then
    UI.notice:SetText(L.welcome)
    Place(UI.notice, PAD, y)
    y = y - UI.notice:GetStringHeight() - 8
  end

  -- settings
  UI.divider:ClearAllPoints()
  UI.divider:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, y - 4)
  UI.divider:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, y - 4)
  y = y - 10
  UI.settingsToggle:SetText((UI.expanded and MINUS or PLUS) .. L.settings)
  Place(UI.settingsToggle, PAD, y)
  y = y - 18

  local checks = { UI.shareCheck, UI.showCheck }
  for _, cb in ipairs(checks) do
    cb:SetShown(UI.expanded)
    cb.label:SetShown(UI.expanded)
  end
  local reason = UI.expanded and BlockedReason()
  UI.blockedText:SetShown(reason and true or false)
  if UI.expanded then
    for _, cb in ipairs(checks) do
      SyncCheck(cb)
      Place(cb, PAD - 4, y)
      cb.label:ClearAllPoints()
      cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 1)
      y = y - 24
    end
    if reason then
      UI.blockedText:SetText(reason)
      Place(UI.blockedText, PAD + 4, y - 2)
      y = y - UI.blockedText:GetStringHeight() - 4
    end
  end

  frame:SetHeight(-y + PAD)
end

-- ---------------------------------------------------------------------------
-- Frame
-- ---------------------------------------------------------------------------
local function Create()
  if frame then return end
  frame = CreateFrame("Frame", "MiniGuildRadarFrame", UIParent, "BackdropTemplate")
  UI.frame = frame
  frame:Hide()
  frame:SetWidth(W)
  frame:SetFrameStrata("DIALOG")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  if frame.SetBackdrop then
    frame:SetBackdrop(BACKDROP)
    frame:SetBackdropColor(0, 0, 0, 0.9)
  end
  frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, _, x, y = self:GetPoint()
    Core.Set("framePos", { point, x, y })
  end)
  tinsert(UISpecialFrames, "MiniGuildRadarFrame")

  local title = Font(frame, "GameFontNormal")
  title:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -10)
  title:SetText(L.title)
  local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 2, 2)
  close:SetScript("OnClick", function() UI.Close() end)

  UI.notice = Font(frame)
  UI.notice:SetTextColor(1, 0.82, 0)
  UI.notice:SetJustifyH("LEFT")
  UI.notice:SetWidth(W - 2 * PAD)
  UI.notice:SetWordWrap(true)

  UI.divider = frame:CreateTexture(nil, "ARTWORK")
  UI.divider:SetColorTexture(1, 1, 1, 0.15)
  UI.divider:SetHeight(1)

  local toggle = CreateFrame("Button", nil, frame)
  toggle:SetSize(W - 2 * PAD, 16)
  toggle:SetNormalFontObject(GameFontNormalSmall)
  toggle:SetHighlightFontObject(GameFontHighlightSmall)
  toggle:SetScript("OnClick", function()
    UI.expanded = not UI.expanded
    Layout()
  end)
  UI.settingsToggle = toggle
  toggle:SetText(PLUS .. L.settings)   -- the button's font string exists only after SetText
  local fs = toggle:GetFontString()
  if fs then
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", toggle, "LEFT", 0, 0)
  end

  UI.shareCheck = CheckBox("guildShare", L.optShare)
  UI.showCheck = CheckBox("guildShow", L.optShow)
  UI.blockedText = Font(frame, "GameFontDisableSmall")
  UI.blockedText:SetJustifyH("LEFT")
  UI.blockedText:SetWidth(W - 2 * PAD - 8)

  ApplyPosition()
  Layout()
end

-- opts: { expanded = bool, notice = bool }
function UI.Open(opts)
  Create()
  UI.expanded = (opts and opts.expanded) and true or false
  UI.showNotice = (opts and opts.notice) and true or false
  frame:Show()
  Layout()
end

function UI.Close()
  if frame then frame:Hide() end
end

function UI.Toggle()
  if frame and frame:IsShown() then UI.Close() else UI.Open() end
end

function UI.Refresh()
  if frame and frame:IsShown() then Layout() end
end

function UI.ResetPositions()
  Core.Set("framePos", nil)
  Core.Set("minimapAngle", Core.DEFAULTS.minimapAngle)
  if frame then ApplyPosition() end
  if ns.MinimapButton then ns.MinimapButton.Place() end
end

SLASH_MINIGUILDRADAR1 = "/mgr"
SlashCmdList.MINIGUILDRADAR = function(msg)
  msg = strtrim(msg or ""):lower()
  if msg == "reset" then
    UI.ResetPositions()
    print("|cffffd100MiniGuildRadar|r: " .. L.resetDone)
  else
    UI.Toggle()
  end
end

Core.OnLogin(Create)
