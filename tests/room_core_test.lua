dofile("tests/harness.lua")

local refreshes
local function Fresh(opts)
  opts = opts or {}
  MiniGuildRadarDB = opts.db
  MiniGuildRadarCharDB = opts.char or { welcomed = true }
  H.channels = opts.channels or {}
  H.channelCount = opts.channelCount or 0
  H.loaded = opts.loaded or {}
  local ns = H.Load(H.ALL)
  refreshes = 0
  local real = ns.UI.Refresh
  ns.UI.Refresh = function(...) refreshes = refreshes + 1; return real(...) end
  return ns, ns.Room, ns.Core, ns.L, ns.RoomCode
end

local function Sent(text, target)
  for _, s in ipairs(H.sent) do
    if s[1] == "UnrealWorld" and s[2] == text and s[3] == "CHANNEL" and (target == nil or s[4] == target) then return true end
  end
  return false
end
local function Notice(kind, chan, num)
  H.Fire("CHAT_MSG_CHANNEL_NOTICE", kind, "", "", (num or 0) .. ". " .. chan, "", "", 0, num or 0, chan)
end
local function Left(chan)
  for _, c in ipairs(H.left) do if c == chan then return true end end
  return false
end

local ns, R, C, L, RC = Fresh()
local A = RC.NewCode(function() return 1 end)
local B = RC.NewCode(function() return 2 end)
local VALID = "23456789ABCDEFGR"

-- create: saved with a default name, joining its channel
local code = R.Create()
local chan, pass = RC.Chan(code)
H.check("create_returns_code", type(code) == "string" and RC.Parse(code) == code)
H.check("create_saved", C.Rooms()[1].code == code and C.Rooms()[1].name == L.roomDefaultName:format("추적자 의문")
  and C.Rooms()[1].nameAt == H.serverTime)
H.check("create_joins_channel", H.joined[1] and H.joined[1][1] == chan and H.joined[1][2] == pass)
H.check("create_listed_joining", R.List()[1].state == "joining" and R.List()[1].count == 0
  and R.List()[1].name == L.roomDefaultName:format("추적자 의문"))
H.check("create_refreshes_ui", refreshes > 0)

-- connected when the channel has a number
H.channels[chan] = 5
H.Advance(0.5)
H.check("connects_on_channel_number", R.List()[1].state == "on" and Sent("RH", "5") and R.List()[1].count == 1)

-- connected on the YOU_JOINED notice
ns, R, C, L, RC = Fresh()
code = R.Create(); chan = RC.Chan(code)
H.channels[chan] = 6
Notice("YOU_JOINED", chan, 6)
H.check("connects_on_notice", R.List()[1].state == "on")

-- three tries 8 s apart, then failed
ns, R, C, L, RC = Fresh()
code = R.Create()
H.Advance(8.5)
H.check("retry_2", #H.joined == 2)
H.Advance(8.5)
H.check("retry_3", #H.joined == 3)
H.Advance(8.5)
H.check("retries_then_fails", R.List()[1].state == "fail" and R.List()[1].why == L.failUnknown and #H.joined == 3)
ns, R, C, L, RC = Fresh({ channelCount = 10 })
R.Create()
H.Advance(26)
H.check("fail_full", R.List()[1].state == "fail" and R.List()[1].why == L.failFull)

-- the game's notices
ns, R, C, L, RC = Fresh()
code = R.Create(); chan = RC.Chan(code)
Notice("WRONG_PASSWORD", chan)
H.check("fail_password", R.List()[1].state == "fail" and R.List()[1].why == L.failPassword)
local code2 = R.Join(VALID)
Notice("BANNED", (RC.Chan(VALID)))
H.check("fail_banned", R.List()[2].state == "fail" and R.List()[2].why == L.failBanned)

-- join: bad input
ns, R, C, L, RC = Fresh()
local c, err = R.Join("2345")
H.check("join_short", c == nil and err == L.errShort:format(4))
c, err = R.Join("")
H.check("join_empty", c == nil and err == L.errEmpty)
c, err = R.Join("23456789ABCDEFGS")
H.check("join_typo", c == nil and err == L.errTypo)
c, err = R.Join("23456789ABCDEFGRR")
H.check("join_long", c == nil and err == L.errLong:format(17))
c, err = R.Join("0000111100001111")
H.check("join_bad", c == nil and err == L.errBad)
H.check("join_errors_change_nothing", #C.Rooms() == 0 and #H.joined == 0)

-- join: valid, unnamed until someone names it
c = R.Join("uw-2345-6789-abcd-efgr")
H.check("join_valid", c == VALID and C.Rooms()[1].code == VALID and C.Rooms()[1].name == nil
  and R.List()[1].name == L.roomUnnamed:format("2345"))

-- joining a failed room again restarts it
Notice("WRONG_PASSWORD", (RC.Chan(VALID)))
local joins = #H.joined
c = R.Join(VALID)
H.check("join_again_restarts_failed", c == VALID and #C.Rooms() == 1 and R.List()[1].state == "joining"
  and #H.joined == joins + 1)

-- at most five rooms
ns, R, C, L, RC = Fresh()
for _ = 1, 5 do R.Create() end
local five = #C.Rooms()
c, err = R.Create()
local c2, err2 = R.Join(VALID)
H.check("max_rooms", five == 5 and c == nil and err == L.errMax:format(5) and c2 == nil and err2 == L.errMax:format(5)
  and #C.Rooms() == 5)

-- leave
ns, R, C, L, RC = Fresh()
code = R.Create(); chan = RC.Chan(code)
H.channels[chan] = 5
H.Advance(0.5)
R.Leave(code)
H.check("leave", Sent("RB", "5") and Left(chan) and #C.Rooms() == 0 and #R.List() == 0)
joins = #H.joined
Notice("YOU_LEFT", chan)
H.Advance(20)
H.check("left_room_stays_gone", #H.joined == joins and #R.List() == 0)

-- leaving by hand / kicked: rejoin
ns, R, C, L, RC = Fresh()
code = R.Create(); chan = RC.Chan(code)
H.channels[chan] = 5
H.Advance(0.5)
H.channels[chan] = nil
Notice("YOU_LEFT", chan)
H.check("you_left_rejoining", R.List()[1].state == "joining")
joins = #H.joined
H.Advance(8.5)
H.check("you_left_rejoins", #H.joined == joins + 1)

-- rename
ns, R, C, L, RC = Fresh()
code = R.Create(); chan = RC.Chan(code)
H.channels[chan] = 5
H.Advance(0.5)
H.serverTime = H.serverTime + 100
R.Rename(code, " 새 이름 ")
H.check("rename", C.Rooms()[1].name == "새 이름" and C.Rooms()[1].nameAt == H.serverTime
  and Sent("RN\t" .. H.serverTime .. "\t새 이름", "5"))
local sends = #H.sent
R.Rename(code, "   ")
R.Rename(code, "새 이름")
H.check("rename_noop", #H.sent == sends and C.Rooms()[1].name == "새 이름")

-- my status in one group, per character: online (default) / hide / off
H.check("state_default_online", R.List()[1].mine == "online" and R.State(code) == "online")
R.SetState(code, "hide")
H.check("set_state_hide", C.Get("roomState")[code] == "hide" and R.List()[1].mine == "hide"
  and R.List()[1].hide == true and R.List()[1].state == "on")
R.SetState(code, "online")
H.check("set_state_online", C.Get("roomState")[code] == nil and R.List()[1].mine == "online" and not R.List()[1].hide)
R.SetState(code, "hide")
local sharedDB = MiniGuildRadarDB
ns, R, C, L, RC = Fresh({ db = sharedDB })   -- another character on the same account
H.check("state_per_character", R.List()[1].code == code and R.List()[1].mine == "online")

-- off in one group: leaves only that group's channel
ns, R, C, L, RC = Fresh()
H.Fire("PLAYER_ENTERING_WORLD")
code = R.Create(); chan = RC.Chan(code)
local other = R.Join(VALID)
local chanV = RC.Chan(VALID)
H.channels[chan], H.channels[chanV] = 5, 6
H.Advance(0.5)
R.SetState(code, "off")
H.check("set_state_off", Sent("RB", "5") and Left(chan) and not Left(chanV) and R.List()[1].state == "off"
  and R.List()[1].mine == "off" and R.List()[1].count == 0 and R.List()[2].state == "on" and #C.Rooms() == 2)
joins = #H.joined
H.Advance(30)
H.check("state_off_stays_out", #H.joined == joins)
R.SetState(code, "online")
H.Advance(0.5)
H.check("state_online_rejoins", #H.joined == joins + 1 and R.List()[1].state ~= "off")

-- "all groups offline" keeps each group's own status and gives it back
R.SetState(code, "hide")
R.SetState(VALID, "off")
C.Set("roomJoin", false)
H.check("all_off_keeps_states", R.List()[1].state == "off" and R.List()[1].mine == "hide"
  and R.List()[2].mine == "off")
joins = #H.joined
C.Set("roomJoin", true)
H.Advance(2)
H.check("all_on_restores_states", #H.joined == joins + 1 and H.joined[#H.joined][1] == chan
  and R.List()[1].mine == "hide" and R.List()[2].state == "off")

-- a status changed while all groups are offline waits, then applies when they come back
C.Set("roomJoin", false)
joins = #H.joined
R.SetState(VALID, "hide")
H.Advance(10)
H.check("state_change_while_all_off_waits", #H.joined == joins and R.List()[2].state == "off"
  and R.List()[2].mine == "hide")
C.Set("roomJoin", true)
H.Advance(4)
H.check("state_change_applies_on_return", #H.joined >= joins + 2 and R.List()[2].mine == "hide"
  and R.List()[2].state ~= "off")
R.SetState(VALID, "off")

-- entering a code for a group I set offline brings it back online
R.Join(VALID)
H.check("join_brings_online", R.List()[2].mine == "online" and R.List()[2].state == "joining")

-- login: an offline group is not joined
ns, R, C, L, RC = Fresh({ db = { rooms = { { code = A }, { code = B } } },
  char = { welcomed = true, roomState = { [A] = "off" } } })
H.Fire("PLAYER_ENTERING_WORLD")
H.Advance(10)
H.check("login_skips_offline_group", #H.joined == 1 and H.joined[1][1] == (RC.Chan(B)))

-- leaving forgets my status there
ns, R, C, L, RC = Fresh()
code = R.Create(); chan = RC.Chan(code)
R.SetState(code, "hide")
R.Leave(code)
H.check("leave_clears_state", C.Get("roomState")[code] == nil)

-- an earlier build's per-character "hide" carries over
ns, R, C, L, RC = Fresh({ db = { rooms = { { code = A } } }, char = { welcomed = true, roomHide = { [A] = true } } })
H.check("old_hide_carried_over", R.State(A) == "hide" and MiniGuildRadarCharDB.roomHide == nil)

-- login: saved rooms join 6 s after entering the world, 1.5 s apart
ns, R, C, L, RC = Fresh({ db = { rooms = { { code = A }, { code = B } } } })
H.Fire("PLAYER_ENTERING_WORLD")
H.Advance(5.5)
H.check("login_waits", #H.joined == 0 and R.List()[1].state == "joining")
H.Advance(0.5)
H.check("login_first", #H.joined == 1 and H.joined[1][1] == (RC.Chan(A)))
H.Advance(1.5)
H.check("login_staggered_join", #H.joined == 2 and H.joined[2][1] == (RC.Chan(B)))
H.Fire("PLAYER_ENTERING_WORLD")
H.Advance(1)
H.check("zoning_does_not_rejoin", #H.joined == 2)

-- still in the channel from last session: no second join
local chanA = RC.Chan(A)
ns, R, C, L, RC = Fresh({ db = { rooms = { { code = A } } }, channels = { [chanA] = 7 } })
H.Fire("PLAYER_ENTERING_WORLD")
H.Advance(6)
H.check("already_joined_connects", #H.joined == 0 and R.List()[1].state == "on" and Sent("RH", "7"))

-- logout leaves the channels but keeps the rooms
H.Fire("PLAYER_LOGOUT")
H.check("logout_leaves_channels", Left(chanA) and #C.Rooms() == 1)

-- a character that stays out of rooms
local chanB = RC.Chan(B)
ns, R, C, L, RC = Fresh({ db = { rooms = { { code = A }, { code = B } } }, char = { welcomed = true, roomJoin = false } })
H.Fire("PLAYER_ENTERING_WORLD")
H.Advance(10)
H.check("room_join_off_no_join", #H.joined == 0 and R.List()[1].state == "off" and R.List()[2].state == "off"
  and R.List()[1].count == 0)
code = R.Create()
H.Advance(3)
H.check("create_turns_room_join_on", C.Get("roomJoin") == true and #C.Rooms() == 3 and #H.joined == 3)

-- turning it off and on
ns, R, C, L, RC = Fresh({ db = { rooms = { { code = A }, { code = B } } }, channels = { [chanA] = 5, [chanB] = 6 } })
H.Fire("PLAYER_ENTERING_WORLD")
H.Advance(8)
local bothOn = R.List()[1].state == "on" and R.List()[2].state == "on"
C.Set("roomJoin", false)
H.check("room_join_toggle_off", bothOn and Sent("RB", "5") and Sent("RB", "6") and Left(chanA) and Left(chanB)
  and R.List()[1].state == "off" and #C.Rooms() == 2)
sends = #H.sent
H.Advance(70)
H.check("room_join_off_silent", #H.sent == sends)
joins = #H.joined
C.Set("roomJoin", true)
H.Advance(0.5)
local first = #H.joined - joins
H.Advance(1.5)
H.check("room_join_toggle_on", first == 1 and #H.joined - joins == 2)

-- UnrealWorld does the rooms: we do nothing
ns, R, C, L, RC = Fresh({ db = { rooms = { { code = A } } }, loaded = { UnrealWorld = true } })
c, err = R.Create()
c2, err2 = R.Join(VALID)
H.Fire("PLAYER_ENTERING_WORLD")
H.Advance(10)
H.check("blocked_does_nothing", c == nil and err == L.blocked:format("UnrealWorld") and c2 == nil
  and err2 == L.blocked:format("UnrealWorld") and #H.joined == 0 and #H.sent == 0 and #C.Rooms() == 1)

-- review #1: a fast off/on while the client still holds the channel must not end "on" with no channel
ns, R, C, L, RC = Fresh()
H.Fire("PLAYER_ENTERING_WORLD")
code = R.Create(); chan = RC.Chan(code)
H.channels[chan] = 5
H.Advance(0.5)
H.asyncLeave = true
C.Set("roomJoin", false)
C.Set("roomJoin", true)
H.Advance(0.5)
local reconnected = R.rooms[code].state == "on"
H.channels[chan] = nil          -- the server confirms the leave
Notice("YOU_LEFT", chan)
H.check("fast_toggle_recovers", reconnected and R.List()[1].state == "joining")
H.asyncLeave = false

-- review #1: leaving a room we were never in leaves no flag behind to eat a later YOU_LEFT
ns, R, C, L, RC = Fresh()
code = R.Create(); chan = RC.Chan(code)
Notice("WRONG_PASSWORD", chan)
R.Leave(code)
R.Join(code)
H.channels[chan] = 5
H.Advance(0.5)
H.channels[chan] = nil
Notice("YOU_LEFT", chan)
H.check("stale_leave_flag", R.List()[1].state == "joining")

-- review #1: the channel vanished without a notice: noticed on the next tick
ns, R, C, L, RC = Fresh()
code = R.Create(); chan = RC.Chan(code)
H.channels[chan] = 5
H.Advance(0.5)
H.channels[chan] = nil
H.Advance(2.5)
H.check("on_without_channel_rejoins", R.List()[1].state == "joining")

H.done()
