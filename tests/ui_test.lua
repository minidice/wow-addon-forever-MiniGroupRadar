dofile("tests/harness.lua")

local function Fresh(db)
  MiniGuildRadarCharDB = db
  local ns = H.Load(H.ALL)
  return ns, ns.UI, ns.Core, ns.L
end

local function InList(list, v)
  for _, x in ipairs(list) do if x == v then return true end end
  return false
end

-- /mgr opens and closes
local ns, UI, C, L = Fresh(nil)
H.check("starts_hidden", UI.frame ~= nil and not UI.frame:IsShown())
SlashCmdList.MINIGROUPRADAR("")
H.check("slash_opens", UI.frame:IsShown())
SlashCmdList.MINIGROUPRADAR("")
H.check("slash_closes", not UI.frame:IsShown())
H.check("slash_name", SLASH_MINIGROUPRADAR1 == "/mgr")
H.check("esc_closes", InList(UISpecialFrames, "MiniGroupRadarFrame"))
H.check("toggle_via_ui", (function() UI.Toggle(); local a = UI.frame:IsShown(); UI.Toggle(); return a and not UI.frame:IsShown() end)())

-- settings start collapsed every time the window opens
UI.Open()
H.check("opens_collapsed", UI.expanded == false and not UI.shareCheck:IsShown() and not UI.showCheck:IsShown())
local collapsedH = UI.frame:GetHeight()
H.Click(UI.settingsToggle)
H.check("toggle_expands", UI.expanded == true and UI.shareCheck:IsShown() and UI.showCheck:IsShown())
H.check("expanded_is_taller", UI.frame:GetHeight() > collapsedH)
H.Click(UI.settingsToggle)
H.check("toggle_collapses", UI.expanded == false and not UI.shareCheck:IsShown())
H.Click(UI.settingsToggle)
UI.Close(); UI.Open()
H.check("reopen_collapsed", UI.expanded == false and not UI.shareCheck:IsShown())
UI.Open({ expanded = true })
H.check("open_expanded_option", UI.expanded == true and UI.shareCheck:IsShown())
H.check("width_240", UI.frame:GetWidth() == 240)
-- setting labels wrap inside the window instead of running past its edge (240 - 2 x 10 padding - the box)
local function Y(w) return select(5, w:GetPoint()) end
local labelsFit = true
for _, cb in ipairs({ UI.shareCheck, UI.showCheck, UI.roomCheck }) do
  local w = cb.label:GetWidth()
  if not (cb.label._wrap and w > 0 and w <= 240 - 20 - 24) then labelsFit = false end
end
H.check("check_labels_wrap", labelsFit)
UI.shareCheck.label:SetText(string.rep("x", 60))   -- two lines at 6 px a letter
UI.Refresh()
H.check("long_label_pushes_next_down", Y(UI.shareCheck) - Y(UI.showCheck) > 24)
UI.shareCheck.label:SetText(L.optShare)

-- checkboxes mirror the saved values
UI.Close()
C.Set("guildShare", false)
UI.Open({ expanded = true })
H.check("checkbox_reflects_db", UI.shareCheck:GetChecked() == false and UI.showCheck:GetChecked() == true)
H.check("not_blocked_enabled", UI.shareCheck:IsEnabled() and UI.showCheck:IsEnabled() and not UI.blockedText:IsShown())

-- clicking writes the setting right away
H.Click(UI.showCheck)
H.check("checkbox_writes_db", C.Get("guildShow") == false)
H.Click(UI.shareCheck)
H.check("share_checkbox_writes_db", C.Get("guildShare") == true)

-- a conflicting addon greys the boxes out and they ignore clicks
H.loaded = { GuildHelper = true }
ns, UI, C, L = Fresh(nil)
UI.Open({ expanded = true })
H.check("blocked_disabled", UI.shareCheck:IsEnabled() == false and UI.showCheck:IsEnabled() == false)
H.check("blocked_reason_shown", UI.blockedText:IsShown() and UI.blockedText:GetText() == L.blocked:format("GuildHelper"))
H.Click(UI.shareCheck)
UI.shareCheck._checked = false
UI.shareCheck._scripts.OnClick(UI.shareCheck, "LeftButton")
H.check("blocked_checkbox_ignores_click", C.Get("guildShare") == true and UI.shareCheck:GetChecked() == true)
H.loaded = {}

-- the top edge stays put when the height changes (default anchor is a TOP point)
ns, UI, C, L = Fresh(nil)
UI.Open()
H.check("default_anchor_top", (UI.frame:GetPoint()):sub(1, 3) == "TOP")

-- position is saved after dragging as the top-left corner; the addon owns it, not layout-local.txt
UI.frame._left, UI.frame._top = 300, 700
UI.frame._scripts.OnDragStart(UI.frame)
UI.frame._scripts.OnDragStop(UI.frame)
local pos = C.Get("framePos")
H.check("position_saved", type(pos) == "table" and pos[1] == "TOPLEFT" and pos[2] == 300 and pos[3] == 700)
H.check("not_user_placed", UI.frame._userPlaced == false)
local p, rel, rp, x, y = UI.frame:GetPoint()
H.check("dragged_anchor_top", p == "TOPLEFT" and rel == UIParent and rp == "BOTTOMLEFT" and x == 300 and y == 700)

-- saved position is used; /mgr reset brings window and minimap button back
ns, UI, C, L = Fresh({ framePos = { "TOPLEFT", 5000, 5000 }, minimapAngle = 10 })
UI.Open()
p, rel, rp, x, y = UI.frame:GetPoint()
H.check("saved_position_used", p == "TOPLEFT" and rel == UIParent and rp == "BOTTOMLEFT" and x == 5000 and y == 5000)
H.check("clamped_to_screen", UI.frame:IsClampedToScreen() == true)
SlashCmdList.MINIGROUPRADAR("reset")
p, rel, rp, x, y = UI.frame:GetPoint()
H.check("reset_restores_positions", C.Get("framePos") == nil and C.Get("minimapAngle") == 225
  and p == "TOP" and rel == UIParent and rp == "CENTER" and x == 0 and y == 200)
H.check("reset_prints", (H.printed[#H.printed] or ""):find(L.resetDone, 1, true) ~= nil)
local _, _, _, mx = MiniGroupRadarMinimapButton:GetPoint()
H.check("reset_moves_minimap_button", mx < 0)
H.check("reset_keeps_window_open", UI.frame:IsShown())

-- Refresh while closed does nothing; while open picks up changed values
UI.Open({ expanded = true })
MiniGuildRadarCharDB.guildShow = false
UI.Refresh()
H.check("refresh_updates_checks", UI.showCheck:GetChecked() == false)

-- two sections: group (rooms, create/join, group settings) above guild (guild settings)
ns, UI, C, L = Fresh(nil)
UI.Open()
local function Y(w) return select(5, w:GetPoint()) end
H.check("section_headers", UI.groupHeader:IsShown() and UI.groupHeader:GetText():find(L.sectionGroup, 1, true)
  and UI.guildHeader:IsShown() and UI.guildHeader:GetText():find(L.sectionGuild, 1, true)
  and UI.guildMapNote:IsShown() and UI.guildMapNote:GetText() == L.guildMapNote)
H.check("sections_in_order", Y(UI.groupHeader) > Y(UI.roomToggle) and Y(UI.roomToggle) > Y(UI.groupSettingsToggle)
  and Y(UI.groupSettingsToggle) > Y(UI.guildHeader) and Y(UI.guildHeader) > Y(UI.settingsToggle)
  and UI.settingsToggle:GetText():find(L.guildSettings, 1, true) and UI.groupSettingsToggle:GetText():find(L.groupSettings, 1, true))

-- each section folds by its header: open by default, and stays as left (per character)
H.check("sections_open_by_default", UI.roomToggle:IsShown() and UI.guildMapNote:IsShown() and UI.settingsToggle:IsShown())
local openH = UI.frame:GetHeight()
H.Click(UI.groupHeader)
H.check("group_folds", not UI.roomToggle:IsShown() and not UI.groupSettingsToggle:IsShown() and not UI.roomCheck:IsShown()
  and UI.groupHeader:IsShown() and UI.guildHeader:IsShown() and UI.guildMapNote:IsShown()
  and Y(UI.guildHeader) > -80 and UI.frame:GetHeight() < openH)
H.Click(UI.guildHeader)
H.check("guild_folds", not UI.guildMapNote:IsShown() and not UI.settingsToggle:IsShown() and not UI.guildEmpty:IsShown()
  and not UI.shareCheck:IsShown() and UI.guildHeader:IsShown())
UI.Close(); UI.Open()
H.check("folds_remembered", not UI.roomToggle:IsShown() and not UI.guildMapNote:IsShown()
  and C.Get("foldGroup") == true and C.Get("foldGuild") == true)
H.Click(UI.groupHeader)
H.Click(UI.guildHeader)
H.check("sections_unfold", UI.roomToggle:IsShown() and UI.guildMapNote:IsShown() and UI.frame:GetHeight() == openH)

-- group settings: "all groups offline", unchecked by default, closed by default
H.check("group_settings_collapsed", not UI.roomCheck:IsShown() and not UI.shareCheck:IsShown())
H.Click(UI.groupSettingsToggle)
local roomBox = UI.roomCheck
H.check("group_offline_box", roomBox:IsShown() and roomBox:GetChecked() == false and roomBox.label:GetText() == L.optRooms
  and L.optRooms == "모든 그룹 오프라인" and not UI.shareCheck:IsShown())
H.Click(roomBox)
H.check("group_offline_turns_join_off", C.Get("roomJoin") == false and roomBox:GetChecked() == true)
H.Click(roomBox)
H.check("group_offline_off_again", C.Get("roomJoin") == true and roomBox:GetChecked() == false)
UI.Close()
UI.Open()
H.check("group_settings_closed_on_open", not UI.roomCheck:IsShown())
-- every setting is per character, so none says so; the one shared thing (the group list) is told by
-- a (?) beside the Group title
H.check("plain_labels", L.optShare == "길드원에게 위치 공유" and L.optShow == "길드원 위치 보기"
  and L.myState == "내 상태: %s" and L.stateHide == "내 위치 숨기기")
-- map dot size: one row at the bottom of the window, normal by default
local sizes = UI.sizeButtons
local function Gold(b) local r, g, bl = b.label:GetTextColor() return r == 1 and g > 0.8 and bl == 0 end
H.check("size_row", UI.sizeLabel:IsShown() and UI.sizeLabel:GetText() == L.dotSize and #sizes == 3
  and sizes[1].label:GetText() == L.dotSmall and sizes[2].label:GetText() == L.dotNormal
  and sizes[3].label:GetText() == L.dotLarge and Gold(sizes[2]) and not Gold(sizes[1]) and not Gold(sizes[3]))
H.check("size_row_at_bottom", select(5, UI.sizeLabel:GetPoint()) < select(5, UI.settingsToggle:GetPoint()))
H.Click(sizes[3])
H.check("size_large_saved", C.Get("dotScale") == 1.25 and Gold(sizes[3]) and not Gold(sizes[2]))
H.Click(sizes[1])
H.check("size_small_saved", C.Get("dotScale") == 0.8 and Gold(sizes[1]))
H.Click(sizes[2])
H.check("size_normal_saved", C.Get("dotScale") == 1 and Gold(sizes[2]))
H.Click(UI.groupHeader); H.Click(UI.guildHeader)
H.check("size_row_when_folded", UI.sizeLabel:IsShown() and sizes[2]:IsShown())
H.Click(UI.groupHeader); H.Click(UI.guildHeader)
local help = UI.groupHelp
H.check("group_help_shown", help and help:IsShown() and help:GetText() == "(?)")
help._scripts.OnEnter(help)
local tipText = table.concat(GameTooltip._lines, "|")
H.check("group_help_tip", GameTooltip:GetOwner() == help and tipText:find(L.groupHelpShared, 1, true)
  and tipText:find(L.groupHelpOwn, 1, true))
help._scripts.OnLeave(help)
H.check("group_help_leaves", not GameTooltip:IsShown())
H.Click(help)
H.check("group_help_click_no_fold", not C.Get("foldGroup"))

-- UnrealWorld: every box grey, one reason line
H.loaded = { UnrealWorld = true }
ns, UI, C, L = Fresh(nil)
UI.Open({ expanded = true })
H.check("uw_greys_room_check", UI.roomCheck:IsEnabled() == false and UI.blockedText:GetText() == L.blocked:format("UnrealWorld"))
H.check("uw_group_section_reason_only", UI.roomsBlocked:IsShown() and not UI.groupSettingsToggle:IsShown()
  and not UI.roomCheck:IsShown() and UI.groupHeader:IsShown())
H.loaded = { GuildHelper = true, UnrealWorld = true }
ns, UI, C, L = Fresh(nil)
UI.Open({ expanded = true })
H.check("reasons_merged", UI.blockedText:GetText() == L.blocked:format("UnrealWorld"))
H.loaded = {}

-- a greyed box says which addon does the job instead, also on hover
H.loaded = { GuildHelper = true }
ns, UI, C, L = Fresh(nil)
UI.Open({ expanded = true })
H.check("blocked_copy", L.blocked:format("GuildHelper") == "GuildHelper 애드온이 대신 동작합니다")
local noop = function() end
GameTooltip._owner, GameTooltip._lines = nil, {}
;(UI.shareCheck._scripts.OnEnter or noop)(UI.shareCheck)
local tipBlocked = GameTooltip:GetOwner() == UI.shareCheck and GameTooltip._lines[1] == L.blocked:format("GuildHelper")
;(UI.shareCheck._scripts.OnLeave or noop)(UI.shareCheck)
GameTooltip._owner, GameTooltip._lines = nil, {}
;(UI.roomCheck._scripts.OnEnter or noop)(UI.roomCheck)
H.check("blocked_check_tooltip", tipBlocked and GameTooltip:GetOwner() == nil)
H.loaded = {}

H.done()
