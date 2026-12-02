dofile("tests/harness.lua")
local FILES = { "Locale.lua", "Core.lua" }

-- defaults on a fresh character
MiniGuildRadarCharDB = nil
local ns = H.Load(FILES)
local C = ns.Core
H.check("defaults_share_on", C.Get("guildShare") == true and C.Get("guildShow") == true)
H.check("defaults_misc", C.Get("welcomed") == false and C.Get("minimapAngle") == 225 and C.Get("framePos") == nil)
H.check("no_roomShare_key", C.Get("roomShare") == nil and type(C.Get("rooms")) == "table")
H.check("db_is_saved_variable", MiniGuildRadarCharDB ~= nil and MiniGuildRadarCharDB.guildShare == true)

-- each character gets its own rooms table
local firstRooms = C.Get("rooms")
MiniGuildRadarCharDB = nil
ns = H.Load(FILES); C = ns.Core
H.check("rooms_table_not_shared", C.Get("rooms") ~= firstRooms)

-- saved values are kept, missing keys are filled
MiniGuildRadarCharDB = { guildShare = false }
ns = H.Load(FILES); C = ns.Core
H.check("saved_value_kept", C.Get("guildShare") == false and C.Get("guildShow") == true)

-- listeners
local got
C.On("guildShow", function(v) got = v end)
H.check("set_returns_true", C.Set("guildShow", false) == true)
H.check("listener_called", got == false and MiniGuildRadarCharDB.guildShow == false)

-- conflict table (PLAN §2)
MiniGuildRadarCharDB = nil
H.loaded = { UnrealWorld = true }
ns = H.Load(FILES); C = ns.Core
H.check("uw_blocks_all", C.Blocked("guildShow") == "UnrealWorld" and C.Blocked("guildShare") == "UnrealWorld"
  and C.Blocked("rooms") == "UnrealWorld")
H.loaded = { GuildHelper = true }
ns = H.Load(FILES); C = ns.Core
H.check("gh_blocks_guild_only", C.Blocked("guildShare") == "GuildHelper" and C.Blocked("rooms") == nil)
H.loaded = { MapUtils = true }
ns = H.Load(FILES); C = ns.Core
H.check("maputils_blocks_guild", C.Blocked("guildShow") == "MapUtils")
H.loaded = { OpenMap = true }
ns = H.Load(FILES); C = ns.Core
H.check("openmap_blocks_guild", C.Blocked("guildShare") == "OpenMap" and C.Blocked("rooms") == nil)
H.check("blocked_set_refused", C.Set("guildShare", false) == false and C.Get("guildShare") == true)
H.loaded = { UnrealWorld = true, GuildHelper = true }
ns = H.Load(FILES); C = ns.Core
H.check("first_conflict_wins", C.Blocked("guildShare") == "UnrealWorld")
H.loaded = {}
ns = H.Load(FILES); C = ns.Core
H.check("nothing_blocked", C.Blocked("guildShare") == nil and C.Blocked("guildShow") == nil and C.Blocked("rooms") == nil)

-- old API fallback when C_AddOns is missing
local saved = C_AddOns
C_AddOns = nil
IsAddOnLoaded = function(name) return name == "OpenMap" end
ns = H.Load(FILES); C = ns.Core
H.check("legacy_isaddonloaded", C.Blocked("guildShow") == "OpenMap")
C_AddOns, IsAddOnLoaded = saved, nil

-- locale
H.state.locale = "enUS"
ns = H.Load(FILES)
H.check("enUS_text", ns.L.optShare == "Share my location with my guild")
H.state.locale = "koKR"
ns = H.Load(FILES)
H.check("koKR_text", ns.L.optShare == "내 위치를 길드원에게 공유")
local missing
for k in pairs(ns.L) do if type(ns.L[k]) ~= "string" then missing = k end end
H.check("all_locale_strings", missing == nil and ns.L.welcome ~= nil and ns.L.resetDone ~= nil)

H.done()
