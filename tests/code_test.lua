dofile("tests/harness.lua")
local ns = H.Load({ "Locale.lua", "Core.lua", "RoomCode.lua" })
local R = ns.RoomCode
local VALID = "23456789ABCDEFGR"

H.check("check_char_vectors", R.CheckChar("23456789ABCDEFG") == "R" and R.CheckChar("ZZZZZZZZZZZZZZZ") == "Z"
  and R.CheckChar("22222222222222Z") == "5")

local forms = { "uw-2345-6789-abcd-efgr", "23456789ABCDEFGR", "UW23456789ABCDEFGR", " 2345 6789 ABCD EFGR ",
  "UW-2345-6789-ABCD-EFGR" }
local allOk = true
for _, f in ipairs(forms) do if R.Parse(f) ~= VALID then allOk = false; print("  parse form failed: " .. f) end end
H.check("parse_forms", allOk)

local function Err(text)
  local code, err, len = R.Parse(text)
  return code, err, len
end
local c, e, n = Err("")
H.check("parse_empty", c == nil and e == "empty")
c, e = Err(nil)
H.check("parse_nil", c == nil and e == "empty")
c, e = Err("2345678901ABCDEF")
H.check("parse_bad", c == nil and e == "bad")
c, e, n = Err("2345")
H.check("parse_short", c == nil and e == "short" and n == 4)
c, e, n = Err("23456789ABCDEFGRR")
H.check("parse_long", c == nil and e == "long" and n == 17)
c, e = Err("23456789ABCDEFGS")
H.check("parse_typo", c == nil and e == "typo")

H.check("pretty", R.Pretty(VALID) == "UW-2345-6789-ABCD-EFGR")

local valid = true
for _ = 1, 200 do
  local code = R.NewCode()
  if R.Parse(code) ~= code then valid = false end
end
H.check("new_code_valid", valid)
H.check("new_code_rand", R.NewCode(function() return 0 end) == "222222222222222" .. R.CheckChar("222222222222222"))

local chan, pass = R.Chan(VALID)
H.check("chan", chan == "UW23456789" and pass == "ABCDEFGR")

H.check("is_room_channel", R.IsRoomChannel("UW23456789") and R.IsRoomChannel("uw23456789")
  and not R.IsRoomChannel("UW2345678") and not R.IsRoomChannel("General") and not R.IsRoomChannel(nil))

H.check("clean_name_pipes", R.CleanName("a|b\nc") == "ab c")
local long = string.rep("가", 40)
local cleaned = R.CleanName(long)
H.check("clean_name_32", cleaned == string.rep("가", 32))
H.check("clean_name_empty", R.CleanName("   ") == nil and R.CleanName(nil) == nil)

H.done()
