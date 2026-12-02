dofile("tests/harness.lua")

local opens
local function Fresh(db)
  MiniGuildRadarCharDB = db
  local ns = H.Load(H.ALL)
  opens = 0
  local realOpen = ns.UI.Open
  ns.UI.Open = function(...) opens = opens + 1; return realOpen(...) end
  return ns, ns.UI, ns.Core, ns.L
end

-- first login in a guild: window opens once, expanded, with the notice line
H.state.inGuild, H.state.inCombat = true, false
local ns, UI, C, L = Fresh(nil)
H.check("not_before_delay", not UI.frame:IsShown())
H.RunTimers()
H.check("welcome_opens", UI.frame:IsShown() and UI.expanded == true)
H.check("welcome_notice", UI.notice:IsShown() and UI.notice:GetText() == L.welcome)
H.check("welcome_flag_saved", C.Get("welcomed") == true and MiniGuildRadarCharDB.welcomed == true)
H.check("notice_above_settings", select(5, UI.notice:GetPoint()) > select(5, UI.settingsToggle:GetPoint()))

-- the notice is only for that first opening
UI.Close(); UI.Open()
H.check("notice_only_first_open", not UI.notice:IsShown() and UI.expanded == false)

-- next login on the same character: nothing
UI.Close()
ns, UI, C, L = Fresh(MiniGuildRadarCharDB)
H.RunTimers()
H.check("welcome_opens_once", not UI.frame:IsShown() and opens == 0)

-- no guild yet: wait, then show when guild info arrives
H.state.inGuild = false
ns, UI, C, L = Fresh(nil)
H.RunTimers()
H.check("no_guild_defers", not UI.frame:IsShown() and C.Get("welcomed") == false)
H.Fire("PLAYER_GUILD_UPDATE")
H.check("still_no_guild", not UI.frame:IsShown())
H.state.inGuild = true
H.Fire("PLAYER_GUILD_UPDATE")
H.check("guild_join_welcomes", UI.frame:IsShown() and UI.notice:IsShown() and C.Get("welcomed") == true)

-- in combat at the moment: wait for combat to end, and only once
H.state.inGuild, H.state.inCombat = true, true
ns, UI, C, L = Fresh(nil)
H.RunTimers()
H.check("combat_defers", not UI.frame:IsShown() and C.Get("welcomed") == false)
H.state.inCombat = false
H.Fire("PLAYER_REGEN_ENABLED")
H.check("after_combat_welcomes", UI.frame:IsShown() and opens == 1)
H.Fire("PLAYER_GUILD_UPDATE")
H.Fire("PLAYER_REGEN_ENABLED")
H.check("welcome_waits_for_combat_and_guild", opens == 1)

-- in combat and no guild: needs both
H.state.inGuild, H.state.inCombat = false, true
ns, UI, C, L = Fresh(nil)
H.RunTimers()
H.state.inCombat = false
H.Fire("PLAYER_REGEN_ENABLED")
H.check("combat_end_without_guild", not UI.frame:IsShown())
H.state.inGuild = true
H.Fire("PLAYER_GUILD_UPDATE")
H.check("guild_after_combat", UI.frame:IsShown() and opens == 1)

-- sharing blocked by another addon: no notice at all
H.state.inGuild, H.state.inCombat = true, false
H.loaded = { UnrealWorld = true }
ns, UI, C, L = Fresh(nil)
H.RunTimers()
H.Fire("PLAYER_GUILD_UPDATE")
H.check("blocked_no_welcome", not UI.frame:IsShown() and C.Get("welcomed") == false)
H.check("should_welcome_false", C.ShouldWelcome() == false)
H.loaded = {}

-- sharing already turned off: "your location is shared" would be false, so no notice
H.state.inGuild = false
ns, UI, C, L = Fresh(nil)
H.RunTimers()
C.Set("guildShare", false)
H.state.inGuild = true
H.Fire("PLAYER_GUILD_UPDATE")
H.check("share_off_no_welcome", not UI.frame:IsShown() and C.ShouldWelcome() == false)
C.Set("guildShare", true)
H.check("should_welcome_true", C.ShouldWelcome() == true)

H.done()
