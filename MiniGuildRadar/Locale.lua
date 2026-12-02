-- Text for every screen string. enUS is the base; koKR overrides it.
local _, ns = ...

local L = {
  title = "MiniGuildRadar",
  welcome = "Your location is shared with your guild. Uncheck below if you don't want that.",
  settings = "Settings",
  optShare = "Share my location with my guild",
  optShow = "Show guild members on the map",
  blocked = "Disabled: %s is enabled",
  roomCreate = "Create room",
  roomJoin = "Join",
  roomCodeHint = "Room code",
  roomInvite = "Invite in chat",
  roomCopy = "Copy code",
  roomCopyHint = "Press Ctrl+C to copy",
  roomRename = "Rename",
  roomLeave = "Leave",
  roomHide = "Hide my location in this room",
  memberInstance = "In instance",
  memberHidden = "Hidden",
  tipShareOn = "Guild sharing: on",
  tipShareOff = "Guild sharing: off",
  tipRooms = "Rooms: %d/%d",
  tipHint = "Click: open/close · Drag: move",
  resetDone = "Window and minimap button positions reset.",
}

if GetLocale() == "koKR" then
  local ko = {
    title = "MiniGuildRadar",
    welcome = "내 위치가 길드원에게 공유됩니다. 원치 않으면 아래 체크를 해제하세요.",
    settings = "설정",
    optShare = "내 위치를 길드원에게 공유",
    optShow = "길드원 위치 지도에 표시",
    blocked = "%s 애드온이 켜져 있어 비활성",
    roomCreate = "방 만들기",
    roomJoin = "입장",
    roomCodeHint = "방 코드",
    roomInvite = "채팅으로 초대",
    roomCopy = "코드 복사",
    roomCopyHint = "Ctrl+C로 복사",
    roomRename = "이름 변경",
    roomLeave = "나가기",
    roomHide = "이 방에 내 위치 숨기기",
    memberInstance = "던전 중",
    memberHidden = "숨김",
    tipShareOn = "길드 공유: 켜짐",
    tipShareOff = "길드 공유: 꺼짐",
    tipRooms = "방: %d/%d",
    tipHint = "클릭: 창 열기/닫기 · 드래그: 이동",
    resetDone = "창과 미니맵 버튼 위치를 초기화했습니다.",
  }
  for k, v in pairs(ko) do L[k] = v end
end

ns.L = L
