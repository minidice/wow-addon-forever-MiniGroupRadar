dofile("tests/harness.lua")

H.mapNames[1429] = "엘윈 숲"
local ns, UI, C, L, G

local function Fresh(opts)
  opts = opts or {}
  H.state.inGuild = opts.inGuild ~= false
  H.state.inInstance, H.state.map, H.state.x, H.state.y = false, 1429, 0.4, 0.5
  H.sendResult = true
  C_BattleNet = nil
  MiniGuildRadarDB = nil
  MiniGuildRadarCharDB = opts.char or { welcomed = true }
  H.channels, H.channelCount, H.loaded = {}, 0, opts.loaded or {}
  H.roster = {}
  ns = H.Load(H.ALL)
  UI, C, L, G = ns.UI, ns.Core, ns.L, ns.Guild
  UI.Open()
end

local function Hear(name, class)
  H.Fire("CHAT_MSG_ADDON", "OpenMapLoc", "L1\t1429\t0.4\t0.5\t" .. (class or "MAGE") .. "\t30", "GUILD", name)
end
local function Shown(fs) return fs ~= nil and fs:IsShown() end
local function Lines()
  local n = 0
  for _, line in ipairs(UI.guildLines or {}) do if line:IsShown() then n = n + 1 end end
  return n
end

-- nobody sharing yet
Fresh()
H.check("guild_empty_text", Shown(UI.guildEmpty) and UI.guildEmpty:GetText() == L.guildNone and Lines() == 0)
H.check("map_note_text", Shown(UI.guildMapNote) and UI.guildMapNote:GetText() == L.guildMapNote)

-- people appear as they are heard: name in class colour, zone on the right
Hear("Bravo", "MAGE")
Hear("Alpha", "WARRIOR")
local first = UI.guildLines[1]
local r = select(1, first.name:GetTextColor())
H.check("guild_lines_listed", Lines() == 2 and not Shown(UI.guildEmpty)
  and first.name:GetText() == "Alpha" and first.where:GetText() == "엘윈 숲"
  and math.abs(r - RAID_CLASS_COLORS.WARRIOR.r) < 1e-6 and UI.guildLines[2].name:GetText() == "Bravo")

-- the list stops at 10, the rest is counted
for i = 1, 12 do Hear(("Member%02d"):format(i)) end
H.check("guild_list_capped", Lines() == 10 and Shown(UI.guildMore) and UI.guildMore:GetText() == L.guildMore:format(4))

-- the list grows the window, and the map note stays below it
local _, _, _, _, noteY = UI.guildMapNote:GetPoint()
local _, _, _, _, moreY = UI.guildMore:GetPoint()
H.check("note_below_list", noteY < moreY)

-- people who stop sharing go away
H.Fire("CHAT_MSG_ADDON", "OpenMapLoc", "L0", "GUILD", "Alpha")
H.check("stop_updates_list", UI.guildLines[1].name:GetText() == "Bravo")

-- "show guild members" off: a hint instead of a list
C.Set("guildShow", false)
UI.Refresh()
H.check("show_off_hint", Lines() == 0 and not Shown(UI.guildMore) and Shown(UI.guildEmpty)
  and UI.guildEmpty:GetText() == L.guildShowOff)

-- not in a guild
Fresh({ inGuild = false })
H.check("no_guild_text", Shown(UI.guildEmpty) and UI.guildEmpty:GetText() == L.guildNoGuild)

-- another addon shows guild members: no list and no hint (the settings say who does it)
Fresh({ loaded = { GuildHelper = true } })
Hear("Bravo")
H.check("blocked_no_list", Lines() == 0 and not Shown(UI.guildEmpty) and not Shown(UI.guildMore))

-- a guild list bug must not take the window down
Fresh()
G.Members = function() error("boom") end
local ok = pcall(UI.Refresh)
H.check("guild_error_isolated", ok and Shown(UI.guildMapNote))

-- test mode: I am marked
Fresh()
G.SetTest(true)
H.Fire("CHAT_MSG_ADDON", "OpenMapLoc", "L1\t1429\t0.4\t0.5\tHUNTER\t20", "GUILD", "추적자 의문")
local marked = 0
for _, line in ipairs(UI.guildLines) do
  if line:IsShown() and line.name:GetText() == "추적자 의문 " .. L.you then marked = marked + 1 end
end
H.check("test_mode_me_marked", marked == 1)

H.done()
