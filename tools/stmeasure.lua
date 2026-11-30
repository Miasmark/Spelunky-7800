-- stmeasure.lua: drive the scroll test and log every frame (tools/stmeasure.py runs it).
--   O      the log: frame cx cy spare headers runs drops done_line
--   SNAPS  frames to snapshot, "a,b,c"      END  the frame to exit on
--   SWEEP  1: sweep the level (right/left across, down 8 lines between), else hold still
-- Port tags are upper-case on the Atari fork.
local M = manager.machine
local P = M.ioport.ports
local cpu = M.devices[":maincpu"]
local mem = cpu.spaces["program"]
local function fld(n)
  for _, t in ipairs({":JOYSTICKS", ":BUTTONS", ":joysticks", ":buttons"}) do
    local f = P[t] and P[t].fields[n]
    if f then return f end
  end
end
local stick = {l = fld("P1 Left"), r = fld("P1 Right"), u = fld("P1 Up"), d = fld("P1 Down")}
local scr
for _, s in pairs(M.screens) do scr = s break end
local END = tonumber(os.getenv("END") or "3000")
local SWEEP = os.getenv("SWEEP") == "1"
local snaps = {}
for v in string.gmatch(os.getenv("SNAPS") or "", "%d+") do snaps[tonumber(v)] = true end
local out = io.open(os.getenv("O") or "st.log", "w")
out:write("frame cx cy spare headers runs drops done_line\n")
local frame = 0
local done_line = -1

local function line()
  local lines = scr.frame_period / scr.scan_period
  local left = scr:time_until_pos(0, 0) / scr.scan_period
  return math.floor((lines - left) % lines)
end

-- write taps (read taps miss ROM opcode fetches): DONEF ($78) is written at frame_done,
-- SHHI ($50) at the flip, after SHLO
-- the build's phases: MARK ($7A) is written as each starts; DONEF ends the last. The
-- time between writes, in CPU cycles (a nodma cart: no DMA, so all of it is the CPU's)
local phase, t0 = nil, nil
local ph_sum, ph_n, ph_max = {}, {}, {}
local ph3 = io.open("phase3.txt", "w")   -- the background runs' cost, every frame
local function ph_close()
  if phase then
    local c = (M.time:as_double() - t0) * 1789772.5
    if phase == 3 then ph3:write(string.format("%.0f\n", c)) end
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
  done_line = line()
  ph_close()
  phase = nil
  return d
end)
STOP2 = emu.add_machine_stop_notifier(function()
  ph3:close()
  local o = io.open("phases.txt", "w")
  for k = 1, 7 do
    if ph_n[k] then
      o:write(string.format("%d %.0f %.0f %d\n", k, ph_sum[k] / ph_n[k], ph_max[k], ph_n[k]))
    end
  end
  o:close()
end)
TAP_F = mem:install_write_tap(0x50, 0x50, "flip", function(a, d)
  local cx = mem:read_u8(0x40)
  local cy = mem:read_u8(0x41) + 256 * mem:read_u8(0x42)
  local spare = mem:read_u8(0x4F) + 256 * d
  out:write(string.format("%d %d %d %d %d %d %d %d\n", frame, cx, cy, spare,
    mem:read_u8(0x72), mem:read_u8(0x73), mem:read_u8(0x54), done_line))
  return d
end)

-- the sweep: a direction for each frame, worked out from the camera as it is
local dir = "r"
local down_left = 0
-- FAST=1 holds the button too: the cart scrolls 6 a frame (a set's runs then step up
-- to 2 columns between its builds)
local fire = fld("P1 Button 1")
local FAST = os.getenv("FAST") == "1"
local function set(k)
  for n, f in pairs(stick) do f:set_value(n == k and 1 or 0) end
  if fire then fire:set_value(FAST and 1 or 0) end
end
FD = emu.register_frame_done(function()
  frame = frame + 1
  if snaps[frame] then M.video:snapshot() end
  if SWEEP then
    local cx = mem:read_u8(0x40)
    local cy = mem:read_u8(0x41) + 256 * mem:read_u8(0x42)
    if down_left > 0 then
      set("d")
      down_left = down_left - 1
      if down_left == 0 then dir = (dir == "r") and "l" or "r" end
    elseif dir == "r" and cx >= 176 or dir == "l" and cx <= 0 then
      if cy >= 368 then M:exit() return end
      down_left = 4
      set("d")
    else
      set(dir)
    end
  else
    set(nil)
  end
  if frame >= END then M:exit() end
end)
STOP = emu.add_machine_stop_notifier(function() out:close() end)
