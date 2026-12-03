dofile("tests/harness.lua")

local ns, G, C

local function Fresh(opts)
  opts = opts or {}
  H.state.inGuild = opts.inGuild ~= false
  H.state.inInstance, H.state.map, H.state.x, H.state.y = false, 1429, 0.4, 0.5
  H.sendResult = true
  C_BattleNet = nil
  MiniGuildRadarDB = nil
  MiniGuildRadarCharDB = opts.char or { welcomed = true }
  H.channels, H.channelCount, H.loaded = {}, 0, opts.loaded or {}
  ns = H.Load(H.ALL)
  G, C = ns.Guild, ns.Core
end

-- what went to the guild in the OpenMap format
local function Sent()
  local t = {}
  for _, s in ipairs(H.sent) do
    if s[1] == "OpenMapLoc" then t[#t + 1] = s end
  end
  return t
end
local function Last() local t = Sent() return t[#t] end
local function Count(word)
  local n = 0
  for _, s in ipairs(Sent()) do if s[2]:sub(1, 2) == word then n = n + 1 end end
  return n
end

Fresh()
H.check("guild_module", G ~= nil)
H.Advance(2)
local s = Last()
H.check("sends_l1_to_guild", #Sent() == 1 and s[2] == "L1\t1429\t0.4000\t0.5000\tHUNTER\t20" and s[3] == "GUILD")

-- standing still: once a minute
H.Advance(56)
H.check("still_waits", #Sent() == 1)
H.Advance(4)
H.check("still_sends_each_minute", #Sent() == 2)

-- a step under the threshold counts as standing still
H.state.x = 0.4005
H.Advance(20)
H.check("tiny_move_is_still", #Sent() == 2)

-- moving: every 10 s
H.state.x = 0.45
H.Advance(2)
H.check("moving_sends", #Sent() == 3 and Last()[2]:find("^L1\t1429\t0%.4500\t"))
H.state.x = 0.5
H.Advance(6)
H.check("moving_waits_10s", #Sent() == 3)
H.Advance(4)
H.check("moving_sends_every_10s", #Sent() == 4)

-- turning sharing off says goodbye at once, and nothing more
C.Set("guildShare", false)
H.check("share_off_sends_l0", Last()[2] == "L0" and Last()[3] == "GUILD")
local n = #Sent()
H.Advance(120)
H.check("share_off_stays_quiet", #Sent() == n)

-- turning it back on shares at once
C.Set("guildShare", true)
H.check("share_on_sends_now", #Sent() == n + 1 and Last()[2]:sub(1, 2) == "L1")

-- an instance: one goodbye, then quiet; back outside, sharing resumes
H.state.inInstance = true
H.Advance(2)
H.check("instance_sends_l0", Last()[2] == "L0")
n = #Sent()
H.Advance(120)
H.check("instance_l0_once", #Sent() == n)
H.state.inInstance = false
H.Advance(2)
H.check("outside_shares_again", #Sent() == n + 1 and Last()[2]:sub(1, 2) == "L1")

-- no position from the game: goodbye
H.state.x = nil
H.Advance(2)
H.check("no_position_sends_l0", Last()[2] == "L0")
H.state.x, H.state.y = 0.4, 0.5
H.Advance(2)

-- appearing offline: goodbye, then quiet
C_BattleNet = { GetAccountInfoByGUID = function() return { appearOffline = true } end }
H.Advance(6)
H.check("appear_offline_sends_l0", Last()[2] == "L0")
n = #Sent()
H.Advance(120)
H.check("appear_offline_quiet", #Sent() == n)
C_BattleNet = nil
H.Advance(6)
H.check("online_again_shares", Last()[2]:sub(1, 2) == "L1")

-- a goodbye that fails is tried again
H.sendResult = false
C.Set("guildShare", false)
H.sendResult = true
H.check("failed_l0_not_sent_yet", Last()[2]:sub(1, 2) == "L1")
H.Advance(4)   -- the retry waits 2 s, then goes on the next check
H.check("failed_l0_retried", Last()[2] == "L0")
n = #Sent()
H.Advance(60)
H.check("retried_l0_once", #Sent() == n)

-- the guild flickers away for a moment (loading screen): the goodbye still goes later
C.Set("guildShare", true)
H.Advance(2)
H.state.inGuild = false
H.Advance(2)
H.state.inGuild, H.state.inInstance = true, true
H.Advance(2)
H.check("guild_flicker_keeps_goodbye", Last()[2] == "L0")
H.state.inInstance = false
H.Advance(2)

-- turning sharing off right after a failed send still says goodbye at once
H.state.x = 0.6
H.sendResult = false
local calls = 0
local real = C_ChatInfo.SendAddonMessage
C_ChatInfo.SendAddonMessage = function(...) calls = calls + 1 return real(...) end
H.Advance(10)   -- the move is due: that send fails
C_ChatInfo.SendAddonMessage = real
H.check("move_send_failed", calls > 0)
H.sendResult = true
C.Set("guildShare", false)
H.check("toggle_after_failure_is_immediate", Last()[2] == "L0")
C.Set("guildShare", true)

-- not in a guild: nothing goes out
Fresh({ inGuild = false })
H.Advance(70)
H.check("no_guild_sends_nothing", #Sent() == 0)
-- joining a guild later starts sharing
H.state.inGuild = true
H.Advance(2)
H.check("joined_guild_shares", Count("L1") == 1)

-- sharing off from the start: nothing, not even a goodbye
Fresh({ char = { welcomed = true, guildShare = false } })
H.Advance(70)
H.check("off_from_start_sends_nothing", #Sent() == 0)

-- another addon already shares the guild location
Fresh({ loaded = { GuildHelper = true } })
H.Advance(70)
H.check("guildhelper_blocks_sharing", #Sent() == 0)
Fresh({ loaded = { UnrealWorld = true } })
H.Advance(70)
H.check("unrealworld_blocks_sharing", #Sent() == 0)
Fresh({ loaded = { OpenMap = true } })
H.Advance(70)
H.check("openmap_blocks_sharing", #Sent() == 0)

H.done()
