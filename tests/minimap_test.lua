dofile("tests/harness.lua")
local FILES = { "Locale.lua", "Core.lua", "Minimap.lua" }

local toggled = 0
local function Seed(extra)
  local ns = { UI = { Toggle = function() toggled = toggled + 1 end } }
  for k, v in pairs(extra or {}) do ns[k] = v end
  return ns
end

local function Lines()
  local t = {}
  for _, l in ipairs(GameTooltip._lines or {}) do t[l] = true end
  return t, GameTooltip._lines
end

MiniGuildRadarCharDB = nil
local ns = H.Load(FILES, Seed())
local L, C = ns.L, ns.Core
local b = MiniGroupRadarMinimapButton
H.check("minimap_button_exists", b ~= nil and b:IsShown() and b:GetParent() == Minimap)

-- left click toggles the popup
H.Click(b, "LeftButton")
H.check("minimap_click_toggles", toggled == 1)

-- dragging straight above the minimap centre saves 90 degrees
H.cursor = { 1800, 1100 }
b._scripts.OnDragStart(b)
if b._scripts.OnUpdate then b._scripts.OnUpdate(b, 0.01) end
b._scripts.OnDragStop(b)
H.check("minimap_drag_saves_angle", math.abs(C.Get("minimapAngle") - 90) < 0.5)
H.check("drag_does_not_toggle", toggled == 1)

-- placement follows the angle
C.Set("minimapAngle", 0)
ns.MinimapButton.Place()
local point, rel, relPoint, x, y = b:GetPoint()
H.check("minimap_place_uses_angle", point == "CENTER" and rel == Minimap and relPoint == "CENTER"
  and x > 0 and math.abs(y) < 0.01)

-- tooltip: sharing on / off / blocked, room count, hint last
b._scripts.OnEnter(b)
local set, list = Lines()
H.check("tooltip_title", list[1] == L.title)
H.check("tooltip_share_on", set[L.tipShareOn] == true)
H.check("tooltip_hint_last", list[#list] == L.tipHint)
H.check("tooltip_no_rooms_without_module", not set[L.tipRooms:format(0, 5)])
C.Set("guildShare", false)
b._scripts.OnEnter(b)
set = Lines()
H.check("tooltip_share_off", set[L.tipShareOff] == true)

local fakeRoom = { MAX = 5, List = function() return { { code = "A" }, { code = "B" } } end }
H.loaded = { UnrealWorld = true }
MiniGuildRadarCharDB = nil
ns = H.Load(FILES, Seed({ Room = fakeRoom }))
b = MiniGroupRadarMinimapButton
b._scripts.OnEnter(b)
set = Lines()
H.check("tooltip_blocked_reason", set[ns.L.blocked:format("UnrealWorld")] == true and not set[ns.L.tipShareOn])
H.check("tooltip_no_rooms_when_rooms_blocked", not set[ns.L.tipRooms:format(2, 5)])
H.loaded = {}
ns = H.Load(FILES, Seed({ Room = fakeRoom }))
b = MiniGroupRadarMinimapButton
b._scripts.OnEnter(b)
set = Lines()
H.check("tooltip_rooms_count", set[ns.L.tipRooms:format(2, 5)] == true)

H.done()
