dofile("tests/harness.lua")
local ns = H.Load({ "Locale.lua", "Core.lua", "Player.lua" })
local P = ns.Player

-- position
H.state.inInstance, H.state.map, H.state.x, H.state.y = false, 1429, 0.4, 0.5
local m, x, y = P.Here()
H.check("here_normal", m == 1429 and x == 0.4 and y == 0.5)

H.state.inInstance = true
H.check("here_nil_instance", P.Here() == nil)
H.check("in_instance", P.InInstance() == true)
H.state.inInstance = false
H.check("not_in_instance", P.InInstance() == false)

H.state.map = nil
H.check("here_nil_no_map", P.Here() == nil)
H.state.map, H.state.x, H.state.y = 1429, 0, 0
H.check("here_nil_zero", P.Here() == nil)
H.state.x = nil
H.check("here_nil_no_position", P.Here() == nil)
H.state.x, H.state.y = 0.4, 0.5
local real = C_Map.GetBestMapForUnit
C_Map.GetBestMapForUnit = function() error("boom") end
local ok, res = pcall(P.Here)
H.check("here_nil_on_error", ok and res == nil)
C_Map.GetBestMapForUnit = real

-- Battle.net "Appear Offline"
C_BattleNet = nil
H.check("appear_offline_no_api", P.AppearOffline() == false)
local flag = true
C_BattleNet = { GetAccountInfoByGUID = function() return { gameAccountInfo = { isAppearOffline = flag } } end }
H.now = H.now + 10
H.check("appear_offline_on", P.AppearOffline() == true)
flag = false
H.check("appear_offline_cached", P.AppearOffline() == true)
H.now = H.now + 6
H.check("appear_offline_off", P.AppearOffline() == false)
C_BattleNet = nil

-- names (Forever: first name + surname, no realm)
H.check("shown", P.Shown() == "추적자 의문")
H.check("is_me", P.IsMe("추적자 의문") and P.IsMe("추적자 의문-서버"))
H.check("not_me", not P.IsMe("가나 하나") and not P.IsMe(nil))
H.check("full_no_realm", P.Full("가나 하나") == "가나 하나" and P.Full(nil) == nil)

-- zone names
H.mapNames[1429] = "엘윈 숲"
H.check("zone_name", P.ZoneName(1429) == "엘윈 숲" and P.ZoneName(99999) == nil and P.ZoneName(nil) == nil)

H.done()
