-- The one small popup: a group part (rooms, group settings) above a guild part (guild list, guild
-- settings); each part folds away by its header.
-- Opened from the minimap button or /mgr. No Interface Options panel.
local _, ns = ...
local Core, L = ns.Core, ns.L

local UI = {}
ns.UI = UI

local W, PAD = 240, 10
-- Anchored by its top edge so the title bar stays put while the height changes.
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

-- framePos = { "TOPLEFT", left, top } in UIParent coordinates (from GetLeft/GetTop after a drag).
local function ApplyPosition()
  local p = Core.Get("framePos")
  frame:ClearAllPoints()
  if p and p[2] and p[3] then
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[2], p[3])
  else
    frame:SetPoint("TOP", UIParent, "CENTER", 0, 200)
  end
end

-- ---------------------------------------------------------------------------
-- Settings section
-- ---------------------------------------------------------------------------
-- an inverted box shows the opposite of its setting ("group offline" = roomJoin off)
local function SyncCheck(cb)
  local why = Core.Blocked(cb.key)
  cb:SetChecked((Core.Get(cb.key) and true or false) ~= (cb.invert or false))
  if why then
    cb:Disable()
    cb.label:SetTextColor(0.5, 0.5, 0.5)
  else
    cb:Enable()
    cb.label:SetTextColor(1, 1, 1)
  end
end

-- under the guild settings: one line per addon that blocks them, each named once
-- (the group section shows its own reason in place of the rooms)
local function BlockedReason()
  local lines, seen = {}, {}
  for _, key in ipairs({ "guildShare", "guildShow" }) do
    local why = Core.Blocked(key)
    if why and not seen[why] then
      seen[why] = true
      lines[#lines + 1] = L.blocked:format(why)
    end
  end
  return #lines > 0 and table.concat(lines, "\n") or nil
end

local function CheckBox(key, text, invert)
  local cb = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
  cb:SetSize(24, 24)
  cb.key, cb.invert = key, invert
  cb.label = Font(frame)
  cb.label:SetText(text)
  cb.label:SetJustifyH("LEFT")
  cb.label:SetWidth(W - 2 * PAD - 24)   -- long labels wrap inside the window
  cb.label:SetWordWrap(true)
  cb:SetScript("OnClick", function(self)
    if not Core.Set(self.key, (self:GetChecked() and true or false) ~= (self.invert or false)) then
      SyncCheck(self)   -- refused (blocked): put the box back
    end
  end)
  -- a greyed box says which addon does the job instead (disabled buttons still get OnEnter)
  cb:SetScript("OnEnter", function(self)
    local why = Core.Blocked(self.key)
    if not why then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L.blocked:format(why), 1, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  cb:SetScript("OnLeave", function(self)
    if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
  end)
  return cb
end

-- ---------------------------------------------------------------------------
-- Layout: stack sections top to bottom and size the frame to fit
-- ---------------------------------------------------------------------------
local function Place(widget, x, y, parent)
  widget:ClearAllPoints()
  widget:SetPoint("TOPLEFT", parent or frame, "TOPLEFT", x, y)
end

local Layout

-- the chosen map dot size in gold, the others grey
local SIZES = { { 0.8, "dotSmall" }, { 1, "dotNormal" }, { 1.25, "dotLarge" } }
local function SyncSizes()
  local now = ns.Pins and ns.Pins.Scale and ns.Pins.Scale() or Core.Get("dotScale")
  for _, b in ipairs(UI.sizeButtons or {}) do
    if b.value == now then b.label:SetTextColor(1, 0.82, 0) else b.label:SetTextColor(0.6, 0.6, 0.6) end
  end
end

-- ---------------------------------------------------------------------------
-- Room section. Talks to rooms only through ns.Room (Room.lua, a later plan):
--   MAX, List(), Members(code), Create(), Join(text), Leave(code), Rename(code, name),
--   State(code), SetState(code, "online"|"hide"|"off"), Invite(code), Pretty(code)
-- ---------------------------------------------------------------------------
local ROW_H, MEMBER_H, BTN_H = 20, 16, 22
local DOT = {
  on = "Interface\\FriendsFrame\\StatusIcon-Online",
  joining = "Interface\\FriendsFrame\\StatusIcon-Away",
  fail = "Interface\\FriendsFrame\\StatusIcon-DnD",
}
local INNER = W - 2 * PAD

UI.roomRows = {}
UI.openCode = nil
UI.detailMode = nil   -- nil | "copy" | "rename"

local function SetStatus(text)
  UI.statusText = text
end

local function OpenRoom()
  if not (UI.openCode and ns.Room) then return end
  for _, r in ipairs(ns.Room.List()) do
    if r.code == UI.openCode then return r end
  end
end

local function SetMode(mode)
  UI.detailMode = mode
  Layout()
end

local function JoinTyped()
  local Room = ns.Room
  if not Room then return end
  local text = strtrim(UI.codeEdit:GetText() or "")
  if text == "" then return end
  local code, err = Room.Join(text)
  if code then
    UI.codeEdit:SetText("")
    UI.codeEdit:ClearFocus()
    SetStatus(nil)
  else
    SetStatus(err)
  end
  Layout()
end

local function Button(parent, text, width)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width, BTN_H)
  b:SetText(text)
  return b
end

local function EditBox(parent, width)
  local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  e:SetSize(width, BTN_H - 2)
  e:SetAutoFocus(false)
  e:SetFontObject(GameFontHighlightSmall)
  return e
end

local function Row(i)
  local r = UI.roomRows[i]
  if r then return r end
  r = CreateFrame("Button", nil, frame)
  r:SetSize(INNER, ROW_H)
  r:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  r.dot = r:CreateTexture(nil, "ARTWORK")
  r.dot:SetSize(14, 14)
  r.dot:SetPoint("LEFT", r, "LEFT", 0, 0)
  r.count = Font(r)
  r.count:SetPoint("RIGHT", r, "RIGHT", -2, 0)
  r.name = Font(r, "GameFontHighlight")
  r.name:SetPoint("LEFT", r.dot, "RIGHT", 4, 0)
  r.name:SetWidth(INNER - 50)
  r.name:SetJustifyH("LEFT")
  r.name:SetWordWrap(false)
  r:SetScript("OnClick", function(self)
    UI.openCode = (UI.openCode ~= self.code) and self.code or nil
    UI.detailMode, UI.manageExpanded, UI.stateExpanded = nil, false, false
    Layout()
  end)
  UI.roomRows[i] = r
  return r
end

local function MemberLine(i)
  local d = UI.detail
  local m = d.members[i]
  if m then return m end
  m = CreateFrame("Frame", nil, d)
  m:SetSize(INNER - 12, MEMBER_H)
  m.name = Font(m)
  m.name:SetPoint("LEFT", m, "LEFT", 0, 0)
  m.name:SetJustifyH("LEFT")
  m.where = Font(m, "GameFontDisableSmall")
  m.where:SetPoint("RIGHT", m, "RIGHT", 0, 0)
  m.where:SetJustifyH("RIGHT")
  d.members[i] = m
  return m
end

-- "+ text" / "- text" heading that opens and closes a section
local function FoldButton(text, onClick, parent, width, font, highlight)
  local b = CreateFrame("Button", nil, parent or frame)
  b:SetSize(width or (W - 2 * PAD), 16)
  b:SetNormalFontObject(font or GameFontNormalSmall)
  b:SetHighlightFontObject(highlight or GameFontHighlightSmall)
  b:SetScript("OnClick", onClick)
  b:SetText(PLUS .. text)   -- the button's font string exists only after SetText
  local fs = b:GetFontString()
  if fs then
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", b, "LEFT", 0, 0)
  end
  return b
end

local STATES = { "online", "hide", "off" }
local STATE_TEXT = { online = "stateOnline", hide = "stateHide", off = "stateOff" }

local function CreateDetail()
  local d = CreateFrame("Frame", nil, frame)
  d:SetWidth(INNER - 12)
  d.members = {}
  d.manageToggle = FoldButton(L.roomManage, function()
    UI.manageExpanded = not UI.manageExpanded
    UI.detailMode = nil
    Layout()
  end, d, INNER - 12)
  d.why = Font(d, "GameFontRedSmall")
  d.why:SetJustifyH("LEFT")
  d.why:SetWidth(INNER - 12)
  local half = (INNER - 12 - 4) / 2
  d.inviteBtn = Button(d, L.roomInvite, half)
  d.copyBtn = Button(d, L.roomCopy, half)
  d.renameBtn = Button(d, L.roomRename, half)
  d.leaveBtn = Button(d, L.roomLeave, half)
  d.copyEdit = EditBox(d, half + 10)
  d.copyHint = Font(d, "GameFontDisableSmall")
  d.copyHint:SetText(L.roomCopyHint)
  d.renameEdit = EditBox(d, INNER - 20)
  d.renameEdit:SetMaxLetters(24)
  -- my status in this group (this character): one of three, in its own fold
  d.stateToggle = FoldButton(L.myState:format(L.stateOnline), function()
    UI.stateExpanded = not UI.stateExpanded
    Layout()
  end, d, INNER - 12)
  d.stateRadios = {}
  for _, which in ipairs(STATES) do
    local rb = CreateFrame("CheckButton", nil, d, "UIRadioButtonTemplate")
    rb:SetSize(16, 16)
    rb.which = which
    rb.label = Font(d)
    rb.label:SetText(L[STATE_TEXT[which]])
    rb.label:SetPoint("LEFT", rb, "RIGHT", 4, 0)
    rb:SetScript("OnClick", function(self)
      -- still clickable while "all groups offline" is on: the choice is saved and applies once it is turned off
      if ns.Room and UI.openCode then ns.Room.SetState(UI.openCode, self.which) end
      Layout()
    end)
    d.stateRadios[which] = rb
  end

  d.inviteBtn:SetScript("OnClick", function() if ns.Room and UI.openCode then ns.Room.Invite(UI.openCode) end end)
  d.leaveBtn:SetScript("OnClick", function()
    if ns.Room and UI.openCode then ns.Room.Leave(UI.openCode) end
    UI.openCode, UI.detailMode = nil, nil
    Layout()
  end)

  d.copyBtn:SetScript("OnClick", function()
    SetMode("copy")
    d.copyEdit:SetText(ns.Room.Pretty(UI.openCode))
    d.copyEdit:SetFocus()
    d.copyEdit:HighlightText()
  end)
  local function EndCopy() if UI.detailMode == "copy" then SetMode(nil) end end
  d.copyEdit:SetScript("OnEscapePressed", EndCopy)
  d.copyEdit:SetScript("OnEnterPressed", EndCopy)
  d.copyEdit:SetScript("OnEditFocusLost", EndCopy)
  d.copyEdit:SetScript("OnTextChanged", function(self, userInput)
    if userInput and UI.openCode then   -- read only: put the code back
      self:SetText(ns.Room.Pretty(UI.openCode))
      self:HighlightText()
    end
  end)

  d.renameBtn:SetScript("OnClick", function()
    local r = OpenRoom()
    SetMode("rename")
    d.renameEdit:SetText(r and r.name or "")
    d.renameEdit:SetFocus()
    d.renameEdit:HighlightText()
  end)
  local function EndRename() if UI.detailMode == "rename" then SetMode(nil) end end
  d.renameEdit:SetScript("OnEscapePressed", EndRename)
  d.renameEdit:SetScript("OnEditFocusLost", EndRename)
  d.renameEdit:SetScript("OnEnterPressed", function(self)
    local name = strtrim(self:GetText() or "")
    if name ~= "" and ns.Room and UI.openCode then ns.Room.Rename(UI.openCode, name) end
    EndRename()
  end)

  d:Hide()
  UI.detail = d
end

-- ---------------------------------------------------------------------------
-- Guild members sharing their location (ns.Guild.Members)
-- ---------------------------------------------------------------------------
local GUILD_MAX = 10
UI.guildLines = {}

local function GuildLine(i)
  local line = UI.guildLines[i]
  if line then return line end
  line = CreateFrame("Frame", nil, frame)
  line:SetSize(INNER - 8, MEMBER_H)
  line.name = Font(line)
  line.name:SetPoint("LEFT", line, "LEFT", 0, 0)
  line.name:SetJustifyH("LEFT")
  line.where = Font(line, "GameFontDisableSmall")
  line.where:SetPoint("RIGHT", line, "RIGHT", 0, 0)
  line.where:SetJustifyH("RIGHT")
  UI.guildLines[i] = line
  return line
end

-- the guild list from y down; returns the new y. Nothing while another addon shows guild members.
local function LayoutGuild(y)
  local list, empty = {}, nil
  if Core.Blocked("guildShow") then
    -- the guild settings name the addon that does it
  elseif not IsInGuild() then
    empty = L.guildNoGuild
  elseif Core.Get("guildShow") ~= true then
    empty = L.guildShowOff
  else
    list = ns.Guild and ns.Guild.Members() or {}
    if #list == 0 then empty = L.guildNone end
  end
  local n = math.min(#list, GUILD_MAX)
  for i = 1, n do
    local m, line = list[i], GuildLine(i)
    line.name:SetText(m.me and (m.name .. " " .. L.you) or m.name)
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class or ""]
    if c then line.name:SetTextColor(c.r, c.g, c.b) else line.name:SetTextColor(1, 1, 1) end
    line.where:SetText(m.zone or "")
    Place(line, PAD + 4, y)
    line:Show()
    y = y - MEMBER_H
  end
  for i = n + 1, #UI.guildLines do UI.guildLines[i]:Hide() end
  local more = #list - n
  UI.guildMore:SetShown(more > 0)
  if more > 0 then
    UI.guildMore:SetText(L.guildMore:format(more))
    Place(UI.guildMore, PAD + 4, y)
    y = y - 14
  end
  UI.guildEmpty:SetShown(empty ~= nil)
  if empty then
    UI.guildEmpty:SetText(empty)
    Place(UI.guildEmpty, PAD + 4, y)
    y = y - UI.guildEmpty:GetStringHeight() - 4
  end
  return y
end

-- Lays out the open room's details inside UI.detail; returns its height.
local function LayoutDetail(room)
  local d = UI.detail
  local y = -2
  d.why:SetShown(room.state == "fail" and room.why ~= nil)
  if room.state == "fail" and room.why then
    d.why:SetText(room.why)
    Place(d.why, 0, y, d)
    y = y - d.why:GetStringHeight() - 4
  end
  local list = ns.Room.Members(room.code) or {}
  for i, m in ipairs(list) do
    local line = MemberLine(i)
    line.name:SetText(m.name)
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class or ""]
    if c then line.name:SetTextColor(c.r, c.g, c.b) else line.name:SetTextColor(1, 1, 1) end
    if m.state == "instance" then
      line.where:SetText(L.memberInstance)
    elseif m.state == "hidden" then
      line.where:SetText(L.memberHidden)
    else
      line.where:SetText(m.zone or "")
    end
    Place(line, 0, y, d)
    line:Show()
    y = y - MEMBER_H
  end
  for i = #list + 1, #d.members do d.members[i]:Hide() end
  y = y - 4

  -- my status: the title shows it; while all groups are offline the radios only look grey and can be set ahead
  local mine = room.mine or "online"
  local allOff = Core.Get("roomJoin") == false
  d.stateToggle:SetText((UI.stateExpanded and MINUS or PLUS)
    .. L.myState:format(allOff and L.stateAllOff or L[STATE_TEXT[mine] or "stateOnline"]))
  Place(d.stateToggle, 0, y, d)
  y = y - 18
  for _, which in ipairs(STATES) do
    local rb = d.stateRadios[which]
    rb:SetChecked(which == mine)
    if allOff then rb.label:SetTextColor(0.5, 0.5, 0.5) else rb.label:SetTextColor(1, 1, 1) end
    rb:SetShown(UI.stateExpanded)
    rb.label:SetShown(UI.stateExpanded)
    if UI.stateExpanded then
      Place(rb, 4, y, d)
      y = y - 18
    end
  end
  if UI.stateExpanded then y = y - 2 end

  -- invite / copy / rename / leave: their own fold, closed by default
  d.manageToggle:SetText((UI.manageExpanded and MINUS or PLUS) .. L.roomManage)
  Place(d.manageToggle, 0, y, d)
  y = y - 18
  if not UI.manageExpanded then
    for _, w in ipairs({ d.inviteBtn, d.copyBtn, d.copyEdit, d.copyHint, d.renameBtn, d.leaveBtn, d.renameEdit }) do
      w:Hide()
    end
    d:SetHeight(-y)
    return -y
  end

  local half = (INNER - 12 - 4) / 2
  local copying, renaming = UI.detailMode == "copy", UI.detailMode == "rename"
  d.inviteBtn:SetShown(not copying)
  d.copyBtn:SetShown(not copying)
  d.copyEdit:SetShown(copying)
  d.copyHint:SetShown(copying)
  if copying then
    Place(d.copyEdit, 6, y, d)
    d.copyHint:ClearAllPoints()
    d.copyHint:SetPoint("LEFT", d.copyEdit, "RIGHT", 4, 0)
  else
    Place(d.inviteBtn, 0, y, d)
    Place(d.copyBtn, half + 4, y, d)
  end
  y = y - BTN_H - 2

  d.renameBtn:SetShown(not renaming)
  d.leaveBtn:SetShown(not renaming)
  d.renameEdit:SetShown(renaming)
  if renaming then
    Place(d.renameEdit, 6, y, d)
  else
    Place(d.renameBtn, 0, y, d)
    Place(d.leaveBtn, half + 4, y, d)
  end
  y = y - BTN_H - 2

  d:SetHeight(-y)
  return -y
end

local function HideRoomWidgets()
  for _, w in ipairs({ UI.roomToggle, UI.createBtn, UI.codeLabel, UI.codeEdit, UI.joinBtn, UI.status, UI.detail }) do
    w:Hide()
  end
  for _, r in ipairs(UI.roomRows) do r:Hide() end
end

local function LayoutRooms(y)
  local Room = ns.Room
  local why = Core.Blocked("rooms")
  UI.roomsBlocked:SetShown(why and true or false)
  if why then
    HideRoomWidgets()
    UI.roomsBlocked:SetText(L.blocked:format(why))
    Place(UI.roomsBlocked, PAD, y)
    return y - UI.roomsBlocked:GetStringHeight() - 6
  end
  if not (Room and Room.List) then
    HideRoomWidgets()
    return y
  end

  local list = Room.List() or {}
  if UI.openCode then
    local found
    for _, r in ipairs(list) do if r.code == UI.openCode then found = true end end
    if not found then UI.openCode, UI.detailMode = nil, nil end
  end

  -- joined rooms; the open one shows its details right below its row
  UI.detail:Hide()
  for i, r in ipairs(list) do
    local row = Row(i)
    row.code = r.code
    local off = r.state == "off"   -- this character stays out of rooms
    row.dot:SetTexture(off and DOT.on or DOT[r.state] or DOT.fail)
    row.dot:SetDesaturated(off)
    row.name:SetText(r.name)
    if off then row.name:SetTextColor(0.5, 0.5, 0.5) else row.name:SetTextColor(1, 1, 1) end
    row.count:SetText(tostring(r.count or 0))
    Place(row, PAD, y)
    row:Show()
    y = y - ROW_H
    if r.code == UI.openCode then
      local h = LayoutDetail(r)
      Place(UI.detail, PAD + 12, y)
      UI.detail:Show()
      y = y - h - 4
    end
  end
  for i = #list + 1, #UI.roomRows do UI.roomRows[i]:Hide() end
  if #list > 0 then y = y - 4 end

  -- create / join: its own fold below the rooms (gone when the room limit is reached).
  -- Closed on every open like settings; open by itself while there are no rooms.
  local canAdd = #list < (Room.MAX or 5)
  local open = canAdd and (UI.roomExpanded == true or (UI.roomExpanded == nil and #list == 0))
  UI.roomOpen = open
  UI.roomToggle:SetShown(canAdd)
  for _, w in ipairs({ UI.createBtn, UI.codeLabel, UI.codeEdit, UI.joinBtn }) do w:SetShown(open) end
  if canAdd then
    UI.roomToggle:SetText((open and MINUS or PLUS) .. L.roomSection)
    Place(UI.roomToggle, PAD, y)
    y = y - 18
  end
  if open then
    Place(UI.createBtn, PAD, y)
    y = y - BTN_H - 4
    Place(UI.codeLabel, PAD, y - 5)
    UI.codeEdit:ClearAllPoints()
    UI.codeEdit:SetPoint("LEFT", UI.codeLabel, "RIGHT", 8, 0)
    Place(UI.joinBtn, W - PAD - 56, y)
    y = y - BTN_H - 4
  end
  UI.status:SetShown(UI.statusText ~= nil)
  if UI.statusText then
    UI.status:SetText(UI.statusText)
    Place(UI.status, PAD, y)
    y = y - UI.status:GetStringHeight() - 4
  end
  return y - 2
end

local function CreateRoomWidgets()
  UI.roomToggle = FoldButton(L.roomSection, function()
    UI.roomExpanded = not UI.roomOpen
    Layout()
  end)
  UI.roomsBlocked = Font(frame, "GameFontDisableSmall")
  UI.roomsBlocked:SetJustifyH("LEFT")
  UI.roomsBlocked:SetWidth(INNER)
  UI.createBtn = Button(frame, "+ " .. L.roomCreate, INNER)
  UI.createBtn:SetScript("OnClick", function()
    local code, err = ns.Room.Create()
    SetStatus(err)
    if code then UI.openCode, UI.detailMode = code, nil end
    Layout()
  end)
  UI.codeLabel = Font(frame)
  UI.codeLabel:SetText(L.roomCodeHint)
  UI.codeEdit = EditBox(frame, INNER - 56 - 8 - 60)
  UI.codeEdit:SetScript("OnEnterPressed", JoinTyped)
  UI.codeEdit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  UI.joinBtn = Button(frame, L.roomJoin, 56)
  UI.joinBtn:SetScript("OnClick", JoinTyped)
  UI.status = Font(frame, "GameFontRedSmall")
  UI.status:SetJustifyH("LEFT")
  UI.status:SetWidth(INNER)
  CreateDetail()
end

function Layout()
  local y = -30   -- below the title

  -- first-login notice
  UI.notice:SetShown(UI.showNotice)
  if UI.showNotice then
    UI.notice:SetText(L.welcome)
    Place(UI.notice, PAD, y)
    y = y - UI.notice:GetStringHeight() - 8
  end

  local function PlaceCheck(cb)
    Place(cb, PAD - 4, y)
    cb.label:ClearAllPoints()
    cb.label:SetPoint("TOPLEFT", cb, "TOPRIGHT", 2, -6)   -- one line sits centred on the box
    y = y - math.max(24, cb.label:GetStringHeight() + 12)
  end

  -- ---- group ---- (the header folds the whole part away)
  local groupShown = not Core.Get("foldGroup")
  UI.groupHeader:SetText((groupShown and MINUS or PLUS) .. L.sectionGroup)
  Place(UI.groupHeader, PAD, y)
  local titleText = UI.groupHeader:GetFontString()
  UI.groupHelp:ClearAllPoints()
  if titleText then
    UI.groupHelp:SetPoint("LEFT", titleText, "RIGHT", 2, 0)
  else
    UI.groupHelp:SetPoint("LEFT", UI.groupHeader, "LEFT", 60, 0)
  end
  y = y - 16
  -- a Room bug must not take the rest of the window down with it
  local ok, roomsY = true, y
  if groupShown then ok, roomsY = pcall(LayoutRooms, y) end
  if ok and groupShown then
    y = roomsY
  else
    HideRoomWidgets()
    UI.roomsBlocked:Hide()
    if not ok and geterrorhandler then geterrorhandler()(roomsY) end
  end
  -- group settings (gone while another addon does the rooms: the reason stands in their place)
  local groupOn = groupShown and not Core.Blocked("rooms")
  local groupOpen = groupOn and UI.groupExpanded and true or false
  UI.groupSettingsToggle:SetShown(groupOn)
  UI.roomCheck:SetShown(groupOpen)
  UI.roomCheck.label:SetShown(groupOpen)
  SyncCheck(UI.roomCheck)
  if groupOn then
    UI.groupSettingsToggle:SetText((groupOpen and MINUS or PLUS) .. L.groupSettings)
    Place(UI.groupSettingsToggle, PAD, y)
    y = y - 18
    if groupOpen then PlaceCheck(UI.roomCheck) end
  end

  -- ---- guild ----
  UI.divider:ClearAllPoints()
  UI.divider:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, y - 4)
  UI.divider:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, y - 4)
  y = y - 10
  local guildShown = not Core.Get("foldGuild")
  UI.guildHeader:SetText((guildShown and MINUS or PLUS) .. L.sectionGuild)
  Place(UI.guildHeader, PAD, y)
  y = y - 16
  local okG, guildY = true, y
  if guildShown then okG, guildY = pcall(LayoutGuild, y) end
  if okG and guildShown then
    y = guildY
  else
    for _, line in ipairs(UI.guildLines) do line:Hide() end
    UI.guildMore:Hide()
    UI.guildEmpty:Hide()
    if not okG and geterrorhandler then geterrorhandler()(guildY) end
  end
  UI.guildMapNote:SetShown(guildShown)
  UI.settingsToggle:SetShown(guildShown)
  if guildShown then
    Place(UI.guildMapNote, PAD, y)
    y = y - UI.guildMapNote:GetStringHeight() - 4
    UI.settingsToggle:SetText((UI.expanded and MINUS or PLUS) .. L.guildSettings)
    Place(UI.settingsToggle, PAD, y)
    y = y - 18
  end

  local checks = { UI.shareCheck, UI.showCheck }
  local guildOpen = guildShown and UI.expanded
  for _, cb in ipairs(checks) do
    cb:SetShown(guildOpen)
    cb.label:SetShown(guildOpen)
  end
  local reason = guildOpen and BlockedReason()
  UI.blockedText:SetShown(reason and true or false)
  if guildOpen then
    for _, cb in ipairs(checks) do
      SyncCheck(cb)
      PlaceCheck(cb)
    end
    if reason then
      UI.blockedText:SetText(reason)
      Place(UI.blockedText, PAD + 4, y - 2)
      y = y - UI.blockedText:GetStringHeight() - 4
    end
  end

  -- ---- map dot size ---- (for group and guild dots alike, so below both parts)
  UI.sizeDivider:ClearAllPoints()
  UI.sizeDivider:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, y - 4)
  UI.sizeDivider:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, y - 4)
  y = y - 10
  Place(UI.sizeLabel, PAD, y - 2)
  local x = PAD + UI.sizeLabel:GetStringWidth() + 6
  for _, b in ipairs(UI.sizeButtons) do
    Place(b, x, y)
    x = x + b:GetWidth() + 2
  end
  SyncSizes()
  y = y - 18

  frame:SetHeight(-y + PAD)
end

-- ---------------------------------------------------------------------------
-- Frame
-- ---------------------------------------------------------------------------
local function Create()
  if frame then return end
  frame = CreateFrame("Frame", "MiniGroupRadarFrame", UIParent, "BackdropTemplate")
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
    self:SetUserPlaced(false)   -- the addon saves the position itself, not layout-local.txt
    local left, top = self:GetLeft(), self:GetTop()
    if left and top then Core.Set("framePos", { "TOPLEFT", left, top }) end
    ApplyPosition()             -- re-anchor by the top edge
  end)
  tinsert(UISpecialFrames, "MiniGroupRadarFrame")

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

  -- group section: rooms, create / join, group settings
  UI.groupHeader = FoldButton(L.sectionGroup, function()
    Core.Set("foldGroup", not Core.Get("foldGroup"))
    Layout()
  end, frame, nil, GameFontNormal, GameFontHighlight)
  -- the group list is the one thing every character shares: a (?) beside the title says so
  UI.groupHelp = CreateFrame("Button", nil, frame)
  UI.groupHelp:SetSize(22, 16)
  UI.groupHelp:SetNormalFontObject(GameFontDisableSmall)
  UI.groupHelp:SetHighlightFontObject(GameFontHighlightSmall)
  UI.groupHelp:SetText("(?)")
  UI.groupHelp:SetFrameLevel(UI.groupHeader:GetFrameLevel() + 2)   -- above the title's click area
  UI.groupHelp:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L.sectionGroup)
    GameTooltip:AddLine(L.groupHelpShared, 1, 1, 1, true)
    GameTooltip:AddLine(L.groupHelpOwn, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  UI.groupHelp:SetScript("OnLeave", function(self)
    if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
  end)
  CreateRoomWidgets()
  UI.groupSettingsToggle = FoldButton(L.groupSettings, function()
    UI.groupExpanded = not UI.groupExpanded
    Layout()
  end)
  UI.roomCheck = CheckBox("roomJoin", L.optRooms, true)   -- "group offline": checked = roomJoin off

  UI.divider = frame:CreateTexture(nil, "ARTWORK")
  UI.divider:SetColorTexture(1, 1, 1, 0.15)
  UI.divider:SetHeight(1)

  -- guild section: guild settings
  UI.guildHeader = FoldButton(L.sectionGuild, function()
    Core.Set("foldGuild", not Core.Get("foldGuild"))
    Layout()
  end, frame, nil, GameFontNormal, GameFontHighlight)
  UI.guildEmpty = Font(frame, "GameFontDisableSmall")
  UI.guildEmpty:SetJustifyH("LEFT")
  UI.guildEmpty:SetWidth(W - 2 * PAD - 8)
  UI.guildMore = Font(frame, "GameFontDisableSmall")
  UI.guildMapNote = Font(frame, "GameFontDisableSmall")
  UI.guildMapNote:SetJustifyH("LEFT")
  UI.guildMapNote:SetWidth(W - 2 * PAD - 8)
  UI.guildMapNote:SetText(L.guildMapNote)
  UI.settingsToggle = FoldButton(L.guildSettings, function()
    UI.expanded = not UI.expanded
    Layout()
  end)

  UI.shareCheck = CheckBox("guildShare", L.optShare)
  UI.showCheck = CheckBox("guildShow", L.optShow)
  UI.blockedText = Font(frame, "GameFontDisableSmall")
  UI.blockedText:SetJustifyH("LEFT")
  UI.blockedText:SetWidth(W - 2 * PAD - 8)

  -- map dot size: Small / Normal / Large
  UI.sizeDivider = frame:CreateTexture(nil, "ARTWORK")
  UI.sizeDivider:SetColorTexture(1, 1, 1, 0.15)
  UI.sizeDivider:SetHeight(1)
  UI.sizeLabel = Font(frame, "GameFontNormalSmall")
  UI.sizeLabel:SetText(L.dotSize)
  UI.sizeButtons = {}
  for i, opt in ipairs(SIZES) do
    local b = CreateFrame("Button", nil, frame)
    b.value = opt[1]
    b.label = Font(b)
    b.label:SetText(L[opt[2]])
    b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
    b:SetSize(b.label:GetStringWidth() + 10, 16)
    b:SetScript("OnClick", function(self)
      Core.Set("dotScale", self.value)
      SyncSizes()
    end)
    b:SetScript("OnEnter", function(self) self.label:SetTextColor(1, 1, 1) end)
    b:SetScript("OnLeave", SyncSizes)
    UI.sizeButtons[i] = b
  end

  ApplyPosition()
  Layout()
end

-- opts: { expanded = bool, notice = bool }
function UI.Open(opts)
  Create()
  UI.expanded = (opts and opts.expanded) and true or false
  UI.roomExpanded = nil   -- create / join: closed, unless there are no rooms yet
  UI.manageExpanded, UI.stateExpanded, UI.groupExpanded = false, false, false
  UI.openCode, UI.detailMode = nil, nil   -- every room starts closed: only the room rows show
  UI.showNotice = (opts and opts.notice) and true or false
  frame:Show()
  Layout()
end

-- a room code from a chat link: the window opens with the code typed in; the player presses Join
-- A room I'm already in opens that room; with no room left to join, the window says so.
function UI.OpenWithCode(code)
  UI.Open()
  local Room = ns.Room
  if not (Room and Room.Pretty and Room.List and UI.codeEdit) then return end
  local list = Room.List() or {}
  for _, r in ipairs(list) do
    if r.code == code then
      UI.statusText, UI.openCode, UI.detailMode = nil, code, nil
      Layout()
      return
    end
  end
  if #list >= (Room.MAX or 5) then
    UI.statusText = L.errMax:format(Room.MAX or 5)
    Layout()
    return
  end
  UI.statusText = nil
  UI.roomExpanded = true
  UI.codeEdit:SetText(Room.Pretty(code))
  UI.codeEdit:SetFocus()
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

SLASH_MINIGROUPRADAR1 = "/mgr"
SlashCmdList.MINIGROUPRADAR = function(msg)
  msg = strtrim(msg or ""):lower()
  if msg == "reset" then
    UI.ResetPositions()
    print("|cffffd100MiniGroupRadar|r: " .. L.resetDone)
  elseif msg == "test" and ns.Guild then
    ns.Guild.SetTest(not ns.Guild.test)
    print("|cffffd100MiniGroupRadar|r: " .. (ns.Guild.test and L.testOn or L.testOff))
  else
    UI.Toggle()
  end
end

Core.OnLogin(Create)
