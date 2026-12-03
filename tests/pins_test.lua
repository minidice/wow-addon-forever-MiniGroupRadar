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
-- the class dot is the game's class colour, shaded round: lighter at the top, darker at the bottom
local grad = pinG.dot._gradient
local mage = RAID_CLASS_COLORS.MAGE
H.check("pin_class_colour", grad and grad[1] == "VERTICAL" and Near(grad[3][1], math.min(1, mage.r * 1.2))
  and Near(grad[2][3], mage.b * 0.72) and grad[3][2] > grad[2][2])
local pinE
for _, pin in ipairs(pins) do if pin.data.name == "Epsilon" then pinE = pin end end
-- group and guild are told apart by shape, not colour. Style 2 (the default): group ringed, guild dot only
H.check("style_default_ring", C.Get("dotStyle") == 2 and pinG.ring:IsShown() and not pinE.ring:IsShown()
  and pinG.outline:IsShown() and pinE.outline:IsShown() and pinE.outline:GetWidth() < pinG.outline:GetWidth())
H.check("ring_one_bronze", pinG.ring._vertex[1] > pinG.ring._vertex[3] and pinG.shadow:IsShown())

-- /mgr style switches it and redraws the open map
local function Pin(name)
  for _, pin in ipairs(WorldMapFrame.pins) do if pin.data.name == name then return pin end end
end
SlashCmdList.MINIGROUPRADAR("style 1")
local g1, e1 = Pin("Gamma"), Pin("Epsilon")
H.check("style_1_shape", C.Get("dotStyle") == 1 and e1.ring:IsShown() and e1.ring:GetTexture() ~= g1.ring:GetTexture()
  and Near(e1.ring._rotation, math.pi / 4) and (g1.ring._rotation or 0) == 0
  and H.printed[#H.printed]:find(L.style1, 1, true))
H.check("style_same_ring_colour", Near(e1.ring._vertex[1], g1.ring._vertex[1]) and Near(e1.ring._vertex[3], g1.ring._vertex[3]))
SlashCmdList.MINIGROUPRADAR("style 3")
g1, e1 = Pin("Gamma"), Pin("Epsilon")
H.check("style_3_size", e1.ring:IsShown() and e1.outline:GetWidth() < g1.outline:GetWidth() and (e1.ring._rotation or 0) == 0)
SlashCmdList.MINIGROUPRADAR("style 4")
g1, e1 = Pin("Gamma"), Pin("Epsilon")
H.check("style_4_star", g1.star:IsShown() and not e1.star:IsShown() and e1.outline:GetWidth() == g1.outline:GetWidth())
SlashCmdList.MINIGROUPRADAR("style 9")
H.check("style_bad_shows_usage", C.Get("dotStyle") == 4 and H.printed[#H.printed]:find(L.styleUsage:format(4), 1, true))
SlashCmdList.MINIGROUPRADAR("style 2")
g1, e1 = Pin("Gamma"), Pin("Epsilon")
H.check("style_back_resets", not g1.star:IsShown() and not e1.star:IsShown() and not e1.ring:IsShown())
pinG, pinE = g1, e1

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
