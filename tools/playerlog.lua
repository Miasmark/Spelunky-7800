-- playerlog.lua: drive the game's player with a script and log every step
-- (tools/playercmp.py runs it beside tools/playertwin.py).
--   SCRIPT  frames:keys pairs, as playertwin.py: l r u d (stick), j (jump: the button)
--   O       the log: step x y xVel yVel state
-- The cart reads its input at the start of each step; the stick is set from the step
-- the cart is about to run (TIME, the steps begun so far, $E9/$EA).
local M = manager.machine
local P = M.ioport.ports
local mem = M.devices[":maincpu"].spaces["program"]
local function fld(n)
  for _, t in ipairs({":JOYSTICKS", ":BUTTONS", ":joysticks", ":buttons"}) do
    local f = P[t] and P[t].fields[n]
    if f then return f end
  end
end
local stick = {l = fld("P1 Left"), r = fld("P1 Right"), u = fld("P1 Up"), d = fld("P1 Down"),
               j = fld("P1 Button 1")}
local steps = {}
for n, keys in string.gmatch(os.getenv("SCRIPT") or "30:-", "(%d+):([%a%-]+)") do
  for _ = 1, tonumber(n) do steps[#steps + 1] = keys end
end
local out = io.open(os.getenv("O") or "player.log", "w")
out:write("step x y xVel yVel state\n")
local function s16(lo, hi)
  local v = lo + 256 * hi
  if v >= 32768 then v = v - 65536 end
  return v
end
-- the steps begun so far: oGame.time starts at 1 (its create event) and goes up one
-- as each step begins
local function time()
  local t = mem:read_u8(0xE9) + 256 * mem:read_u8(0xEA) - 1
  if t < 0 then t = 0 end   -- before reset has set it
  return t
end
TAP = mem:install_write_tap(0x8D, 0x8D, "pdone", function(a, d)
  local step = time() - 1
  local bl = {}
  for k = 0, mem:read_u8(0x1F70) - 1 do
    bl[#bl + 1] = string.format("%d,%d", mem:read_u8(0x1F20 + k) + 256 * mem:read_u8(0x1F30 + k),
      mem:read_u8(0x1F40 + k) + 256 * mem:read_u8(0x1F50 + k))
  end
  -- e: the enemy slots (src/enemies.asm): name,x,y,status; - gone, ? not ported
  local names = {[1] = "Snake", [2] = "Bat", [3] = "SpiderHang", [4] = "Spider"}
  local en = {}
  for k = 0, mem:read_u8(0x1FC0) - 1 do
    local t = mem:read_u8(0x4B00 + k)
    if t == 0 then en[#en + 1] = "-"
    elseif t == 255 then en[#en + 1] = "?"
    else
      en[#en + 1] = string.format("%s,%d,%d,%d", names[t] or "T" .. t,
        mem:read_u8(0x4B20 + k) + 256 * mem:read_u8(0x4B40 + k),
        mem:read_u8(0x4B60 + k) + 256 * mem:read_u8(0x4B80 + k), mem:read_u8(0x4C20 + k))
    end
  end
  -- s: the last step's spare idle loops (SHLO/SHHI, 14 cycles each)
  -- v: the verify build's count of wrong run bytes so far
  local pl = mem:read_u8(0x4DE0)
  if pl >= 128 then pl = pl - 256 end
  local pf = string.format("p%d,%d,%d,%d,%d", pl, mem:read_u8(0x4DE1), mem:read_u8(0x4DE3),
    mem:read_u8(0x4DE4), mem:read_u8(0x4DE6))
  out:write(string.format("%d %d %d %.4f %.4f %d b%s s%d v%d e%s %s\n", step,
    mem:read_u8(0xD8) + 256 * mem:read_u8(0xD9), mem:read_u8(0xDA) + 256 * mem:read_u8(0xDB),
    s16(mem:read_u8(0xDC), mem:read_u8(0xDD)) / 256, s16(mem:read_u8(0xDE), mem:read_u8(0xDF)) / 256,
    mem:read_u8(0xE4), table.concat(bl, ";"), mem:read_u8(0x4F) + 256 * mem:read_u8(0x50),
    mem:read_u8(0x1F98) + 256 * mem:read_u8(0x1F99), table.concat(en, ";"), pf))
  return d
end)
FD = emu.register_frame_done(function()
  local t = time()
  local keys = steps[t + 1]
  if keys == nil then M:exit() return end
  for k, f in pairs(stick) do
    if f then f:set_value(string.find(keys, k, 1, true) and 1 or 0) end
  end
end)
-- the step's phases: MARK ($7A) is written as each starts (src/game.asm: 1 blocks,
-- 8 player, 9 camera, 2 lists' start, 3 runs, 4 sprites, 5 ends, 6 DLL, 7 HUD) and
-- DONEF ($78) ends the last; their times in CPU cycles (exact on a --nodma cart)
local phase, t0 = nil, nil
local ph_sum, ph_n, ph_max = {}, {}, {}
local function ph_close()
  if phase then
    local c = (M.time:as_double() - t0) * 1789772.5
    ph_sum[phase] = (ph_sum[phase] or 0) + c
    ph_n[phase] = (ph_n[phase] or 0) + 1
    if c > (ph_max[phase] or 0) then ph_max[phase] = c end
  end
end
TAP_M = mem:install_write_tap(0x7A, 0x7A, "mark", function(a, d)
  ph_close()
  phase, t0 = d, M.time:as_double()
  return d
end)
TAP_D = mem:install_write_tap(0x78, 0x78, "done", function(a, d)
  ph_close()
  phase = nil
  return d
end)
STOP = emu.add_machine_stop_notifier(function()
  out:close()
  local o = io.open("phases.txt", "w")
  for k = 1, 60 do
    if ph_n[k] then
      o:write(string.format("%d %.0f %.0f %d\n", k, ph_sum[k] / ph_n[k], ph_max[k], ph_n[k]))
    end
  end
  o:close()
end)
