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
               j = fld("P1 Button 1"), a = fld("P1 Button 2")}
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
  local names = {[1] = "Snake", [2] = "Bat", [3] = "SpiderHang", [4] = "Spider", [5] = "Caveman",
                 [6] = "GiantSpiderHang", [7] = "GiantSpider", [8] = "Scarab"}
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
  -- m: the money and the collected (global.money, global.collect; BCD on the cart)
  local function bcd(a) return tonumber(string.format("%02X%02X%02X", mem:read_u8(a + 2),
    mem:read_u8(a + 1), mem:read_u8(a)), 10) end
  pf = pf .. string.format(" m%d,%d,%X,%X", bcd(0x4E08), bcd(0x4E0B), mem:read_u8(0x4E06),
    mem:read_u8(0x4E07))
  -- i: the bombs (slot type 5) and thrown ropes (7, "r"), x,y (the slot keeps x - 4,
  -- y - 4), in slot order
  local it = {}
  for s = 0, mem:read_u8(0x1FC0) - 1 do
    local ty = mem:read_u8(0x4B00 + s)
    if ty == 16 or ty == 18 or ty == 19 then
      it[#it + 1] = string.format("%s%d,%d", ty == 18 and "r" or (ty == 19 and "a" or ""),
        mem:read_u8(0x4B20 + s) + 256 * mem:read_u8(0x4B40 + s) + 4,
        mem:read_u8(0x4B60 + s) + 256 * mem:read_u8(0x4B80 + s) + 4)
    end
  end
  pf = pf .. " i" .. table.concat(it, ";")
  -- q: the ropes (RCNT at $4E4C; x, y, segments at $4E50..): the top's x (the rope's
  -- + 8), y, the segments
  local rq, nseg = {}, 0
  for r = 0, mem:read_u8(0x4E4C) - 1 do
    rq[#rq + 1] = string.format("%d,%d", mem:read_u8(0x4E50 + r) + 256 * mem:read_u8(0x4E58 + r) + 8,
      mem:read_u8(0x4E60 + r) + 256 * mem:read_u8(0x4E68 + r))
    nseg = nseg + mem:read_u8(0x4E70 + r)
  end
  pf = pf .. " q" .. table.concat(rq, ";") .. "/" .. nseg
  -- k: the solids (GSOL less the destroyed and the push blocks' entries, + the blocks)
  local ns = mem:read_u8(0x7E53) + 256 * mem:read_u8(0x7E54)
  local nk = mem:read_u8(0x1F70)
  for e = 0, ns - 1 do
    local cx, cy = mem:read_u8(0x7400 + 2 * e), mem:read_u8(0x7401 + 2 * e)
    if cx ~= 0xFF and (mem:read_u8(0x6000 + cy * 43 + cx) & 31) ~= 3 then nk = nk + 1 end
  end
  pf = pf .. " k" .. nk
  local iv = {}
  local function sv(lo, hi) local v = lo + 256 * hi if v >= 32768 then v = v - 65536 end return v / 256 end
  for s = 0, mem:read_u8(0x1FC0) - 1 do
    local ty = mem:read_u8(0x4B00 + s)
    if ty == 16 or ty == 19 then
      iv[#iv + 1] = string.format("%.3f,%.3f", sv(mem:read_u8(0x4BA0 + s), mem:read_u8(0x4BC0 + s)),
        sv(mem:read_u8(0x4BE0 + s), mem:read_u8(0x4C00 + s)))
    end
  end
  pf = pf .. " v" .. table.concat(iv, ";")
  -- t: every treasure's x, y, sorted: the level's (LVNTR $5527; TRXL.. 48 each, TRK bit 7
  -- once taken or moving) and the moving ones' slots (types 20-23: x - 2, - 4, - 8, - 4 kept)
  local tl = {}
  for r = 0, mem:read_u8(0x5527) - 1 do
    if mem:read_u8(0x55E8 + r) < 128 then
      tl[#tl + 1] = {mem:read_u8(0x5528 + r) + 256 * mem:read_u8(0x5558 + r),
                     mem:read_u8(0x5588 + r) + 256 * mem:read_u8(0x55B8 + r)}
    end
  end
  for s = 0, mem:read_u8(0x1FC0) - 1 do
    local ty = mem:read_u8(0x4B00 + s)
    local o = ({[20] = 2, [21] = 4, [22] = 8, [23] = 4})[ty]
    if o then
      tl[#tl + 1] = {mem:read_u8(0x4B20 + s) + 256 * mem:read_u8(0x4B40 + s) + o,
                     mem:read_u8(0x4B60 + s) + 256 * mem:read_u8(0x4B80 + s) + o}
    end
  end
  table.sort(tl, function(p, q) return p[1] < q[1] or (p[1] == q[1] and p[2] < q[2]) end)
  local ts = {}
  for _, p in ipairs(tl) do ts[#ts + 1] = p[1] .. "," .. p[2] end
  pf = pf .. " t" .. table.concat(ts, ";")
  -- o: the rocks (R), jars (J), skulls (S): the level's still ones (GOFF $7A40, GNOFF
  -- $7E55: kind, spare, cx, cy, dx, dy) and the moved ones' slots (24-26); H the held
  local ol = {}
  local function sb(v) if v >= 128 then return v - 256 end return v end
  for e = 0, mem:read_u8(0x7E55) - 1 do
    local a = 0x7A40 + 6 * e
    local k = ({[34] = "R", [35] = "J", [41] = "S", [37] = "C", [2] = "T", [38] = "L",
                [49] = "K", [33] = "B", [32] = "P", [28] = "X"})[mem:read_u8(a)]
    if k == "T" and mem:read_u8(a + 1) == 0x80 then k = "t" end
    if k then
      ol[#ol + 1] = string.format("%s%d,%d", k, mem:read_u8(a + 2) * 16 + sb(mem:read_u8(a + 4)),
        mem:read_u8(a + 3) * 16 + sb(mem:read_u8(a + 5)))
    end
  end
  local hold = mem:read_u8(0x4DFD)
  for s = 0, mem:read_u8(0x1FC0) - 1 do
    local ty = mem:read_u8(0x4B00 + s)
    local k = ({[24] = "R", [25] = "S", [26] = "J", [27] = "C", [28] = "T", [29] = "L",
                [30] = "K", [31] = "B", [32] = "P", [33] = "X"})[ty]
    if k == "T" and mem:read_u8(0x4C60 + s) == 1 then k = "t" end
    if k then
      local o = (ty >= 26) and 8 or 4
      local oy = ({[31] = 6, [32] = 5})[ty] or o
      ol[#ol + 1] = string.format("%s%s%d,%d", (hold == s + 1) and "H" or "", k,
        mem:read_u8(0x4B20 + s) + 256 * mem:read_u8(0x4B40 + s) + o,
        mem:read_u8(0x4B60 + s) + 256 * mem:read_u8(0x4B80 + s) + oy)
    end
  end
  table.sort(ol)
  pf = pf .. " o" .. table.concat(ol, ";")
  if os.getenv("DBGV") then                -- (DBGV=1: the cavemen's speeds, for debugging)
    local wl = {}
    for s = 0, mem:read_u8(0x1FC0) - 1 do
      if mem:read_u8(0x4B00 + s) == 5 then
        wl[#wl + 1] = string.format("%.4f,%.4f", s16(mem:read_u8(0x4BA0 + s), mem:read_u8(0x4BC0 + s)) / 256,
          s16(mem:read_u8(0x4BE0 + s), mem:read_u8(0x4C00 + s)) / 256)
      end
    end
    pf = pf .. " w" .. table.concat(wl, ";")
  end
  out:write(string.format("%d %d %d %.4f %.4f %d b%s s%d v%d e%s %s\n", step,
    mem:read_u8(0xD8) + 256 * mem:read_u8(0xD9), mem:read_u8(0xDA) + 256 * mem:read_u8(0xDB),
    s16(mem:read_u8(0xDC), mem:read_u8(0xDD)) / 256, s16(mem:read_u8(0xDE), mem:read_u8(0xDF)) / 256,
    mem:read_u8(0xE4), table.concat(bl, ";"), mem:read_u8(0x4F) + 256 * mem:read_u8(0x50),
    mem:read_u8(0x1F98) + 256 * mem:read_u8(0x1F99), table.concat(en, ";"), pf))
  return d
end)
-- SNAPEVERY=n: a snapshot on the first frame of every nth step (it shows the lists the
-- step before built), into snap/ under the run's folder, in order
local snapevery, snaplast = tonumber(os.getenv("SNAPEVERY") or ""), -1
FD = emu.register_frame_done(function()
  local ts = time()
  if snapevery and ts ~= snaplast then
    snaplast = ts
    if ts % snapevery == 0 then M.video:snapshot() end
  end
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
-- PHSTEP=n: that step's own phase times too (phstep.txt: phase cycles count)
local phstep, ph_one = tonumber(os.getenv("PHSTEP") or ""), {}
local function ph_close()
  if phase then
    local c = (M.time:as_double() - t0) * 1789772.5
    if phstep and time() == phstep then
      local e = ph_one[phase] or {0, 0}
      ph_one[phase] = {e[1] + c, e[2] + 1}
    end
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
-- the step's real time (DMA and interrupts included): from the step's first MARK after a
-- DONEF to the DONEF, and the time from one step's start to the next (2 frames when on
-- time); steps.txt: step work interval (CPU cycles)
local st_t0, st_open, st_out = nil, false, io.open("steps.txt", "w")
TAP_S = mem:install_write_tap(0x7A, 0x7A, "stepstart", function(a, d)
  if not st_open then
    local now = M.time:as_double()
    if st_t0 then st_out:write(string.format(" %.0f\n", (now - st_t0) * 1789772.5)) end
    st_t0, st_open = now, true
    st_out:write(string.format("%d", time()))
  end
  return d
end)
TAP_E = mem:install_write_tap(0x78, 0x78, "stepend", function(a, d)
  if st_open and st_t0 then
    st_out:write(string.format(" %.0f", (M.time:as_double() - st_t0) * 1789772.5))
    st_open = false
  end
  return d
end)
STOP = emu.add_machine_stop_notifier(function()
  out:close()
  st_out:write("\n")
  st_out:close()
  if phstep then
    local q = io.open("phstep.txt", "w")
    for k = 1, 140 do
      if ph_one[k] then q:write(string.format("%d %.0f %d\n", k, ph_one[k][1], ph_one[k][2])) end
    end
    q:close()
  end
  local o = io.open("phases.txt", "w")
  for k = 1, 140 do
    if ph_n[k] then
      o:write(string.format("%d %.0f %.0f %d\n", k, ph_sum[k] / ph_n[k], ph_max[k], ph_n[k]))
    end
  end
  o:close()
end)
