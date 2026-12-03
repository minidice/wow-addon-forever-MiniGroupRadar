dofile("tests/harness.lua")

-- /mgr test: made-up guild members (and one group member) around me, so one person can see the
-- list and the map dots working. Nothing is sent: they are read locally through the real formats.
H.mapNames[1429], H.mapRects[1429] = "엘윈 숲", { 0, 400, 600, 500, 700 }
local ns, G, P, L, UI

local function Fresh()
  H.state.inGuild = true
  H.state.inInstance, H.state.map, H.state.x, H.state.y = false, 1429, 0.5, 0.5
  H.sendResult = true
  C_BattleNet = nil
  MiniGuildRadarDB = nil
  MiniGuildRadarCharDB = { welcomed = true }
  H.channels, H.channelCount, H.loaded, H.roster = {}, 0, {}, {}
  ns = H.Load(H.ALL)
  G, P, L, UI = ns.Guild, ns.Pins, ns.L, ns.UI
end
local function Find(list, name)
  for _, m in ipairs(list) do if m.name == name then return m end end
end
local function Inside(m) return m and m.map == 1429 and m.x > 0 and m.x <= 1 and m.y > 0 and m.y <= 1 end

Fresh()
H.check("no_fakes_normally", Find(G.Members(), L.testMage) == nil and Find(P.People(), L.testGroupie) == nil)

local sentBefore = #H.sent
SlashCmdList.MINIGROUPRADAR("test")
local members = G.Members()
local mage, warrior, hunter = Find(members, L.testMage), Find(members, L.testWarrior), Find(members, L.testHunter)
H.check("fakes_listed", Inside(mage) and Inside(warrior) and Inside(hunter)
  and mage.class == "MAGE" and warrior.class == "WARRIOR" and hunter.class == "HUNTER")
H.check("fakes_through_formats", mage.src == "OpenMapLoc" and warrior.src == "MapUtils" and hunter.src == "GCF1")
H.check("fakes_apart", mage.x ~= warrior.x and warrior.x ~= hunter.x and not (mage.x == 0.5 and mage.y == 0.5))
H.check("fakes_not_sent", (function()
  for i = sentBefore + 1, #H.sent do if H.sent[i][3] ~= "GUILD" or H.sent[i][2]:find(L.testMage, 1, true) then return false end end
  return true
end)())

-- a made-up group member too (teal ring on the map)
local groupie = Find(P.People(), L.testGroupie)
H.check("fake_group_member", Inside(groupie) and groupie.kind == "group" and groupie.groups[1] == L.testGroupName)

-- shown in the window's guild list
UI.Open()
local listed = 0
for _, line in ipairs(UI.guildLines) do
  if line:IsShown() and line.name:GetText() == L.testWarrior then listed = listed + 1 end
end
H.check("fakes_in_window", listed == 1)

-- they stay (not dropped as silent) and keep around me as I move
H.state.x = 0.7
H.Advance(200)
mage = Find(G.Members(), L.testMage)
H.check("fakes_follow_me", mage and mage.x > 0.6)

-- near the map edge they stay on the map
H.state.x, H.state.y = 0.995, 0.005
H.Advance(2)
local ok = true
for _, n in ipairs({ L.testMage, L.testWarrior, L.testHunter }) do ok = ok and Inside(Find(G.Members(), n)) end
H.check("fakes_stay_on_map", ok and Inside(Find(P.People(), L.testGroupie)))

-- test mode off: all gone
SlashCmdList.MINIGROUPRADAR("test")
H.check("fakes_gone", Find(G.Members(), L.testMage) == nil and Find(G.Members(), L.testHunter) == nil
  and Find(P.People(), L.testGroupie) == nil)

H.done()
