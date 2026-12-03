dofile("tests/harness.lua")

H.mapNames[1429] = "엘윈 숲"
local refreshes
local ns, R, C, L, RC, code, chan

-- a fresh load with one connected room on channel 5
local function Connected()
  H.state.inInstance, H.state.map, H.state.x, H.state.y = false, 1429, 0.4, 0.5
  H.sendResult = true
  C_BattleNet = nil
  MiniGuildRadarDB = nil
  MiniGuildRadarCharDB = { welcomed = true }
  H.channels, H.channelCount, H.loaded = {}, 0, {}
  ns = H.Load(H.ALL)
  R, C, L, RC = ns.Room, ns.Core, ns.L, ns.RoomCode
  refreshes = 0
  local real = ns.UI.Refresh
  ns.UI.Refresh = function(...) refreshes = refreshes + 1; return real(...) end
  code = R.Create()
  chan = RC.Chan(code)
  H.channels[chan] = 5
  H.Advance(0.5)
end

local function Count(text)
  local n = 0
  for _, s in ipairs(H.sent) do
    if s[1] == "UnrealWorld" and s[3] == "CHANNEL" and s[4] == "5" and s[2] == text then n = n + 1 end
  end
  return n
end
local function CountWord(word)
  local n = 0
  for _, s in ipairs(H.sent) do if s[2]:sub(1, 2) == word then n = n + 1 end end
  return n
end
local function Hear(sender, text, opts)
  opts = opts or {}
  H.Fire("CHAT_MSG_ADDON", opts.prefix or "UnrealWorld", text, opts.kind or "CHANNEL", sender,
    opts.target or chan, nil, opts.localID or 5, opts.name or chan)
end
local function Find(name)
  for _, m in ipairs(R.Members(code)) do if m.name == name then return m end end
end

local HERE = "R1\t1429\t0.4000\t0.5000\tHUNTER\t20"

-- my position, sent right after connecting
Connected()
H.check("sends_position", Count(HERE) == 1 and Count("RH") == 1)

-- standing still: again after 60 s
H.Advance(2)
local still2 = Count(HERE)
H.Advance(56)
local still58 = Count(HERE)
H.Advance(2)
H.check("send_timing_still", still2 == 1 and still58 == 1 and Count(HERE) == 2)

-- moving: no sooner than 10 s after the last send
H.Advance(5)
H.state.x = 0.403
H.Advance(0.5)
local moved5 = CountWord("R1")
H.Advance(4.5)
H.check("send_timing_moved", moved5 == 2 and CountWord("R1") == 3
  and Count("R1\t1429\t0.4030\t0.5000\tHUNTER\t20") == 1)

-- a tiny move is not a move
H.state.x = 0.404
H.Advance(20)
H.check("send_timing_tiny_move", CountWord("R1") == 3)

-- states other than a place on the map
H.state.inInstance = true
H.Advance(2)
H.check("sends_instance", Count("R0\tHUNTER\t20\ti") == 1)
H.state.inInstance = false
R.SetState(code, "hide")
H.Advance(0.5)
H.check("sends_hidden", Count("R0\tHUNTER\t20\th") == 1)
H.state.map = nil
R.SetState(code, "online")
H.Advance(2)
H.check("sends_unknown", Count("R0\tHUNTER\t20\tu") == 1)
H.state.map = 1429
C_BattleNet = { GetAccountInfoByGUID = function() return { appearOffline = true } end }
H.Advance(6)
H.check("sends_appear_offline", Count("R0\tHUNTER\t20\th") == 2)
C_BattleNet = nil

-- the game holds a message back: retried 2 s later
MiniGuildRadarDB = nil
H.state.inInstance, H.state.map, H.state.x, H.state.y = false, 1429, 0.4, 0.5
ns = H.Load(H.ALL)
R, RC = ns.Room, ns.RoomCode
code = R.Create(); chan = RC.Chan(code)
H.channels[chan] = 5
H.sendResult = false
local ok = pcall(H.Advance, 1)
local none = #H.sent == 0
H.sendResult = true
H.Advance(2)
H.check("send_failure_retries", ok and none and Count("RH") == 1 and Count(HERE) == 1)

-- hearing a position
Connected()
Hear("가나 하나", "R1\t1429\t0.1000\t0.2000\tMAGE\t30")
local m = R.Members(code)[2]
H.check("receives_r1", m and m.name == "가나 하나" and m.class == "MAGE" and m.level == 30 and m.zone == "엘윈 숲"
  and m.state == "ok" and m.map == 1429 and m.x == 0.1 and m.y == 0.2 and R.List()[1].count == 2 and refreshes > 0)

Hear("다나 하나", "R0\tMAGE\t30\ti")
Hear("라나 하나", "R0\tWARRIOR\t12\th")
Hear("마나 하나", "R0\tWARRIOR\t12\tu")
H.check("receives_r0", Find("다나 하나").state == "instance" and Find("라나 하나").state == "hidden"
  and Find("마나 하나").state == "ok" and Find("마나 하나").zone == nil and R.List()[1].count == 5)
H.check("members_sorted", R.Members(code)[2].name == "가나 하나" and R.Members(code)[3].name == "다나 하나"
  and R.Members(code)[5].name == "마나 하나")

-- my own messages coming back
Hear("추적자 의문", "R1\t1429\t0.1000\t0.2000\tHUNTER\t20")
Hear("추적자 의문-서버", "R1\t1429\t0.1000\t0.2000\tHUNTER\t20")
H.check("own_echo_ignored", #R.Members(code) == 5 and R.Members(code)[1].me == true)

-- nonsense
local before = #R.Members(code)
local okAll = true
local function Try(...) okAll = pcall(Hear, ...) and okAll end
local long = "R1\t1429\t0.1000\t0.2000\tMAGE\t30"
long = long .. string.rep("x", 256 - #long)
Try("바나 하나", long)
Try("사나 하나", "R1\t1429\t1.5000\t0.2000\tMAGE\t30")
Try("아나 하나", "R1\t1429\t0.1000")
Try("자나 하나", "ZZ\t1\t2")
Try("차나 하나", "R1\t1429\t0.1000\t0.2000\tMAGE\t30", { prefix = "Other" })
Try("카나 하나", "R1\t1429\t0.1000\t0.2000\tMAGE\t30", { kind = "WHISPER" })
Try("타나 하나", "R1\t1429\t0.1000\t0.2000\tMAGE\t30", { localID = 9, name = "Trade", target = "Trade" })
Try(nil, "R1\t1429\t0.1000\t0.2000\tMAGE\t30")
H.check("malformed_ignored", okAll and #R.Members(code) == before)

-- someone says hello: I answer after a short random wait
Connected()
local r1, rn = CountWord("R1"), CountWord("RN")
Hear("가나 하나", "RH")
local nowR1 = CountWord("R1")
H.Advance(1)   -- 0.6 + 0.5 * 1.6 = 1.4 s
local at1 = CountWord("R1")
H.Advance(0.5)
H.check("rh_reply", nowR1 == r1 and at1 == r1 and CountWord("R1") == r1 + 1 and CountWord("RN") == rn + 1
  and Count("RN\t" .. C.Rooms()[1].nameAt .. "\t" .. C.Rooms()[1].name) == 1)

-- a new member: I answer with my place
Connected()
r1 = CountWord("R1")
Hear("가나 하나", "R1\t1429\t0.1000\t0.2000\tMAGE\t30")
local heardNow = CountWord("R1")
H.Advance(1.5)
H.check("new_member_reply", heardNow == r1 and CountWord("R1") == r1 + 1)

-- room names: the newest wins, cleaned
local oldAt = C.Rooms()[1].nameAt
Hear("가나 하나", "RN\t" .. (oldAt + 50) .. "\t새 방")
local renamed = C.Rooms()[1].name == "새 방" and C.Rooms()[1].nameAt == oldAt + 50
Hear("가나 하나", "RN\t" .. (oldAt + 10) .. "\t옛 방")
H.check("rn_newest_wins", renamed and C.Rooms()[1].name == "새 방" and R.List()[1].name == "새 방")
Hear("가나 하나", "RN\t" .. (oldAt + 60) .. "\t나쁜|이름\1")
H.check("rn_name_cleaned", C.Rooms()[1].name == "나쁜이름")

-- review #3: a name time from the future cannot lock the room name
local nameNow = C.Rooms()[1].name
local okFuture = pcall(Hear, "가나 하나", "RN\t" .. (H.serverTime + 100000) .. "\t미래 방")
local okHuge = pcall(Hear, "가나 하나", "RN\t" .. string.rep("9", 40) .. "\t무한 방")
H.check("rn_future_ignored", okFuture and okHuge and C.Rooms()[1].name == nameNow)

-- goodbye
H.check("rb_before", R.List()[1].count == 2)
Hear("가나 하나", "RB")
H.check("rb_removes", Find("가나 하나") == nil and R.List()[1].count == 1)

-- members age out
Connected()
Hear("가나 하나", "R1\t1429\t0.1000\t0.2000\tMAGE\t30")
H.Advance(151)
H.check("members_age_gone", Find("가나 하나") == nil and R.List()[1].count == 1
  and R.rooms[code].members["가나 하나"] ~= nil)
H.Advance(455)
H.check("members_age_forgotten", R.rooms[code].members["가나 하나"] == nil)
R.rooms[code].replyAt = nil
Hear("가나 하나", "R1\t1429\t0.1000\t0.2000\tMAGE\t30")
H.check("members_age_new_again", R.rooms[code].replyAt ~= nil and Find("가나 하나") ~= nil)

-- joining is announced in chat only once the room has settled
Connected()
H.Advance(4)
Hear("다라 하나", "R1\t1429\t0.1000\t0.2000\tMAGE\t30")
local quiet = #H.chatLines == 0
H.Advance(7)
Hear("가나 하나", "R1\t1429\t0.1000\t0.2000\tMAGE\t30")
local want = L.roomJoinedChat:format("가나 하나", L.roomDefaultName:format("추적자 의문"))
local found = false
for _, line in ipairs(H.chatLines) do if line:find(want, 1, true) then found = true end end
H.check("announce_after_settle", quiet and found and #H.chatLines == 1)

-- me, first
local me = R.Members(code)[1]
H.check("members_me_first", me.me == true and me.name == "추적자 의문" and me.class == "HUNTER" and me.level == 20
  and me.state == "ok" and me.zone == "엘윈 숲")
H.state.inInstance = true
H.check("members_me_instance", R.Members(code)[1].state == "instance")
H.state.inInstance = false

H.done()
