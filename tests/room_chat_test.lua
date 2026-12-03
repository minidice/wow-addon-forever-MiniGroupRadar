dofile("tests/harness.lua")

local VALID = "23456789ABCDEFGR"
local function Fresh(opts)
  opts = opts or {}
  MiniGuildRadarDB = opts.db
  MiniGuildRadarCharDB = { welcomed = true }
  H.channels, H.channelCount, H.loaded = {}, 0, opts.loaded or {}
  local ns = H.Load(H.ALL)
  return ns, ns.Room, ns.UI, ns.L, ns.RoomCode
end

local LINKED = { "SAY", "YELL", "WHISPER", "WHISPER_INFORM", "BN_WHISPER", "BN_WHISPER_INFORM", "PARTY",
  "PARTY_LEADER", "RAID", "RAID_LEADER", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER", "GUILD", "OFFICER", "CHANNEL",
  "COMMUNITIES_CHANNEL" }
local QUIET = { "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER", "CHAT_MSG_CHANNEL_JOIN",
  "CHAT_MSG_CHANNEL_LEAVE", "CHAT_MSG_CHANNEL_LIST" }

-- runs every filter of an event like the chat frame: the first true hides; a new text is passed on
local function Filter(event, ...)
  local args = { ... }
  for _, fn in ipairs(H.filters[event] or {}) do
    local res = { fn(nil, event, unpack(args)) }
    if res[1] then return true end
    if res[2] ~= nil then args = { select(2, unpack(res)) } end
  end
  return false, unpack(args)
end
local function Notice(event, kind, chanName)
  return Filter(event, kind, "", "", "1. " .. chanName, "", "", 0, 1, chanName)
end

-- invite: opens the chat box with the code in it
local ns, R, UI, L, RC = Fresh()
local code = R.Create()
R.Invite(code)
H.check("invite_opens_chat", H.chatOpened == L.roomInviteText:format(R.Pretty(code)))

-- codes in chat become links
local all = true
for _, e in ipairs(LINKED) do all = all and H.filters["CHAT_MSG_" .. e] ~= nil and #H.filters["CHAT_MSG_" .. e] > 0 end
H.check("linkify_events", all)

local link = "|Haddon:MiniGuildRadar:room:" .. VALID .. "|h[" .. L.roomLink:format("UW-2345-6789-ABCD-EFGR") .. "]|h"
local hide, text, sender = Filter("CHAT_MSG_SAY", "들어와 uw-2345-6789-abcd-efgr ㅎ", "가나 하나")
H.check("linkify_code", hide == false and text:find(link, 1, true) ~= nil and text:sub(1, 10) == "들어와 "
  and text:sub(-4) == " ㅎ" and sender == "가나 하나")
hide, text = Filter("CHAT_MSG_GUILD", "UW23456789ABCDEFGR")
H.check("linkify_bare_code", text:find(link, 1, true) ~= nil)

-- a typo or no code: left alone
local typo = "uw-2345-6789-abcd-efgs 이거"
local res = { H.filters.CHAT_MSG_SAY[1](nil, "CHAT_MSG_SAY", typo) }
local res2 = { H.filters.CHAT_MSG_SAY[1](nil, "CHAT_MSG_SAY", "안녕하세요") }
H.check("linkify_leaves_others", res[1] == false and res[2] == nil and res2[1] == false and res2[2] == nil)

-- clicking a room link fills the popup's code box
local cb = H.callbacks.SetItemRef and H.callbacks.SetItemRef[1]
H.check("link_callback_registered", cb ~= nil)
UI.Close()
cb(nil, "addon:MiniGuildRadar:room:" .. VALID)
H.check("link_click_fills_code", UI.frame:IsShown() and UI.codeEdit:GetText() == "UW-2345-6789-ABCD-EFGR"
  and UI.codeEdit:HasFocus())
UI.Close()
UI.codeEdit:SetText("")
cb(nil, "item:123")
cb(nil, "addon:MiniGuildRadar:room:23456789ABCDEFGS")
H.check("link_click_others_ignored", not UI.frame:IsShown() and UI.codeEdit:GetText() == "")

-- the game's notices about room channels stay out of chat
local quiet = true
for _, e in ipairs(QUIET) do
  quiet = quiet and Notice(e, "YOU_JOINED", "UW23456789") == true and Notice(e, "YOU_JOINED", "General") == false
end
H.check("quiet_notices", quiet)

-- the game's password prompt for our own channel is closed
ns, R, UI, L, RC = Fresh({ db = { rooms = { { code = VALID } } } })
local function Hidden()
  for _, p in ipairs(H.popups) do if p[1] == "hide" then return true end end
  return false
end
StaticPopup_Show("CHAT_CHANNEL_PASSWORD", "UW23456789")
local ours = Hidden()
H.popups = {}
StaticPopup_Show("CHAT_CHANNEL_PASSWORD", "UWAAAAAAAA")
StaticPopup_Show("DELETE_ITEM", "UW23456789")
H.check("password_popup_hidden", ours and not Hidden())
local wrong = false
for _, fn in ipairs(H.filters.CHAT_MSG_CHANNEL_NOTICE) do
  if fn(nil, "CHAT_MSG_CHANNEL_NOTICE", "WRONG_PASSWORD", "", "", "UW23456789", "", "", 0, 0, "UW23456789") then wrong = true end
end
H.check("wrong_password_notice_hidden", wrong)

-- UnrealWorld does the rooms: hands off
ns, R, UI, L, RC = Fresh({ db = { rooms = { { code = VALID } } }, loaded = { UnrealWorld = true } })
res = { H.filters.CHAT_MSG_SAY[1](nil, "CHAT_MSG_SAY", "들어와 uw-2345-6789-abcd-efgr") }
H.callbacks.SetItemRef[1](nil, "addon:MiniGuildRadar:room:" .. VALID)
StaticPopup_Show("CHAT_CHANNEL_PASSWORD", "UW23456789")
H.check("blocked_chat_off", res[1] == false and res[2] == nil and not (UI.frame and UI.frame:IsShown())
  and not Hidden() and Notice("CHAT_MSG_CHANNEL_NOTICE", "YOU_JOINED", "UW23456789") == false)

H.done()
