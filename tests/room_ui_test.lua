dofile("tests/harness.lua")

-- A fake ns.Room with the interface the Room plan will implement.
local calls, rooms, members
local function FakeRoom()
  calls = {}
  local R = { MAX = 5 }
  local function Rec(name, ...) calls[#calls + 1] = { name, ... } end
  R.List = function() Rec("List"); return rooms end
  R.Members = function(code) return members[code] or {} end
  R.Create = function() Rec("Create"); return "NEWC" end
  R.Join = function(text)
    Rec("Join", text)
    if text == "bad" then return nil, "잘못된 코드" end
    return "ABCD"
  end
  R.Leave = function(code)
    Rec("Leave", code)
    for i, r in ipairs(rooms) do if r.code == code then table.remove(rooms, i) break end end
  end
  R.Rename = function(code, name) Rec("Rename", code, name) end
  R.SetState = function(code, v)
    Rec("SetState", code, v)
    for _, r in ipairs(rooms) do if r.code == code then r.mine = v end end
  end
  R.Invite = function(code) Rec("Invite", code) end
  R.Pretty = function(code) return "PRETTY-" .. code end
  return R
end
local function Called(name)
  for _, c in ipairs(calls) do if c[1] == name then return c end end
end
local function Count(name)
  local n = 0
  for _, c in ipairs(calls) do if c[1] == name then n = n + 1 end end
  return n
end
local function Room(code, name, state, count, hide)
  return { code = code, name = name, state = state or "on", count = count or 1, hide = hide,
    mine = hide and "hide" or "online" }
end

local function Fresh(withRoom)
  MiniGuildRadarCharDB = { welcomed = true }
  local ns = H.Load(H.NO_ROOM, { Room = withRoom and FakeRoom() or nil })
  return ns, ns.UI, ns.Core, ns.L
end

-- no Room module yet: the window still works and shows no room widgets
rooms, members = {}, {}
local ns, UI, C, L = Fresh(false)
UI.Open(); UI.Refresh(); UI.Close(); UI.Open({ expanded = true })
H.check("no_room_module_is_safe", UI.frame:IsShown() and not UI.createBtn:IsShown() and not UI.codeEdit:IsShown()
  and not UI.roomsBlocked:IsShown())

-- a half-loaded or broken Room module must not take the settings section down with it
MiniGuildRadarCharDB = { welcomed = true }
ns = H.Load(H.NO_ROOM, { Room = {} })
UI = ns.UI
UI.Open({ expanded = true })
H.check("half_loaded_room_is_safe", not UI.createBtn:IsShown() and UI.shareCheck:IsShown())
ns.Room = { MAX = 5, List = function() error("room bug") end }
local ok = pcall(UI.Refresh)
H.check("broken_room_keeps_settings", ok and UI.shareCheck:IsShown() and UI.settingsToggle:IsShown()
  and not UI.createBtn:IsShown())

-- rows follow Room.List()
rooms = { Room("AAAA", "우리방", "on", 3), Room("BBBB", "레이드팟", "joining", 5), Room("CCCC", "옛방", "fail", 0) }
members = {
  AAAA = {
    { name = "가나", class = "HUNTER", zone = "엘윈 숲", state = "ok" },
    { name = "다라", class = "MAGE", state = "instance" },
    { name = "마바", class = "WARRIOR", state = "hidden" },
  },
  BBBB = { { name = "사아", class = "MAGE", zone = "서부 몰락지대", state = "ok" } },
}
ns, UI, C, L = Fresh(true)
UI.Open()
local rows = UI.roomRows
H.check("rows_match_list", rows[1]:IsShown() and rows[2]:IsShown() and rows[3]:IsShown()
  and rows[1].name:GetText() == "우리방" and rows[2].name:GetText() == "레이드팟"
  and rows[1].count:GetText() == "3" and rows[2].count:GetText() == "5" and rows[1].code == "AAAA")
H.check("row_dots_differ", rows[1].dot:GetTexture() ~= rows[2].dot:GetTexture()
  and rows[2].dot:GetTexture() ~= rows[3].dot:GetTexture() and rows[1].dot:GetTexture() ~= rows[3].dot:GetTexture())
-- create / join sits in its own fold, below the rooms and above settings, closed when the window opens
H.check("create_fold_collapsed", UI.roomToggle:IsShown() and UI.roomToggle:GetText():find(L.roomSection, 1, true)
  and not UI.createBtn:IsShown() and not UI.codeEdit:IsShown() and not UI.joinBtn:IsShown())
H.check("create_fold_below_rows", select(5, UI.roomToggle:GetPoint()) < select(5, rows[3]:GetPoint())
  and select(5, UI.roomToggle:GetPoint()) > select(5, UI.settingsToggle:GetPoint()))
H.Click(UI.roomToggle)
H.check("create_row_shown", UI.createBtn:IsShown() and UI.codeEdit:IsShown() and UI.joinBtn:IsShown())
H.check("rooms_above_settings", select(5, rows[3]:GetPoint()) > select(5, UI.settingsToggle:GetPoint()))

-- fewer rooms later: extra rows hide
table.remove(rooms, 3)
UI.Refresh()
H.check("extra_rows_hidden", rows[2]:IsShown() and not (rows[3] and rows[3]:IsShown()))

-- five rooms: create/join row hides
rooms = { Room("A1", "1"), Room("A2", "2"), Room("A3", "3"), Room("A4", "4"), Room("A5", "5") }
UI.Refresh()
H.check("full_hides_create_row", not UI.createBtn:IsShown() and not UI.codeEdit:IsShown() and not UI.joinBtn:IsShown()
  and not UI.roomToggle:IsShown())
table.remove(rooms, 5)
UI.Refresh()
H.check("four_shows_create_row", UI.createBtn:IsShown() and UI.codeEdit:IsShown())

-- create / join
H.Click(UI.createBtn)
H.check("create_calls_room", Called("Create") ~= nil)
UI.codeEdit:SetText("   ")
UI.codeEdit._scripts.OnEnterPressed(UI.codeEdit)
H.check("join_ignores_empty", Called("Join") == nil)
UI.codeEdit:SetText(" ab-cd ")
H.Click(UI.joinBtn)
local j = Called("Join")
H.check("join_trims", j ~= nil and j[2] == "ab-cd")
H.check("join_success_clears", UI.codeEdit:GetText() == "")
UI.codeEdit:SetText("bad")
UI.codeEdit._scripts.OnEnterPressed(UI.codeEdit)
H.check("join_error_keeps_text", UI.status:IsShown() and UI.status:GetText() == "잘못된 코드"
  and UI.codeEdit:GetText() == "bad")
UI.codeEdit:SetText("good")
UI.codeEdit._scripts.OnEnterPressed(UI.codeEdit)
H.check("success_clears_status", not UI.status:IsShown())

-- row click opens the room's details right below it
rooms = { Room("AAAA", "우리방", "on", 3), Room("BBBB", "레이드팟", "on", 1, true) }
UI.Refresh()
H.Click(rows[1])
local d = UI.detail
H.check("row_click_expands_detail", UI.openCode == "AAAA" and d:IsShown())
H.check("member_lines", d.members[1]:IsShown() and d.members[3]:IsShown()
  and not (d.members[4] and d.members[4]:IsShown())
  and d.members[1].name:GetText() == "가나" and d.members[1].where:GetText() == "엘윈 숲"
  and d.members[2].where:GetText() == L.memberInstance and d.members[3].where:GetText() == L.memberHidden)
H.check("detail_between_rows", select(5, d:GetPoint()) < select(5, rows[1]:GetPoint())
  and select(5, d:GetPoint()) > select(5, rows[2]:GetPoint()))
-- my status in this group: its own fold, closed, the current status in its title
local radio = d.stateRadios
local function RadiosShown()
  return radio.online:IsShown() or radio.hide:IsShown() or radio.off:IsShown() or radio.online.label:IsShown()
end
H.check("state_fold_collapsed", d.stateToggle:IsShown()
  and d.stateToggle:GetText():find(L.myState:format(L.stateOnline), 1, true) and not RadiosShown())
H.check("state_fold_below_members", select(5, d.stateToggle:GetPoint()) < select(5, d.members[3]:GetPoint())
  and select(5, d.stateToggle:GetPoint()) > select(5, d.manageToggle:GetPoint()))
H.Click(d.stateToggle)
H.check("state_fold_opens", radio.online:IsShown() and radio.hide:IsShown() and radio.off:IsShown()
  and radio.online:GetChecked() and not radio.hide:GetChecked() and not radio.off:GetChecked()
  and radio.online.label:GetText() == L.stateOnline and radio.hide.label:GetText() == L.stateHide
  and radio.off.label:GetText() == L.stateOff)
H.Click(radio.hide)
local st = Called("SetState")
H.check("state_radio_calls_room", st and st[2] == "AAAA" and st[3] == "hide" and radio.hide:GetChecked()
  and not radio.online:GetChecked() and d.stateToggle:GetText():find(L.myState:format(L.stateHide), 1, true))
H.Click(radio.hide)   -- clicking the chosen one keeps it chosen
H.check("state_radio_stays", radio.hide:GetChecked() and not radio.online:GetChecked())

-- "all groups offline": the radios only look off (grey) and keep their choice; they can still be changed
C.Set("roomJoin", false)
UI.Refresh()
H.check("state_all_off_looks_off", radio.online:IsEnabled() and radio.hide:IsEnabled() and radio.off:IsEnabled()
  and select(1, radio.hide.label:GetTextColor()) < 0.6
  and radio.hide:GetChecked() and d.stateToggle:GetText():find(L.myState:format(L.stateAllOff), 1, true))
calls = {}
H.Click(radio.off)
st = Called("SetState")
H.check("state_all_off_changes_ahead", st and st[2] == "AAAA" and st[3] == "off" and radio.off:GetChecked()
  and not radio.hide:GetChecked() and select(1, radio.off.label:GetTextColor()) < 0.6)
H.Click(radio.hide)
C.Set("roomJoin", true)
UI.Refresh()
H.check("state_all_on_enabled", radio.hide:IsEnabled() and radio.hide:GetChecked()
  and select(1, radio.hide.label:GetTextColor()) == 1)
rooms[1].mine = "online"
H.Click(rows[1])
H.Click(rows[1])
H.check("state_fold_resets_per_room", not RadiosShown())

-- the room's actions sit in their own fold under the members, closed by default
local function ActionsShown()
  return d.inviteBtn:IsShown() or d.copyBtn:IsShown() or d.renameBtn:IsShown() or d.leaveBtn:IsShown()
end
H.check("manage_fold_collapsed", d.manageToggle:IsShown() and d.manageToggle:GetText():find(L.roomManage, 1, true)
  and not ActionsShown() and d.members[1]:IsShown())
H.check("manage_fold_below_members", select(5, d.manageToggle:GetPoint()) < select(5, d.members[3]:GetPoint()))
H.Click(d.manageToggle)
H.check("manage_fold_opens", d.inviteBtn:IsShown() and d.copyBtn:IsShown() and d.renameBtn:IsShown()
  and d.leaveBtn:IsShown() and d.hideCheck == nil)
H.Click(rows[2])
H.check("manage_fold_resets_per_room", UI.openCode == "BBBB" and not ActionsShown())
H.Click(rows[1])
H.Click(d.manageToggle)
UI.Close()
UI.Open()
H.Click(rows[1])
H.check("manage_fold_resets_on_open", UI.openCode == "AAAA" and not ActionsShown())
H.Click(d.manageToggle)
H.Click(d.manageToggle)
H.check("manage_fold_closes", not ActionsShown())
H.Click(rows[2])
H.Click(d.stateToggle)
H.check("other_row_switches", UI.openCode == "BBBB" and d.stateRadios.hide:GetChecked() == true
  and d.members[1].name:GetText() == "사아" and not d.members[2]:IsShown())
H.Click(rows[2])
H.check("same_row_collapses", UI.openCode == nil and not d:IsShown())

-- detail buttons talk to Room
H.Click(rows[1])
H.Click(d.manageToggle)
H.Click(d.inviteBtn)
H.check("invite_calls_room", Called("Invite") and Called("Invite")[2] == "AAAA")
H.Click(d.copyBtn)
H.check("copy_shows_code", d.copyEdit:IsShown() and d.copyEdit:GetText() == "PRETTY-AAAA" and d.copyEdit._highlighted
  and d.copyHint:IsShown() and d.copyHint:GetText() == L.roomCopyHint)
d.copyEdit._scripts.OnEscapePressed(d.copyEdit)
H.check("copy_closes", not d.copyEdit:IsShown() and d.copyBtn:IsShown())
H.Click(d.renameBtn)
H.check("rename_opens", d.renameEdit:IsShown() and d.renameEdit:GetText() == "우리방")
d.renameEdit:SetText("새이름")
d.renameEdit._scripts.OnEscapePressed(d.renameEdit)
H.check("rename_escape_cancels", Called("Rename") == nil and not d.renameEdit:IsShown())
H.Click(d.renameBtn)
d.renameEdit:SetText("새이름")
d.renameEdit._scripts.OnEnterPressed(d.renameEdit)
local rn = Called("Rename")
H.check("rename_calls_room", rn and rn[2] == "AAAA" and rn[3] == "새이름" and not d.renameEdit:IsShown())
H.Click(d.leaveBtn)
H.check("leave_calls_room", Called("Leave") and Called("Leave")[2] == "AAAA" and UI.openCode == nil)

-- the open room vanishing from the list closes its details
H.Click(rows[1])
H.check("open_bbbb", UI.openCode == "BBBB")
rooms = {}
UI.Refresh()
H.check("vanished_room_closes", UI.openCode == nil and not d:IsShown())

-- the fold: open by itself with no rooms, closed again on every new open, can be closed by hand
UI.Close()
UI.Open()
H.check("create_fold_open_when_empty", UI.createBtn:IsShown() and UI.codeEdit:IsShown())
H.Click(UI.roomToggle)
H.check("create_fold_closes_by_hand", not UI.createBtn:IsShown())
rooms = { Room("AAAA", "우리방") }
H.Click(UI.roomToggle)
UI.Close()
UI.Open()
H.check("create_fold_closed_on_open", not UI.createBtn:IsShown() and UI.roomToggle:IsShown())

-- Refresh while closed does not touch Room
UI.Close()
calls = {}
UI.Refresh()
H.check("refresh_while_closed_is_noop", Count("List") == 0)

-- UnrealWorld handles rooms: our room area is replaced by the reason
H.loaded = { UnrealWorld = true }
rooms = { Room("AAAA", "우리방") }
ns, UI, C, L = Fresh(true)
UI.Open()
H.check("uw_replaces_room_area", not UI.createBtn:IsShown() and not UI.codeEdit:IsShown()
  and not (UI.roomRows[1] and UI.roomRows[1]:IsShown())
  and UI.roomsBlocked:IsShown() and UI.roomsBlocked:GetText() == L.blocked:format("UnrealWorld"))
H.loaded = {}

-- a failed room says why when opened
rooms = { Room("FFFF", "망한방", "fail", 0), Room("OOOO", "좋은방", "on", 1) }
rooms[1].why = "채널 가득"
members = {}
ns, UI, C, L = Fresh(true)
UI.Open()
H.Click(UI.roomRows[1])
H.check("fail_reason_shown", UI.detail:IsShown() and UI.detail.why:IsShown() and UI.detail.why:GetText() == "채널 가득")
H.Click(UI.roomRows[2])
H.check("fail_reason_hidden_on", UI.detail:IsShown() and not UI.detail.why:IsShown())

-- a room code from a chat link
UI.Close()
UI.OpenWithCode("23456789ABCDEFGR")
H.check("open_with_code", UI.frame:IsShown() and UI.codeEdit:GetText() == "PRETTY-23456789ABCDEFGR" and UI.codeEdit:HasFocus()
  and UI.codeEdit:IsShown() and UI.joinBtn:IsShown())

-- review #2: a link to a room I'm already in opens that room
UI.codeEdit:SetText("")
UI.codeEdit:ClearFocus()
UI.OpenWithCode("OOOO")
H.check("open_with_code_saved", UI.openCode == "OOOO" and UI.detail:IsShown() and not UI.codeEdit:HasFocus()
  and UI.codeEdit:GetText() == "")

-- review #2: a link while five rooms are full says so and grabs no focus
rooms = { Room("A1", "1"), Room("A2", "2"), Room("A3", "3"), Room("A4", "4"), Room("A5", "5") }
UI.Close()
UI.OpenWithCode("23456789ABCDEFGR")
H.check("open_with_code_full", UI.frame:IsShown() and not UI.codeEdit:HasFocus() and UI.status:IsShown()
  and UI.status:GetText() == L.errMax:format(5))

-- a character that stays out of rooms: rows grey
rooms = { Room("OFFF", "쉬는방", "off", 0), Room("OOOO", "좋은방", "on", 1) }
UI.Refresh()
local r1, r2 = UI.roomRows[1], UI.roomRows[2]
H.check("off_rows_grey", (r1.name:GetTextColor()) < 0.7 and r1.dot:IsDesaturated()
  and (r2.name:GetTextColor()) >= 0.7 and not r2.dot:IsDesaturated())

H.done()
