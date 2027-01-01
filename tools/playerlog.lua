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
-- the transition room (G3-9b, src/transition.asm): a line each room step, at TNSTP's
-- write ($216E: its step's end), to trans.log beside the log: k s<the script's step it
-- read: time() - 1, as the player's lines>
-- d<drawLoot> c<the 21 counters> m<moneyCount> h<hurryup> g<the next level> a<the people> t<its rows:
-- x,y,colour,text; the row's text from TNTX $1900 + 32 r, 31 glyphs>
local tout = nil
-- (tests: SPL_ROOMLV, the next level the room is told, 5, 9 or 13 for the tunnel man's;
-- SPL_TUNNEL, RTUN before: src/tunnelman.asm; at the room's create, drawLoot -2)
RTAP = mem:install_write_tap(0x2160, 0x2160, "troom", function(a, d)
  if d ~= 0xFE then return end
  local lv, tu = os.getenv("SPL_ROOMLV"), os.getenv("SPL_TUNNEL")
  if lv then mem:write_u8(0x4E00, tonumber(lv)) end
  if tu then
    local s = string.format("%06d", tonumber(tu))
    for k = 0, 2 do mem:write_u8(0x5FD6 + k, tonumber(s:sub(5 - 2 * k, 6 - 2 * k), 16)) end
  end
end)
TTAP = mem:install_write_tap(0x216E, 0x216E, "tstep", function(a, d)
  if d == 0 and tout == nil then return end   -- (the create's; later its 256th step)
  tstep_n = (tstep_n or -1) + 1
  if tout == nil then
    tout = io.open((os.getenv("O") or "player.log"):gsub("[^/\\]*$", "") .. "trans.log", "w")
  end
  local function bcd(a) return tonumber(string.format("%02X%02X%02X", mem:read_u8(a + 2),
    mem:read_u8(a + 1), mem:read_u8(a)), 10) end
  local cl = {}
  for k = 0, 20 do cl[#cl + 1] = tostring(mem:read_u8(0x2140 + k)) end
  local dl = mem:read_u8(0x2160)
  if dl >= 128 then dl = dl - 256 end
  local rows, ry, rx = {}, {48, 64, 80, 96, 112, 216}, {32, 32, 32, 32, 32, 128}
  local tm, tk = mem:read_u8(0x1D00), mem:read_u8(0x1D01)
  for r = 0, tm == 0 and 5 or 4 do
    local s = {}
    for k = 0, 30 do s[#s + 1] = string.char(mem:read_u8(0x1900 + 32 * r + k) + 32) end
    local txt = table.concat(s):gsub("%s+$", "")
    if txt ~= "" then
      rows[#rows + 1] = string.format("%d,%d,%s,%s", rx[r + 1], ry[r + 1], r == 0 and "Y" or "W", txt)
    end
  end
  -- (the tunnel man's talk: the rows whose zone shows a text list; the original's y, which
  -- is a line lower with three)
  if tm ~= 0 then
    local e, y = 0x1800, 7
    while y < 200 do y = y + (mem:read_u8(e) & 15) + 1; e = e + 3 end   -- (the zone at 200)
    for k = 0, 2 do
      local l = 256 * mem:read_u8(e + 1) + mem:read_u8(e + 2)
      e = e + 3
      if mem:read_u8(l + 11) == 0x60 then   -- (its third header a text)
        local s = {}
        for h = 0, 1 do
          local q = l + 10 + 5 * h
          for c = 0, 32 - (mem:read_u8(q + 3) & 31) - 1 do
            s[#s + 1] = string.char(mem:read_u8(0x1900 + mem:read_u8(q) + c) + 32) end
        end
        rows[#rows + 1] = string.format("%d,%d,%s,%s", 2 * mem:read_u8(l + 14),
          200 + 8 * k + (tk == 2 and 8 or 0), mem:read_u8(l + 13) >= 0xE0 and "Y" or "W",
          (table.concat(s):gsub("%s+$", "")))
      end
    end
  end
  local n = "-"
  if tm ~= 0 then n = tk .. "," .. bcd(0x1D02) end
  n = n .. "," .. bcd(0x5FD6)
  -- (the people, G3-9d: oPDummy, oDamselKiss, oHeart, as tools/transtwin.py names them)
  local f, hx, kt, ht = mem:read_u8(0x2177), mem:read_u8(0x2176), mem:read_u8(0x217B), mem:read_u8(0x217D)
  local him = f < 6 and "sRunLeft." .. f or f == 6 and "sStandLeft.0" or "sPExit." .. (f - 7)
  him = mem:read_u8(0x2179) == 16 and "-" or string.format("%s.%d.184", him, 2 * hx + 8)
  local her = mem:read_u8(0x217A) == 0 and "-"
    or (kt > 0 and "sDamselKissL." .. ((kt + 1) >> 1) or "sDamselLeft.0") .. ".184.184"
  local heart = ht == 0 and "-" or string.format("sSmoochHeart.%d.176.%d", ht & 1, 177 - ht)
  -- (Kali's ball and its four links: the last header of the zone at y 176, TNLBL)
  local ball, be, by = "-", 0x1800, 7
  while by < 176 do by = by + (mem:read_u8(be) & 15) + 1; be = be + 3 end
  local bl = 256 * mem:read_u8(be + 1) + mem:read_u8(be + 2) + 35
  if mem:read_u8(bl + 3) < 160 then
    local bx, col, q, c = 2 * (mem:read_u8(bl + 3) + 3), mem:read_u8(bl), 0, 16
    while c < col do c = c + ((2 * q + 12) >> 2); q = q + 1 end    -- (the picture: how far he is)
    ball = bx .. ",186"
    for k = 1, 4 do ball = ball .. string.format(";%d,%d", bx + (q * k >> 1), (744 - 2 * k) >> 2) end
  end
  tout:write(string.format("%d s%d d%d c%s m%d h%d g%d n%s a%s b%s t%s\n", tstep_n, time() - 1, dl,
    table.concat(cl, ","), bcd(0x2169), mem:read_u8(0x2168), mem:read_u8(0x216D), n,
    him .. "/" .. her .. "/" .. heart, ball,
    table.concat(rows, ";")))
  tout:flush()
  if mem:read_u8(0x216D) ~= 0 then M:exit() end   -- (the next level: the run ends here)
end)
-- (tests: SPL_COUNT, the 21 counters, and SPL_XMONEY, poked in before the first step's
-- line, as tools/playertwin.py sets them at the level's start)
TAP = mem:install_write_tap(0x8D, 0x8D, "pdone", function(a, d)
  local step = time() - 1
  if step < 0 then             -- (each call before the first step: the last one is after
                               --   the game's clears)
    local sc = os.getenv("SPL_COUNT")
    if sc then
      local k = 0
      for v in sc:gmatch("%d+") do mem:write_u8(0x2140 + k, tonumber(v)); k = k + 1 end
    end
  end
  if step <= 0 then            -- (xmoney: the level's start clears it, after those)
    local xm = os.getenv("SPL_XMONEY")
    if xm then
      local s = string.format("%06d", tonumber(xm))
      for k = 0, 2 do mem:write_u8(0x2159 + k, tonumber(s:sub(5 - 2 * k, 6 - 2 * k), 16)) end
    end
  end
  -- (the extended stats, STB $46A0: 48 two-byte BCD counts; a line to cart.stats when one changes)
  local sl = {}
  for k = 0, 47 do
    sl[#sl + 1] = tostring(tonumber(string.format("%02X%02X", mem:read_u8(0x46A1 + 2 * k), mem:read_u8(0x46A0 + 2 * k)), 10))
  end
  sl = table.concat(sl, ",")
  if sl ~= stat_last then
    stat_f = stat_f or io.open("cart.stats", "w")
    stat_f:write(step .. " " .. sl .. "\n"); stat_f:flush()
    stat_last = sl
  end
  local bl = {}
  for k = 0, mem:read_u8(0x1F70) - 1 do
    bl[#bl + 1] = string.format("%d,%d", mem:read_u8(0x1F20 + k) + 256 * mem:read_u8(0x1F30 + k),
      mem:read_u8(0x1F40 + k) + 256 * mem:read_u8(0x1F50 + k))
  end
  -- e: the enemy slots (src/enemies.asm): name,x,y,status; - gone, ? not ported
  local names = {[1] = "Snake", [2] = "Bat", [3] = "SpiderHang", [4] = "Spider", [5] = "Caveman",
                 [6] = "GiantSpiderHang", [7] = "GiantSpider", [8] = "Scarab", [9] = "Shopkeeper",
                 [10] = "Skeleton"}
  local en = {}
  for k = 0, mem:read_u8(0x1FC0) - 1 do
    local t = mem:read_u8(0x4B00 + k)
    if t == 0 then en[#en + 1] = "-"
    elseif t == 255 then en[#en + 1] = "?"
    else
      en[#en + 1] = string.format("%s,%d,%d,%d", names[t] or "T" .. t,
        mem:read_u8(0x4B20 + k) + 256 * mem:read_u8(0x4B40 + k),
        mem:read_u8(0x4B60 + k) + 256 * mem:read_u8(0x4B80 + k), mem:read_u8(0x4C20 + k))
      if os.getenv("SPL_EDBG") then          -- (debugging: counter, stream state)
        en[#en] = en[#en] .. string.format(",c%d,r%02x%02x", mem:read_u8(0x4C40 + k),
          mem:read_u8(0x4CC0 + k), mem:read_u8(0x4CA0 + k))
        if os.getenv("SPL_EDBG") == "2" then  -- (2: active, hp, alarm 1 too: the cart only)
          en[#en] = en[#en] .. string.format(",a%d,h%d,b%d,v%02x%02x", mem:read_u8(0x4D20 + k),
            mem:read_u8(0x4C80 + k), mem:read_u8(0x4D60 + k), mem:read_u8(0x4BC0 + k), mem:read_u8(0x4BA0 + k))
        end
      end
    end
  end
  -- s: the last step's spare idle loops (SHLO/SHHI, 14 cycles each)
  -- v: the verify build's count of wrong run bytes so far
  local pl = mem:read_u8(0x4DE0)
  if pl >= 128 then pl = pl - 256 end
  local inv = mem:read_u8(0x4DE1)          -- ($FF: the ghost's 9999, never counted dead; G3-8)
  if inv == 255 then inv = 9999 end
  local pf = string.format("p%d,%d,%d,%d,%d", pl, inv, mem:read_u8(0x4DE3),
    mem:read_u8(0x4DE4), mem:read_u8(0x4DE6))
  -- m: the money and the collected (global.money, global.collect; BCD on the cart)
  local function bcd(a) return tonumber(string.format("%02X%02X%02X", mem:read_u8(a + 2),
    mem:read_u8(a + 1), mem:read_u8(a)), 10) end
  pf = pf .. string.format(" m%d,%d,%d,%d,%02X%02X", bcd(0x4E08), bcd(0x4E0B), mem:read_u8(0x4E06),
    mem:read_u8(0x4E07), mem:read_u8(0x5FF9), mem:read_u8(0x5FF8))   -- (EQF2 EQF: G1-7)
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
  -- q: the ropes (RCNT at $4E4C; x, y, segments: src/player.asm RPXL): the top's x (the rope's
  -- + 8), y, the segments
  local rq, nseg = {}, 0
  for r = 0, mem:read_u8(0x4E4C) - 1 do
    rq[#rq + 1] = string.format("%d,%d", mem:read_u8(0x4E50 + r) + 256 * mem:read_u8(0x4E60 + r) + 8,
      mem:read_u8(0x7320 + r) + 256 * mem:read_u8(0x7330 + r))
    nseg = nseg + mem:read_u8(0x69F0 + r)
  end
  pf = pf .. " q" .. table.concat(rq, ";") .. "/" .. nseg
  -- k: the solids (GSOL less the destroyed and the push blocks' entries, + the blocks)
  local ns = mem:read_u8(0x7E53) + 256 * mem:read_u8(0x7E54)
  local nk = mem:read_u8(0x1F70)
  for e = 0, ns - 1 do
    local cx, cy = mem:read_u8(0x7400 + 2 * e), mem:read_u8(0x7401 + 2 * e)
    if cx ~= 0xFF and (mem:read_u8(0x6000 + cy * 43 + cx) & 31) ~= 3 then nk = nk + 1 end
  end
  for s = 0, mem:read_u8(0x1FC0) - 1 do      -- (the boulder: an oSolid too, G3)
    if mem:read_u8(0x4B00 + s) == 58 then nk = nk + 1 end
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
    local k = ({[2] = "T", [14] = "N", [15] = "j", [16] = "c", [17] = "G", [18] = "Y", [19] = "g", [20] = "s", [21] = "W", [22] = "F", [23] = "m", [24] = "p", [25] = "b", [26] = "k", [27] = "M", [28] = "X", [29] = "A", [30] = "o", [31] = "a", [32] = "P", [33] = "B", [34] = "R", [35] = "J", [37] = "C", [38] = "L", [41] = "S", [49] = "K", [9] = "D", [3] = "I", [50] = "q"})[mem:read_u8(a)]   -- (tools/g1kinds.py)
    if k == "T" and mem:read_u8(a + 1) == 0x80 then k = "t" end
    if k == "D" then k = string.format("D%d00", mem:read_u8(a + 1)) end   -- (a still die: its value)
    if k then
      ol[#ol + 1] = string.format("%s%d,%d", k, mem:read_u8(a + 2) * 16 + sb(mem:read_u8(a + 4)),
        mem:read_u8(a + 3) * 16 + sb(mem:read_u8(a + 5)))
    end
  end
  local hold = mem:read_u8(0x4DFD)
  for s = 0, mem:read_u8(0x1FC0) - 1 do
    local ty = mem:read_u8(0x4B00 + s)
    local k = ({[24] = "R", [25] = "S", [26] = "J", [27] = "C", [28] = "T", [29] = "L", [30] = "K", [31] = "B", [32] = "P", [33] = "X", [37] = "G", [38] = "N", [39] = "j", [40] = "c", [41] = "Y", [42] = "g", [43] = "s", [44] = "W", [45] = "F", [46] = "m", [47] = "p", [48] = "b", [49] = "k", [50] = "M", [51] = "A", [52] = "o", [53] = "a", [54] = "U", [55] = "Z", [56] = "D", [57] = "I", [59] = "q", [60] = "f", [61] = "l", [62] = "r", [63] = "h", [64] = "O"})[ty]   -- (tools/g1kinds.py)
    if k == "T" and mem:read_u8(0x4C60 + s) == 1 then k = "t" end
    if k == "D" then                       -- (a die, G2: EFACE bits 0-2 value, 3 rolled, 4 rolling)
      local f = mem:read_u8(0x4C60 + s)
      k = string.format("D%d%d%d", f & 7, (f >> 3) & 1, (f >> 4) & 1)
    end
    if k then
      local o = (ty >= 26 and ty ~= 60) and 8 or 4
      local oy = ({[31] = 6, [32] = 5, [37] = 4, [38] = 6, [41] = 12, [43] = 6, [44] = 4, [45] = 4, [47] = 6, [48] = 6, [49] = 6, [50] = 6, [52] = 6, [53] = 6, [54] = 6, [57] = 12, [61] = 12, [62] = 12, [63] = 4, [64] = 10})[ty] or o   -- (origin y: g1kinds.py)
      ol[#ol + 1] = string.format("%s%s%d,%d", (hold == s + 1) and "H" or "", k,
        mem:read_u8(0x4B20 + s) + 256 * mem:read_u8(0x4B40 + s) + o,
        mem:read_u8(0x4B60 + s) + 256 * mem:read_u8(0x4B80 + s) + oy)
    end
  end
  table.sort(ol, function(a, b)          -- (byte order, as the twin's Python sort:
    local n = math.min(#a, #b)           --   Lua's < follows the locale)
    for i = 1, n do
      local x, y = a:byte(i), b:byte(i)
      if x ~= y then return x < y end
    end
    return #a < #b
  end)
  pf = pf .. " o" .. table.concat(ol, ";")
  -- d: the damsel (slot type 34, src/damsel.asm): status, x, y, facing, sprite.frame
  -- (EAL1; EANL tenths), counter (ERNL), hp; "HELP!" (type 35): h x, y
  local dl = {}
  local DMNF = {1, 10, 4, 5, 1, 1, 1, 1, 1, 1, 16, 17, 10}
  for s = 0, mem:read_u8(0x1FC0) - 1 do
    local ty = mem:read_u8(0x4B00 + s)
    local x = mem:read_u8(0x4B20 + s) + 256 * mem:read_u8(0x4B40 + s) + 8
    local y = mem:read_u8(0x4B60 + s) + 256 * mem:read_u8(0x4B80 + s) + 8
    if y >= 32768 then y = y - 65536 end
    if ty == 34 then
      local sp = mem:read_u8(0x4D60 + s)
      local hp = mem:read_u8(0x4C80 + s)
      if hp >= 128 then hp = hp - 256 end
      dl[#dl + 1] = string.format("%d,%d,%d,%d,%d.%d,%d,%d", mem:read_u8(0x4C20 + s) & 0x7F, x, y,
        mem:read_u8(0x4C60 + s), sp, (mem:read_u8(0x4CE0 + s) // 10) % (DMNF[sp + 1] or 1),
        mem:read_u8(0x4CA0 + s), hp)
      if os.getenv("DBGD") then             -- (DBGD=1: her yVel, ESTRT, flags)
        dl[#dl] = dl[#dl] .. string.format(",yv%.4f,r%d,f%d",
          s16(mem:read_u8(0x4BE0 + s), mem:read_u8(0x4C00 + s)) / 256,
          mem:read_u8(0x4DA0 + s), mem:read_u8(0x4F20 + s))
      end
    elseif ty == 35 then
      dl[#dl + 1] = string.format("h%d,%d", x, y)
    end
  end
  table.sort(dl)
  pf = pf .. " d" .. table.concat(dl, ";")
  -- u: the bullets (slot type 36: oBullet): x = the slot's x + 4, y = the slot's y, sorted
  local ul = {}
  for s = 0, mem:read_u8(0x1FC0) - 1 do
    if mem:read_u8(0x4B00 + s) == 36 then
      local y = mem:read_u8(0x4B60 + s) + 256 * mem:read_u8(0x4B80 + s)
      if y >= 32768 then y = y - 65536 end
      ul[#ul + 1] = {mem:read_u8(0x4B20 + s) + 256 * mem:read_u8(0x4B40 + s) + 4, y}
    end
  end
  table.sort(ul, function(a, b) return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]) end)
  local us = {}
  for _, v in ipairs(ul) do us[#us + 1] = string.format("%d,%d", v[1], v[2]) end
  pf = pf .. " u" .. table.concat(us, ";")
  -- (SPL_GDBG="c0,c1,r0,r1": the map's solids (GSOL) in those cells, for debugging)
  if os.getenv("SPL_GDBG") then
    local c0, c1, r0, r1 = string.match(os.getenv("SPL_GDBG"), "(%d+),(%d+),(%d+),(%d+)")
    c0, c1, r0, r1 = tonumber(c0), tonumber(c1), tonumber(r0), tonumber(r1)
    local gl = {}
    for e = 0, ns - 1 do
      local cx, cy = mem:read_u8(0x7400 + 2 * e), mem:read_u8(0x7401 + 2 * e)
      if cx ~= 0xFF and cx >= c0 and cx <= c1 and cy >= r0 and cy <= r1 and
         (mem:read_u8(0x6000 + cy * 43 + cx) & 31) ~= 3 then gl[#gl + 1] = cx .. "," .. cy end
    end
    table.sort(gl)
    pf = pf .. " G" .. table.concat(gl, ";")
  end
  -- (SPL_DARKLOG=1, tools/darkcmp.py: the picture last built: its dimming (0 lit), COL, R,
  -- KMAX, then each zone's lit spans; src/dark.asm)
  if os.getenv("SPL_DARKLOG") then
    local set = 1 - mem:read_u8(0x47)     -- (BUILD: the next one)
    local dt = {}
    for z = 0, mem:read_u8(0x48) do
      local sp = {}
      for k = 0, mem:read_u8(0x4594 + z) - 1 do
        sp[#sp + 1] = mem:read_u8(0x45A0 + z + 12 * k) .. "-" .. mem:read_u8(0x45C4 + z + 12 * k)
      end
      dt[#dt + 1] = table.concat(sp, ",")
    end
    pf = pf .. string.format(" D%d,%d,%d;", mem:read_u8(0x5FEA + set), mem:read_u8(0x44), mem:read_u8(0x45)) .. table.concat(dt, ";")
  end
  -- (SPL_DDBG=1: each die slot's xVel, yVel (8.8) and ESTRT, for debugging)
  if os.getenv("SPL_DDBG") then
    local ql = {}
    for s = 0, mem:read_u8(0x1FC0) - 1 do
      if mem:read_u8(0x4B00 + s) == 56 or mem:read_u8(0x4B00 + s) == 58 then
        ql[#ql + 1] = string.format("%.5f,%.5f,%d", s16(mem:read_u8(0x4BA0 + s), mem:read_u8(0x4BC0 + s)) / 256,
          s16(mem:read_u8(0x4BE0 + s), mem:read_u8(0x4C00 + s)) / 256, mem:read_u8(0x4DA0 + s))
      end
    end
    pf = pf .. string.format(" T%d", mem:read_u8(0xE9) + 256 * mem:read_u8(0xEA))
    pf = pf .. " Q" .. table.concat(ql, ";")
    local pl = {}                          -- (the dice house's prize: entries with byte 2,
    for e = 0, mem:read_u8(0x7E55) - 1 do  --   item slots with EFACE bit 6)
      local a = 0x7A40 + 6 * e
      if mem:read_u8(a) ~= 0 and mem:read_u8(a) < 128 and mem:read_u8(a + 1) == 2 then
        pl[#pl + 1] = string.format("e%d:%d", e, mem:read_u8(a))
      end
    end
    for s = 0, mem:read_u8(0x1FC0) - 1 do
      local ty = mem:read_u8(0x4B00 + s)
      if ty >= 24 and ty < 255 and (mem:read_u8(0x4C60 + s) & 0x40) ~= 0 then
        pl[#pl + 1] = string.format("s%d:%d", s, ty)
      end
    end
    pf = pf .. " P" .. table.concat(pl, ";")
  end
  -- z: the boulder (G3-3) and the armed tiki head (TIKIT $7FE8 > 0: "a" and its place,
  -- its thing entry TIKIE $7FE9)
  local zl = {}
  for s = 0, mem:read_u8(0x1FC0) - 1 do      -- (the boulders: slot type 58, x, y + 16)
    if mem:read_u8(0x4B00 + s) == 58 then
      local y = mem:read_u8(0x4B60 + s) + 256 * mem:read_u8(0x4B80 + s)
      if y >= 32768 then y = y - 65536 end
      zl[#zl + 1] = string.format("%d,%d", mem:read_u8(0x4B20 + s) + 256 * mem:read_u8(0x4B40 + s) + 16,
        y + 16)
    end
  end
  local tk = mem:read_u8(0x7FE8) > 0 and "a" or (mem:read_u8(0x7FEB) > 0 and "h" or nil)
  if tk then                               -- (armed: TIKIT $7FE8; its hole: TIKIH $7FEB)
    local a = 0x7A40 + 6 * mem:read_u8(0x7FE9)
    zl[#zl + 1] = string.format("%s%d,%d", tk, mem:read_u8(a + 2) * 16 + sb(mem:read_u8(a + 4)),
      mem:read_u8(a + 3) * 16 + sb(mem:read_u8(a + 5)))
  end
  pf = pf .. " z" .. table.concat(zl, ";")
  -- r: the dice house's bet (PBET $7EA4-$7EA5: four BCD digits, low byte first, as the
  -- money; src/game.asm, G2-7)
  pf = pf .. string.format(" r%d", tonumber(string.format("%02X%02X", mem:read_u8(0x7EA5),
    mem:read_u8(0x7EA4))) or -1)
  -- h: the ghost (G3-8: GHS $7EAD 1 attack, 2 its disappear (the original's status 0);
  -- GHXL/H $7EB0-$7EB1, GHYL/H $7EB3-$7EB4, the whole pixels)
  local ghs = mem:read_u8(0x7EAD)
  if ghs ~= 0 then
    pf = pf .. string.format(" h%d,%d,%d", mem:read_u8(0x7EB0) + 256 * mem:read_u8(0x7EB1),
      s16(mem:read_u8(0x7EB3), mem:read_u8(0x7EB4)), ghs == 1 and 1 or 0)
  else
    pf = pf .. " h"
  end
  -- y: with a jetpack, a cape or a parachute had (EQF $5FF8 bits 5, 6, EQF2 $5FF9 bit 0):
  -- the fuel, kJumped, the cape open, a parachute open ($7EF0-$7EF3; G5)
  -- P x, y, frame: it, open; U x, y: the used one ($7EF7-$7EFB); E x, y: with the compass
  -- (EQF bit 7), the exit (its cell $7EFE, $7EC7)
  local pao, pau = mem:read_u8(0x7EF3), mem:read_u8(0x7EF7)
  if (mem:read_u8(0x5FF8) & 0xE0) ~= 0 or (mem:read_u8(0x5FF9) & 1) ~= 0 or pao ~= 0 or pau ~= 0 then
    pf = pf .. string.format(" y%d,%d,%d,%d", mem:read_u8(0x7EF0),
      (mem:read_u8(0x5FF8) & 0x60) ~= 0 and mem:read_u8(0x7EF1) or 0,
      mem:read_u8(0x7EF2), pao ~= 0 and 1 or 0)
    local pux, puy = s16(mem:read_u8(0x7EF8), mem:read_u8(0x7EF9)), s16(mem:read_u8(0x7EFA), mem:read_u8(0x7EFB))
    if pao == 1 then pf = pf .. string.format(",P%d,%d,1", pux, puy)
    elseif pao ~= 0 then pf = pf .. string.format(",P%d,%d,%d", s16(mem:read_u8(0xD8), mem:read_u8(0xD9)) - 8, s16(mem:read_u8(0xDA), mem:read_u8(0xDB)) - 16, pao) end
    if pau ~= 0 then pf = pf .. string.format(",U%d,%d", pux, puy) end
    if (mem:read_u8(0x5FF8) & 0x80) ~= 0 then
      pf = pf .. string.format(",E%d,%d", 16 * mem:read_u8(0x7EFE), 16 * mem:read_u8(0x7EC7))
    end
  else
    pf = pf .. " y"
  end
  -- c: the loot and kill counters (G3-9: CNT $2140-$2154, 21); l: xmoney (XMON
  -- $2159-$215B), the game's steps (GTM * 2000 + GT), the level's (LTM * 2000 + LSTEP)
  local cl = {}
  for k = 0, 20 do cl[#cl + 1] = tostring(mem:read_u8(0x2140 + k)) end
  pf = pf .. " c" .. table.concat(cl, ",")
  pf = pf .. string.format(" l%d,%d,%d", bcd(0x2159),
    mem:read_u8(0x2157) * 2000 + mem:read_u8(0x2155) + 256 * mem:read_u8(0x2156),
    mem:read_u8(0x2158) * 2000 + mem:read_u8(0x4E02) + 256 * mem:read_u8(0x4E03))
  -- a: the player's image_index (ANIM $FB-$FC) and image_speed (IMS $1F06-$1F07); "-"
  -- while leaving (PEXIT $4E05; the original's sPExit), G3-9b2
  if mem:read_u8(0x4E05) ~= 0 then
    pf = pf .. " a-"
  else
    pf = pf .. string.format(" a%.4f,%.4f", (mem:read_u8(0xFB) + 256 * mem:read_u8(0xFC)) / 256,
      (mem:read_u8(0x1F06) + 256 * mem:read_u8(0x1F07)) / 256)
  end
  -- j: the crime (SKCRIME $213F: bits 0-6 thiefLevel, bit 7 murderer), then each shopkeeper
  -- (slot type 9): sprite.frame (ESPR, EANH), facing, hasGun (ECFL bit 7), angered (G4)
  local sk = mem:read_u8(0x213F)
  local SKNF = {[0] = 1, 6, 6, 1, 1, 1, 1, 1, 6, 1, 7}   -- (each sprite's frames)
  local jl = {string.format("%d,%d", sk & 127, sk >> 7)}
  for k = 0, mem:read_u8(0x1FC0) - 1 do
    if mem:read_u8(0x4B00 + k) == 9 then
      jl[#jl + 1] = string.format("%d.%d,%d,%d,%d", mem:read_u8(0x4D80 + k),
        mem:read_u8(0x4D00 + k) % (SKNF[mem:read_u8(0x4D80 + k)] or 1),
        mem:read_u8(0x4C60 + k), mem:read_u8(0x4F20 + k) >> 7, mem:read_u8(0x51A7 + k) > 0 and 1 or 0)
    end
  end
  pf = pf .. " j" .. table.concat(jl, ";")
  -- n: every live ported enemy (types 1-9), sorted (enemies made in play too; G3-6)
  local nl = {}
  for k = 0, mem:read_u8(0x1FC0) - 1 do
    local t = mem:read_u8(0x4B00 + k)
    if t >= 1 and t <= 10 then
      nl[#nl + 1] = string.format("%s,%d,%d,%d", names[t],
        mem:read_u8(0x4B20 + k) + 256 * mem:read_u8(0x4B40 + k),
        mem:read_u8(0x4B60 + k) + 256 * mem:read_u8(0x4B80 + k), mem:read_u8(0x4C20 + k))
    end
  end
  table.sort(nl)
  pf = pf .. " n" .. table.concat(nl, ";")
  if os.getenv("SPL_HPLOG") then           -- (the enemies' hp, sorted: EHP $4C80, signed)
    local hl = {}
    for k = 0, mem:read_u8(0x1FC0) - 1 do
      local t = mem:read_u8(0x4B00 + k)
      if t >= 1 and t <= 10 then
        hl[#hl + 1] = string.format("%s,%d,%d", names[t],
          mem:read_u8(0x4B20 + k) + 256 * mem:read_u8(0x4B40 + k), sb(mem:read_u8(0x4C80 + k)))
      end
    end
    table.sort(hl)
    pf = pf .. " H" .. table.concat(hl, ";")
  end
  if os.getenv("SPL_WLOG") then            -- (the whips, the slash: WFRONT, WPRE, WPK $4E1D)
    local w, p, k = mem:read_u8(0x4E1D), mem:read_u8(0x4E1E), mem:read_u8(0x4E1F)
    local wl = {}
    for b = 0, 2 do
      if (p >> b) & 1 == 1 then
        wl[#wl + 1] = (k >= 10 and "n" or (k >= 6 and "m" or "p")) .. (k % 2 == 0 and "R" or "L")
      end
    end
    if w >= 0x20 and w % 16 >= 9 then
      wl[#wl + 1] = "h" .. (w % 16 == 9 and "R" or "L") .. (7 - w // 16) // 2
    elseif w >= 0x20 then wl[#wl + 1] = "s" .. (w % 16 == 5 and "R" or "L") .. (4 - w // 16)
    elseif w > 0 and w < 0x10 then wl[#wl + 1] = "w" .. (w == 1 and "R" or "L") end
    local nw = 0                           -- (/ the webs left: GOFF's entries of GO_WEB)
    for i = 0, mem:read_u8(0x7E55) - 1 do
      if mem:read_u8(0x7A40 + 6 * i) == 36 then nw = nw + 1 end
    end
    table.sort(wl)
    pf = pf .. " W" .. table.concat(wl, ";") .. "/" .. nw
  end
  if os.getenv("SPL_BALLLOG") then         -- (Kali's ball, BALLS $47D2: x, y, xVel, yVel)
    local k = mem:read_u8(0x47D2)
    pf = pf .. " B" .. (k == 0 and "" or string.format("%d,%d,%.3f,%.3f",
      mem:read_u8(0x4B1F + k) + 256 * mem:read_u8(0x4B3F + k) + 8,
      mem:read_u8(0x4B5F + k) + 256 * mem:read_u8(0x4B7F + k) + 10,
      s16(mem:read_u8(0x4B9F + k), mem:read_u8(0x4BBF + k)) / 256,
      s16(mem:read_u8(0x4BDF + k), mem:read_u8(0x4BFF + k)) / 256))
  end
  if os.getenv("SPL_BLOG") then            -- (the web balls, the webs they left: NWB $5FDA, WBLS
    local bl = {}                          --   $5FDD; ESPR 0 b, 1 c frame, 2 w; ball: x, y + 8)
    for i = 0, mem:read_u8(0x5FDA) - 1 do
      local k = mem:read_u8(0x5FDD + i)
      local st = mem:read_u8(0x4D80 + k)
      local x = mem:read_u8(0x4B20 + k) + 256 * mem:read_u8(0x4B40 + k)
      local y = mem:read_u8(0x4B60 + k) + 256 * mem:read_u8(0x4B80 + k)
      if st == 2 then bl[#bl + 1] = string.format("w%d,%d", x, y)
      elseif st == 1 then bl[#bl + 1] = string.format("c%d,%d,%d", mem:read_u8(0x4C40 + k), x + 8, y + 8)
      else bl[#bl + 1] = string.format("b%d,%d", x + 8, y + 8) end
    end
    table.sort(bl)
    pf = pf .. " V" .. table.concat(bl, ";")
  end
  -- f: global.favor (FAVORL/H $5FFA-$5FFB, signed) and kaliGift ($5FFC; src/kali.asm, G3-5)
  pf = pf .. string.format(" f%d,%d", s16(mem:read_u8(0x5FFA), mem:read_u8(0x5FFB)),
    mem:read_u8(0x5FFC))
  -- g: the message (src/mines2.asm msg_show): MSGT ($1F9B), then each line read back from
  -- its list's headers (MSGL1 $1918, MSGL2 $1924: address, width; glyph code + 32)
  local function mline(o)
    local s = ""
    for _ = 1, 2 do
      if mem:read_u8(o + 1) == 0 then break end
      local a = mem:read_u8(o) + 256 * mem:read_u8(o + 2)
      local w = 32 - (mem:read_u8(o + 3) & 31)
      for k = 0, w - 1 do s = s .. string.char(mem:read_u8(a + k) + 32) end
      o = o + 5
    end
    return (s:gsub(" ", "_"))
  end
  local mt = mem:read_u8(0x1F9B)
  if mt > 0 then
    pf = pf .. string.format(" g%d:%s|%s", mt, mline(0x1948), mline(0x1954))
  else
    pf = pf .. " g0"
  end
  if os.getenv("DBGV") then                -- (DBGV=1: the cavemen's speeds, for debugging)
    local wl = {}
    for s = 0, mem:read_u8(0x1FC0) - 1 do
      local ty = mem:read_u8(0x4B00 + s)
      if ty == 5 or (os.getenv("DBGV") == "s" and ty == 9) then           -- (9: ET_SHOP)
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
-- DBGW=1: every write to the damsel's y (EYL, $4B60+), counter (ERNL, $4CA0+) and yVel's
-- high byte (EVYH, $4C00+), with the step, the PC and the slot's y then, into dbgw.txt
-- (for debugging); DBGWT=n: slots of type n instead (34, the damsel)
if os.getenv("DBGW") then
  local wf = io.open("dbgw.txt", "w")
  local wt = tonumber(os.getenv("DBGWT") or "") or 34
  local cpu = M.devices[":maincpu"]
  local function dmw(base, nm)
    return mem:install_write_tap(base, base + 31, "dbgw" .. nm, function(a, d)
      local k = a - base
      if mem:read_u8(0x4B00 + k) == wt then
        wf:write(string.format("%d %s <- %d (y %d) pc %04X\n", time(), nm, d,
                               mem:read_u8(0x4B60 + k) + 256 * mem:read_u8(0x4B80 + k) + 8,
                               cpu.state["PC"].value))
        wf:flush()
      end
      return d
    end)
  end
  TAP_W1 = dmw(0x4B60, "y")
  TAP_W2 = dmw(0x4CA0, "counter")
  TAP_W4 = dmw(0x4C00, "yvh")
  -- the row tests (eline_h: ELA $1FED) while her slot (EK $1FC1) runs: the row, her
  -- y copy (EYC $1FC4), the base's y (ECKY $1FE7, EYF32 $1FEA)
  TAP_W3 = mem:install_write_tap(0x1FED, 0x1FED, "dbgwela", function(a, d)
    local k = mem:read_u8(0x1FC1)
    if k < 32 and mem:read_u8(0x4B00 + k) == wt then
      wf:write(string.format("%d row %d eyc %d ecky %d eyf32 %d excl %d eckx %d pc %04X\n", time(), d,
                             mem:read_u8(0x1FC4) + 256 * mem:read_u8(0x1FC5),
                             mem:read_u8(0x1FE7) + 256 * mem:read_u8(0x1FE8), mem:read_u8(0x1FEA),
                             mem:read_u8(0x1FC2), mem:read_u8(0x1FE5), cpu.state["PC"].value))
      wf:flush()
    end
    return d
  end)
end
-- DZLOG=1: the particles (src/enemies.asm's DZ*, the CPU's bank RAM) at each step's first
-- frame into dz.txt: the step, then each live one's slot:kind,x,y,xVel,yVel,life,anim
if os.getenv("DZLOG") then
  local zf, zlast = io.open("dz.txt", "w"), -1
  if os.getenv("DZLOG") == "2" then
    local cpu = M.devices[":maincpu"]
    TAP_DZ = mem:install_write_tap(0x7F00, 0x7F07, "dzk", function(a, d)
      zf:write(string.format("  w %d %04X=%d pc %04X bank %d\n", time(), a, d,
        cpu.state["PC"].value, mem:read_u8(0x4DDB)))
    end)
  end
  local function zv(lo, hi) local v = lo + 256 * hi if v >= 32768 then v = v - 65536 end return v end
  FDZ = emu.register_frame_done(function()
    local ts = time()
    if ts == zlast then return end
    zlast = ts
    local out = {}
    for k = 0, 7 do
      local kd = mem:read_u8(0x7F00 + k)
      if kd ~= 0 then
        out[#out + 1] = string.format("%d:%d,%.2f,%.2f,%.2f,%.2f,%d,%d", k, kd,
          zv(mem:read_u8(0x7F08 + k), mem:read_u8(0x7F10 + k)) + mem:read_u8(0x7F18 + k) / 256,
          zv(mem:read_u8(0x7F20 + k), mem:read_u8(0x7F28 + k)) + mem:read_u8(0x7F30 + k) / 256,
          zv(mem:read_u8(0x7F38 + k), mem:read_u8(0x7F40 + k)) / 256,
          zv(mem:read_u8(0x7F48 + k), mem:read_u8(0x7F9C + k)) / 256,
          mem:read_u8(0x7FAC + k), mem:read_u8(0x7FB4 + k))
      end
    end
    zf:write(ts, " ", table.concat(out, " "), "\n")
    zf:flush()
  end)
end
-- SNAPEVERY=n: a snapshot on the first frame of every nth step (it shows the lists the
-- step before built), into snap/ under the run's folder, in order
local snapevery, snaplast = tonumber(os.getenv("SNAPEVERY") or ""), -1
-- SNDHOLD=1: frames in play where the HUD's DLI took no queued sound frame (SNRD $213C
-- unmoved: the ring ran dry, the notes held), into sndhold.txt beside the log
local sndhold, hold_n, hold_play, hold_rd, hold_run, hold_max = os.getenv("SNDHOLD"), 0, 0, -1, 0, 0
local hold_runs = {}  -- (each run of held frames: length@step)
FD = emu.register_frame_done(function()
  local ts = time()
  if sndhold and ts >= 0 then
    local rd = mem:read_u8(0x213C)
    hold_play = hold_play + 1
    if rd == hold_rd then
      hold_n, hold_run = hold_n + 1, hold_run + 1
      if hold_run > hold_max then hold_max = hold_run end
    else
      if hold_run > 0 then hold_runs[#hold_runs + 1] = string.format("%d@%d", hold_run, ts) end
      hold_run = 0
    end
    hold_rd = rd
    if steps[ts + 1] == nil then
      local hf = io.open((os.getenv("O") or "player.log"):gsub("[^/\\]*$", "") .. "sndhold.txt", "w")
      hf:write(string.format("frames %d held %d longest %d\n", hold_play, hold_n, hold_max))
      hf:write(table.concat(hold_runs, " "), "\n")
      hf:close()
    end
  end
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
