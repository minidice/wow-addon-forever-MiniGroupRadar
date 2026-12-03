dofile("tests/harness.lua")

-- a small world: Eastern Kingdoms (continent 0) holding Elwynn and Dun Morogh, Durotar on continent 1
H.mapNames[1415], H.mapTypes[1415], H.mapRects[1415] = "동부 왕국", 2, { 0, 0, 0, 1000, 1000 }
H.mapNames[1429], H.mapRects[1429] = "엘윈 숲", { 0, 400, 600, 500, 700 }
H.mapNames[1426], H.mapRects[1426] = "던 모로", { 0, 400, 300, 500, 400 }
H.mapNames[1411], H.mapRects[1411] = "듀로타", { 1, 0, 0, 100, 100 }
-- on continent 1 at the same world numbers as Elwynn: world positions only compare within a continent
H.mapNames[1412], H.mapRects[1412] = "멀고어", { 1, 400, 600, 500, 700 }
H.mapNames[947], H.mapTypes[947] = "아제로스", 1

local rooms, members
local function FakeRoom()
  return { MAX = 5, List = function() return rooms end, Members = function(code) return members[code] or {} end }
end
local function Me() return { me = true, name = "추적자 의문", class = "HUNTER", level = 20, state = "ok",
  zone = "엘윈 숲", map = 1429, x = 0.5, y = 0.5 } end

local ns, P, G, C, L
local function Fresh(opts)
  opts = opts or {}
  H.state.inGuild = true
  H.state.inInstance, H.state.map, H.state.x, H.state.y = false, 1429, 0.5, 0.5
  H.sendResult = true
  C_BattleNet = nil
  MiniGuildRadarCharDB = { welcomed = true }
  H.loaded, H.roster = opts.loaded or {}, {}
  rooms = { { code = "AAAA", name = "우리방", state = "on" }, { code = "BBBB", name = "레이드팟", state = "on" } }
  members = {
    AAAA = { Me(),
      { name = "Gamma", class = "MAGE", level = 30, state = "ok", zone = "엘윈 숲", map = 1429, x = 0.2, y = 0.3 },
      { name = "Delta", class = "WARRIOR", level = 40, state = "instance" } },
    BBBB = { Me(),
      { name = "Gamma", class = "MAGE", level = 30, state = "ok", zone = "엘윈 숲", map = 1429, x = 0.2, y = 0.3 },
      { name = "Pa Rty", class = "MAGE", level = 30, state = "ok", zone = "엘윈 숲", map = 1429, x = 0.6, y = 0.6 } },
  }
  ns = H.Load(H.NO_ROOM, { Room = FakeRoom() })
  P, G, C, L = ns.Pins, ns.Guild, ns.Core, ns.L
  H.units.party1 = { "Pa", "Rty" }   -- in my party (two-part Forever name)
  H.Fire("CHAT_MSG_ADDON", "OpenMapLoc", "L1\t1429\t0.2\t0.3\tMAGE\t30", "GUILD", "Gamma")
  H.Fire("CHAT_MSG_ADDON", "MapUtils", "G1429:7000:8000:WARRIOR:44:GuildHelper:0:Alliance", "GUILD", "Epsilon")
end
local function Near(a, b) return a ~= nil and math.abs(a - b) < 1e-6 end
local function ByName(list, name)
  for _, p in ipairs(list) do if p.name == name then return p end end
end

Fresh()

-- placing a position on the map being viewed
local x, y = P.Place(1429, 0.5, 0.5, 1429)
H.check("place_same_map", Near(x, 0.5) and Near(y, 0.5))
x, y = P.Place(1429, 0.5, 0.5, 1415)
H.check("place_on_continent", Near(x, 0.45) and Near(y, 0.65))
H.check("place_outside_view", P.Place(1429, 0.5, 0.5, 1426) == nil)
H.check("place_other_continent", P.Place(1411, 0.5, 0.5, 1415) == nil)
H.check("place_overlapping_other_continent", P.Place(1429, 0.5, 0.5, 1412) == nil)
H.check("place_not_on_world_map", P.Place(1429, 0.5, 0.5, 947) == nil)

-- who is on the map
local people = P.People()
local gamma, eps = ByName(people, "Gamma"), ByName(people, "Epsilon")
H.check("people_merged_by_name", #people == 2 and gamma and eps)
H.check("group_wins_over_guild", gamma.kind == "group" and gamma.groups[1] == "우리방" and gamma.groups[2] == "레이드팟"
  and gamma.src == "OpenMapLoc")
H.check("guild_only_person", eps.kind == "guild" and eps.class == "WARRIOR" and Near(eps.x, 0.7) and eps.groups == nil)
H.check("party_left_out", ByName(people, "Pa Rty") == nil)
H.check("no_place_left_out", ByName(people, "Delta") == nil)
H.check("me_left_out", ByName(people, "추적자 의문") == nil)

-- test mode: me too
G.SetTest(true)
local me = ByName(P.People(), "추적자 의문")
H.check("test_mode_shows_me", me and me.me and me.kind == "group")
G.SetTest(false)

-- the provider is on the world map, and fills it while the map is open
H.check("provider_added", #WorldMapFrame.providers == 1)
H.viewMap = 1429
H.Advance(2)
H.check("closed_map_untouched", #WorldMapFrame.pins == 0)
WorldMapFrame:Show()
H.Advance(2)
local pins = WorldMapFrame.pins
H.check("pins_drawn", #pins == 2)
local pinG
for _, pin in ipairs(pins) do if pin.data.name == "Gamma" then pinG = pin end end
local px, py = pinG:GetPosition()
H.check("pin_position", Near(px, 0.2) and Near(py, 0.3))
-- the class dot is the game's class colour, lightly shaded round: a little lighter at the top
local grad = pinG.dot._gradient
local mage = RAID_CLASS_COLORS.MAGE
H.check("pin_class_colour", grad and grad[1] == "VERTICAL" and Near(grad[3][1], math.min(1, mage.r * 1.1))
  and Near(grad[2][3], mage.b * 0.9) and grad[3][2] > grad[2][2])
local pinE
for _, pin in ipairs(pins) do if pin.data.name == "Epsilon" then pinE = pin end end
-- readable at real size: group 18, guild 16, the class colour filling most of the dot (15 of 22) with a
-- thin ring around it. Group and guild are told apart by shape: a circle and a diamond.
H.check("group_circle_18", pinG:GetWidth() == 18 and Near(pinG.outline:GetWidth(), 18) and pinG.ring:IsShown()
  and (pinG.ring._rotation or 0) == 0 and pinG:GetAlpha() == 1 and Near(pinG.dot:GetWidth(), 15 * 18 / 22)
  and pinG.sep == nil and pinG.shine == nil)
H.check("guild_diamond_16", pinE:GetWidth() == 16 and pinE.ring:IsShown()
  and pinE.ring:GetTexture() ~= pinG.ring:GetTexture() and Near(pinE.ring._rotation, math.pi / 4)
  and pinE:GetAlpha() == 1)
-- one light gold ring for both, bright enough to stand off the map art
H.check("ring_one_gold", pinG.ring._vertex[1] > 0.9 and pinG.ring._vertex[2] > 0.8 and pinG.ring._vertex[3] < 0.5
  and pinG.shadow:IsShown()
  and Near(pinE.ring._vertex[1], pinG.ring._vertex[1]) and Near(pinE.ring._vertex[3], pinG.ring._vertex[3]))
-- one look only: no style setting, no star
local printed = #H.printed
SlashCmdList.MINIGROUPRADAR("style 1")
H.check("no_style_command", C.DEFAULTS.dotStyle == nil and #H.printed == printed and L.styleUsage == nil
  and pinG.star == nil)
-- the dot size setting scales both and redraws the open map
local function Pin(name)
  for _, pin in ipairs(WorldMapFrame.pins) do if pin.data.name == name then return pin end end
end
H.check("dot_scale_default", C.Get("dotScale") == 1)
C.Set("dotScale", 1.25)
H.check("dot_scale_large", Near(Pin("Gamma"):GetWidth(), 22.5) and Near(Pin("Epsilon"):GetWidth(), 20))
C.Set("dotScale", 0.8)
H.check("dot_scale_small", Near(Pin("Gamma"):GetWidth(), 14.4) and Near(Pin("Epsilon"):GetWidth(), 12.8))
C.Set("dotScale", "junk")
H.check("dot_scale_bad_value", Near(Pin("Gamma"):GetWidth(), 18))
C.Set("dotScale", 1)
pinG, pinE = Pin("Gamma"), Pin("Epsilon")

-- the tooltip
pinG._scripts.OnEnter(pinG)
local tip = table.concat(GameTooltip._lines, "|")
H.check("tooltip_lines", tip:find("Gamma", 1, true) and tip:find(L.pinLevel:format(30, "마법사"), 1, true)
  and tip:find("엘윈 숲", 1, true) and tip:find(L.pinGroups:format("우리방, 레이드팟"), 1, true)
  and tip:find(L.pinGuild:format(L.srcOpenMapLoc), 1, true))
pinE._scripts.OnEnter(pinE)
tip = table.concat(GameTooltip._lines, "|")
H.check("tooltip_guild_source", tip:find(L.pinGuild:format(L.srcMapUtils), 1, true) and not tip:find(L.pinGroups:sub(1, 4), 1, true))

-- while a dot's tooltip is up, the dots are not redrawn under the mouse; once it closes they are
local redraws, realRedraw = 0, P.provider.RefreshAllData
P.provider.RefreshAllData = function(...) redraws = redraws + 1 return realRedraw(...) end
H.Advance(2)
H.check("hover_keeps_pins", redraws == 0 and pinE.data and pinE.data.name == "Epsilon")
pinE._scripts.OnLeave(pinE)
H.Advance(2)
H.check("redraw_after_hover", redraws == 1 and not GameTooltip:IsShown())
P.provider.RefreshAllData = realRedraw

-- people move: the pins follow on the next refresh
H.Fire("CHAT_MSG_ADDON", "MapUtils", "G1429:7500:8000:WARRIOR:44:GuildHelper:0:Alliance", "GUILD", "Epsilon")
H.Advance(2)
for _, pin in ipairs(WorldMapFrame.pins) do if pin.data.name == "Epsilon" then pinE = pin end end
H.check("pins_follow", Near(pinE:GetPosition(), 0.75) and #WorldMapFrame.pins == 2)

-- the continent shows them converted, the world map shows none
H.viewMap = 1415
WorldMapFrame.providers[1]:OnMapChanged()
for _, pin in ipairs(WorldMapFrame.pins) do if pin.data.name == "Gamma" then pinG = pin end end
px, py = pinG:GetPosition()
H.check("continent_pins", #WorldMapFrame.pins == 2 and Near(px, 0.42) and Near(py, 0.63))
H.viewMap = 947
WorldMapFrame.providers[1]:OnMapChanged()
H.check("world_map_no_pins", #WorldMapFrame.pins == 0)

-- pins are reused, not made anew on every redraw
H.check("pins_reused", WorldMapFrame.made == 2)

-- the same person written another way (case) is still one dot
H.viewMap = 1429
H.Fire("CHAT_MSG_ADDON", "OpenMapLoc", "L1	1429	0.2	0.3	MAGE	30", "GUILD", "gamma")
local n = 0
for _, p in ipairs(P.People()) do if p.name:lower() == "gamma" then n = n + 1 end end
H.check("merged_ignoring_case", n == 1)

-- an unknown level (0) is not shown as "Level 0"
H.Fire("CHAT_MSG_ADDON", "MapUtils", "G1429:5000:5000:WARRIOR:0:GuildHelper:0:Alliance", "GUILD", "Zeta")
H.Advance(2)
local pinZ
for _, pin in ipairs(WorldMapFrame.pins) do if pin.data.name == "Zeta" then pinZ = pin end end
pinZ._scripts.OnEnter(pinZ)
tip = table.concat(GameTooltip._lines, "|")
H.check("level_zero_hidden", not tip:find(L.pinLevel:format(0, "전사"), 1, true) and tip:find("전사", 1, true))
pinZ._scripts.OnLeave(pinZ)
H.Fire("CHAT_MSG_ADDON", "OpenMapLoc", "L0", "GUILD", "Zeta")

-- "show guild members" off: only group members
H.viewMap = 1429
C.Set("guildShow", false)
H.Advance(2)
H.check("guild_off_no_guild_pins", #WorldMapFrame.pins == 1 and WorldMapFrame.pins[1].data.name == "Gamma")

-- UnrealWorld enabled: it does all of this, we draw nothing
Fresh({ loaded = { UnrealWorld = true } })
H.check("unrealworld_no_people", #P.People() == 0)

H.done()
