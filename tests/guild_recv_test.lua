dofile("tests/harness.lua")

H.mapNames[1429] = "엘윈 숲"
H.mapNames[1411] = "듀로타"
local ns, G, C, L

local function Fresh(opts)
  opts = opts or {}
  H.state.inGuild = opts.inGuild ~= false
  H.state.inInstance, H.state.map, H.state.x, H.state.y = false, 1429, 0.4, 0.5
  H.sendResult = true
  C_BattleNet = nil
  MiniGuildRadarDB = nil
  MiniGuildRadarCharDB = opts.char or { welcomed = true }
  H.channels, H.channelCount, H.loaded = {}, 0, opts.loaded or {}
  H.roster = opts.roster or {}
  ns = H.Load(H.ALL)
  G, C, L = ns.Guild, ns.Core, ns.L
end

local function Hear(prefix, text, sender, kind)
  H.Fire("CHAT_MSG_ADDON", prefix, text, kind or "GUILD", sender)
end
local function Find(name)
  for _, m in ipairs(G.Members()) do if m.name == name then return m end end
end
local function Near(a, b) return a and math.abs(a - b) < 1e-6 end

Fresh()
local PREFIXES = { "UnrealWorld", "OpenMapLoc", "MapUtils", "GMD1", "GuildMapEx1", "GQHMAP", "GCF1", "Kinship" }
local all = true
for _, p in ipairs(PREFIXES) do all = all and H.prefixes[p] == true end
H.check("prefixes_registered", all)

-- every format, one person each
Hear("OpenMapLoc", "L1\t1429\t0.4100\t0.5200\tMAGE\t31", "Openy")
local m = Find("Openy")
H.check("openmap_read", m and m.map == 1429 and Near(m.x, 0.41) and Near(m.y, 0.52) and m.class == "MAGE"
  and m.level == 31 and m.zone == "엘윈 숲")

Hear("UnrealWorld", "P1\t1411\t0.1000\t0.2000", "Unreal")
m = Find("Unreal")
H.check("unrealworld_read", m and m.map == 1411 and Near(m.x, 0.1) and Near(m.y, 0.2) and m.zone == "듀로타")

Hear("MapUtils", "G1429:4100:5200:ROGUE:40:GuildHelper:0:Alliance", "Helper")
m = Find("Helper")
H.check("maputils_read", m and Near(m.x, 0.41) and Near(m.y, 0.52) and m.class == "ROGUE" and m.level == 40)

Hear("GMD1", "P|1429|2500|7500|PRIEST", "Dots")
m = Find("Dots")
H.check("gmd1_read", m and Near(m.x, 0.25) and Near(m.y, 0.75) and m.class == "PRIEST")

Hear("GuildMapEx1", "a,b,22,warrior,c,0.3,0.6,1429", "Mapper")
m = Find("Mapper")
H.check("guildmapex_read", m and Near(m.x, 0.3) and Near(m.y, 0.6) and m.class == "WARRIOR" and m.level == 22)

Hear("GQHMAP", "1;1429;0.7;0.8", "Atlas")
m = Find("Atlas")
H.check("gqhmap_read", m and Near(m.x, 0.7) and Near(m.y, 0.8))

Hear("GCF1", "1~POS~x~1429~0.15~0.25~DRUID~50~3", "Crest")
m = Find("Crest")
H.check("gcf1_read", m and Near(m.x, 0.15) and Near(m.y, 0.25) and m.class == "DRUID" and m.level == 50)

Hear("Kinship", "P:1429:333:666:whatever", "Kin")
m = Find("Kin")
H.check("kinship_p_read", m and Near(m.x, 0.333) and Near(m.y, 0.666))

-- Kinship's long form comes in parts, possibly out of order, with ~HH escapes
Hear("Kinship", "D:7:2:2:x=500;py=250;", "Kinny")
H.check("kinship_waits_for_parts", Find("Kinny") == nil)
Hear("Kinship", "D:7:1:2:c=HUN~54ER;l=12;mp=1429;p", "Kinny")
m = Find("Kinny")
H.check("kinship_d_read", m and Near(m.x, 0.5) and Near(m.y, 0.25) and m.class == "HUNTER" and m.level == 12)

H.check("members_sorted", G.Members()[1].name == "Atlas" and G.Members()[9].name == "Unreal" and #G.Members() == 9)

-- stop messages take the person off
Hear("OpenMapLoc", "L0", "Openy")
Hear("UnrealWorld", "P0", "Unreal")
Hear("GQHMAP", "0", "Atlas")
H.check("stop_removes", Find("Openy") == nil and Find("Unreal") == nil and Find("Atlas") == nil and #G.Members() == 6)

-- bad input is ignored
Hear("OpenMapLoc", "L1\t1429\t1.5\t0.5\tMAGE\t1", "Wild")
Hear("OpenMapLoc", "L1\t1429\t0\t0\tMAGE\t1", "Zero")
Hear("OpenMapLoc", "garbage", "Junk")
Hear("GMD1", "P|x|y|z", "Junk2")
Hear("OpenMapLoc", "L1\t1429\t0.5\t0.5\t" .. string.rep("A", 260), "Long")
H.check("bad_input_ignored", Find("Wild") == nil and Find("Zero") == nil and Find("Junk") == nil
  and Find("Junk2") == nil and Find("Long") == nil)

-- only the guild channel counts
Hear("OpenMapLoc", "L1\t1429\t0.5\t0.5\tMAGE\t1", "Whisperer", "WHISPER")
H.check("other_channels_ignored", Find("Whisperer") == nil)

-- my own echo is not listed (Forever shows "Name Surname")
Hear("OpenMapLoc", "L1\t1429\t0.5\t0.5\tHUNTER\t20", "추적자 의문")
H.check("own_echo_skipped", Find("추적자 의문") == nil and #G.Members() == 6)

-- a newer message replaces the older one, whatever the format
Hear("MapUtils", "G1411:1000:1000:ROGUE:41:MapUtils:0:Alliance", "Helper")
m = Find("Helper")
H.check("newer_replaces", m.map == 1411 and m.level == 41 and #G.Members() == 6)

-- not heard from for 150 s: gone
H.Advance(100)
Hear("GMD1", "P|1429|2500|7500|PRIEST", "Dots")
H.Advance(60)
H.check("silent_dropped", Find("Helper") == nil and Find("Dots") ~= nil)

-- class and level from the roster when the format has none
Fresh({ roster = { { name = "Unreal", class = "SHAMAN", level = 44 } } })
H.Fire("GUILD_ROSTER_UPDATE")
Hear("UnrealWorld", "P1\t1411\t0.1000\t0.2000", "Unreal")
m = Find("Unreal")
H.check("roster_fills_class", m and m.class == "SHAMAN" and m.level == 44)

-- Forever names have two parts (name + surname); the roster and the sender may write them differently
Fresh({ roster = {
  { name = "Alpha-Beta", class = "MAGE", level = 30 },        -- roster with a hyphen, sender with a space
  { name = "Solo", class = "WARRIOR", level = 31 },           -- roster with the main name only
  { name = "Twin-One", class = "MAGE", level = 32 },          -- two people share a main name
  { name = "Twin-Two", class = "HUNTER", level = 33 },
  { name = "Exact Name", class = "HUNTER", level = 34 },
} })
H.Fire("GUILD_ROSTER_UPDATE")
Hear("UnrealWorld", "P1\t1411\t0.1\t0.2", "Alpha Beta")
Hear("UnrealWorld", "P1\t1411\t0.1\t0.2", "Solo Surname")
Hear("UnrealWorld", "P1\t1411\t0.1\t0.2", "Twin")
Hear("UnrealWorld", "P1\t1411\t0.1\t0.2", "exact name")
H.check("roster_space_or_hyphen", Find("Alpha Beta").class == "MAGE" and Find("Alpha Beta").level == 30)
H.check("roster_main_name_only", Find("Solo Surname").class == "WARRIOR")
H.check("roster_shared_main_name_left_blank", Find("Twin").class == nil)
H.check("roster_case_ignored", Find("exact name").class == "HUNTER")

-- inside an instance I still see the others
H.state.inInstance = true
H.Advance(2)
Hear("OpenMapLoc", "L1\t1429\t0.4\t0.5\tMAGE\t31", "Openy")
H.check("instance_still_receives", Find("Openy") ~= nil)
H.state.inInstance = false

-- "show guild members" off: the list empties and nothing new is read
C.Set("guildShow", false)
H.check("show_off_clears", #G.Members() == 0)
Hear("OpenMapLoc", "L1\t1429\t0.4\t0.5\tMAGE\t31", "Openy")
H.check("show_off_ignores", #G.Members() == 0)
C.Set("guildShow", true)
Hear("OpenMapLoc", "L1\t1429\t0.4\t0.5\tMAGE\t31", "Openy")
H.check("show_on_reads", Find("Openy") ~= nil)

-- another addon shows guild members: we read nothing
Fresh({ loaded = { GuildHelper = true } })
Hear("OpenMapLoc", "L1\t1429\t0.4\t0.5\tMAGE\t31", "Openy")
H.check("blocked_reads_nothing", #G.Members() == 0)

-- a repeat from someone already listed in the same zone does not redraw the window
Fresh()
local refreshes = 0
local realRefresh = ns.UI.Refresh
ns.UI.Refresh = function(...) refreshes = refreshes + 1 return realRefresh(...) end
Hear("OpenMapLoc", "L1\t1429\t0.41\t0.52\tMAGE\t31", "Openy")
local after = refreshes
Hear("OpenMapLoc", "L1\t1429\t0.42\t0.53\tMAGE\t31", "Openy")
H.check("same_zone_no_redraw", refreshes == after and Near(Find("Openy").x, 0.42))
Hear("OpenMapLoc", "L1\t1411\t0.42\t0.53\tMAGE\t31", "Openy")
H.check("new_zone_redraws", refreshes == after + 1)

-- not-a-number coordinates are refused
Hear("GuildMapEx1", "a,b,1,mage,c,nan,nan,1429", "Nan")
Hear("Kinship", "D:9:1:1:mp=1429;px=nan;py=nan;", "Nan2")
H.check("nan_ignored", Find("Nan") == nil and Find("Nan2") == nil)

-- the roster arriving after the message fills the class in and redraws
Hear("UnrealWorld", "P1\t1411\t0.1\t0.2", "Late")
local before = refreshes
H.roster = { { name = "Late", class = "SHAMAN", level = 44 } }
H.Fire("GUILD_ROSTER_UPDATE")
H.check("roster_late_fills_and_redraws", Find("Late").class == "SHAMAN" and refreshes > before)

-- messages before login (other addons not known yet) are not kept
H.loaded = { GuildHelper = true }
MiniGuildRadarCharDB = { welcomed = true }
ns = H.Load(H.ALL, nil, { noLogin = true })
G = ns.Guild
Hear("OpenMapLoc", "L1\t1429\t0.4\t0.5\tMAGE\t31", "Early")
H.Fire("PLAYER_LOGIN")
H.check("before_login_ignored", #G.Members() == 0)

-- test mode: my own echo shows, so one person can check receiving
Fresh()
SlashCmdList.MINIGROUPRADAR("test")
H.check("test_mode_on", G.test == true and H.printed[#H.printed]:find(L.testOn, 1, true))
Hear("OpenMapLoc", "L1\t1429\t0.5\t0.5\tHUNTER\t20", "추적자 의문")
m = Find("추적자 의문")
H.check("test_mode_shows_me", m and m.me == true and m.class == "HUNTER" and #G.Members() == 4)   -- me + 3 made-up
SlashCmdList.MINIGROUPRADAR("test")
H.check("test_mode_off", G.test == false and #G.Members() == 0 and H.printed[#H.printed]:find(L.testOff, 1, true))

H.done()
