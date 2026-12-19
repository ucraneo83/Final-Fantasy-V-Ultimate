-- General-purpose headless driver (SNES or GBA), settings from the environment.
-- Run: mesenh <home> <rom> test/probe.lua [timeout_s]
--
-- OUT     output directory (default ".") for log.txt and screenshots
-- END     last frame (default 600); the run stops with code 0 there
-- SHOTS   frames to screenshot, "100,200,300" -> OUT/s_00100.png ...
-- STEP    also screenshot every STEP frames (0 = off)
-- SEQ     "frame:button+button,..." presses, held HOLD frames (default 4)
--         buttons: a b x y l r start select up down left right
-- POKE    "frame:addr=val,..." one-time writes (hex) to MEM (default work RAM)
-- MEM     memory type name for POKE/DUMP (default snesWorkRam / gbaExtWorkRam)
-- DUMP    "addr:len,..." (hex) memory dumped to log.txt at END
-- WATCH   "addr,..." (hex, MEM) values logged whenever they change
-- WATCHW  as WATCH, always work RAM (when MEM is another type, for POKE)
-- WRITES  "addr,..." (hex, SNES bus) each write logged with the writer's pc
--         (only frames WFROM-WTO when set)
-- VWRITES "addr,..." (hex, SNES vram byte address) each write, with the line
-- PRGPOKE "romoffset=hexbytes,..." written to the ROM at the first frame
-- SAVE    "frame:file" writes a savestate at that frame
-- LOAD    "file" loads a savestate at the first frame (frames count from 1 again)
-- BADPC   "lo-hi": log the first instruction run in that range, then stop
-- TRACE   "name=hexaddr,..." logs A X Y P and the stack top at those cpu
--         addresses (SNES), first TRACEMAX (400) hits from frame TRACEFROM
-- FORCECALL  "frame:a:loop:routine;..." (hex): at that frame, when the loop
--         (24-bit) runs, jsl the routine (24-bit) with a = a; rtl to the loop
-- FORCEBATTLE "frame:index:loop:routine[:x];..." (x: optional X, hex) (hex addresses): at that frame, when
--         the field main loop (loop) runs, call the event battle routine
--         (routine, _c0bde6) with A = event battle index; it returns to the loop
-- VDUMP   1: at END also write vram.bin, wram.bin, cgram.bin and ppu.txt (SNES)
-- GUARD   "lo-hi,..." (hex, SNES bus): writes into each range logged once per
--         writer pc ("guard lo-hi pc=... addr=... f=..."), from GFROM (frame);
--         GBUCKET n: once per pc every n frames instead (SNES)
-- RAMUSE  frame: access counters restart there; at END OUT/ramuse.txt lists
--         the work RAM ranges (16+ bytes) never read or written since (SNES)
-- FIELD   "frame:action;action;..." (SNES) story-warp actions, done in order at
--         the field loop top (FIELDLOOP, hex) from that frame on; flags and
--         pokes at once, each warp or event on its own pass of the loop:
--           f+0xx / f-1xx  set / clear event flag (bank digit 0-2, 2 hex digits)
--           p:addr=val     poke work RAM (hex)
--           w:map:x:y      load the map (decimal) at x, y (LOADMAP, hex)
--           e:n            run event n (decimal) as a trigger would
--                          (EXECEVENT and NOEVENT, hex)
--           @n             wait until frame n before the next action
--           k:btn          press btn (10 frames later): a step after a warp
--           d:n            show dialogue n (decimal) on the current map
--                          (SHOWDLG, hex): portraits, wrapping, names
--         test/story.sh fills in the addresses from rom/ff5-ult.dbg
-- WIN     "frame" (SNES): from that frame on, every battle nmi (BTLNMI, hex)
--         drops each living monster's HP to 1, so any hit ends the battle
--         (press A to fight); scripted runs then cannot stall on a battle
-- GOD     "frame" (SNES): from that frame on, every battle nmi gives the party
--         full HP (GODHP, default 9999), full MP and 9,999,999 gil and clears
--         disabling status (see test/max_party.py for the maxed party)
-- VSNAP   "frame:name,..." (SNES): at that frame write OUT/name.vram (64 KB),
--         OUT/name.cgram, OUT/name.wram and OUT/name.ppu (the ppu registers): field layers
--         compared before and after a battle
-- WMAP    "start:stop" (hex cpu addresses, SNES): the access counters restart
--         when the cpu first runs start; when it then runs stop, OUT/wmap.bin
--         gets one byte per work RAM byte (1 = written since start, 2 = read
--         only): what a battle (ExecBattle_ext to its return) touches;
--         OUT/start.wram: work RAM at start
-- ONCE    "addr=val:delay:btn+btn:delay:btn...;..." (hex work RAM byte):
--         the first time the byte equals val, those presses follow, each
--         delay frames after the condition (input that waits for a screen:
--         the name entry is menu state $0143 = $0D)
-- MAPHOOK "hexaddr:frame:map:x:y" (SNES): the first time the map property
--         loader (hexaddr, _c05af6) runs for a sub-map (index >= 5) after
--         that frame, load map `map` (decimal) at x, y instead
local function env(k, d) local v = os.getenv(k); if v == nil or v == "" then return d end; return v end

local out = env("OUT", ".")
local last = tonumber(env("END", "600"))
local step = tonumber(env("STEP", "0"))
local hold = tonumber(env("HOLD", "4"))
-- (this Mesen build has no consoleType in getRomInfo: also go by the file name)
local romInfo = emu.getRomInfo()
local isGba = romInfo.consoleType == "Gba" or (romInfo.name or ""):lower():match("%.gba$") ~= nil
local mem = emu.memType[env("MEM", isGba and "gbaExtWorkRam" or "snesWorkRam")]
local logf = io.open(out .. "/log.txt", "w")
local function log(s) logf:write(s .. "\n"); logf:flush() end

local function split(s, sep) local t = {}; for p in string.gmatch(s, "[^" .. sep .. "]+") do t[#t + 1] = p end; return t end

local shots = {}
for _, f in ipairs(split(env("SHOTS", ""), ",")) do shots[tonumber(f)] = true end

local presses = {}
for _, e in ipairs(split(env("SEQ", ""), ",")) do
  local f, b = e:match("(%d+):(.+)")
  presses[#presses + 1] = { f = tonumber(f), btn = split(b, "+") }
end

local onces = {}
for e in string.gmatch(env("ONCE", ""), "[^;]+") do
  local a, v, rest = e:match("^(%x+)=(%x+):(.+)$")
  if a then
    local o = { a = tonumber(a, 16), v = tonumber(v, 16), steps = {}, done = false }
    local t = split(rest, ":")
    for i = 1, #t - 1, 2 do o.steps[#o.steps + 1] = { d = tonumber(t[i]), btn = split(t[i + 1], "+") } end
    onces[#onces + 1] = o
  end
end

local pokes = {}
for _, e in ipairs(split(env("POKE", ""), ",")) do
  local f, a, v = e:match("(%d+):(%x+)=(%x+)")
  pokes[#pokes + 1] = { f = tonumber(f), a = tonumber(a, 16), v = tonumber(v, 16) }
end

local watch = {}
for _, a in ipairs(split(env("WATCH", ""), ",")) do watch[#watch + 1] = { a = tonumber(a, 16) } end
for _, a in ipairs(split(env("WATCHW", ""), ",")) do
  watch[#watch + 1] = { a = tonumber(a, 16), m = emu.memType.snesWorkRam }
end

local prgpokes = {}
for _, e in ipairs(split(env("PRGPOKE", ""), ",")) do
  local a, b = e:match("(%x+)=(%x+)")
  prgpokes[#prgpokes + 1] = { a = tonumber(a, 16), b = b }
end

local frame = 0
local traced = 0
-- WRITES "addr,..." (hex, SNES bus): every write logged with the writer's pc
for _, e in ipairs(split(env("WRITES", ""), ",")) do
  local wa = tonumber(e, 16)
  emu.addMemoryCallback(function(addr, value)
    if frame < tonumber(env("WFROM", "0")) or frame > tonumber(env("WTO", "99999999")) then return end
    local st = emu.getState()
    log(string.format("f%05d write %06X=%02X pc=%02X%04X", frame, addr, value, st["cpu.k"], st["cpu.pc"]))
  end, emu.callbackType.write, wa, wa, emu.cpuType.snes)
end

-- GUARD: every writer of each range, once per pc
for _, e in ipairs(split(env("GUARD", ""), ",")) do
  local lo, hi = e:match("(%x+)-(%x+)")
  lo, hi = tonumber(lo, 16), tonumber(hi, 16)
  local seen = {}
  local gfrom = tonumber(env("GFROM", "0"))
  local gbucket = tonumber(env("GBUCKET", "0"))
  emu.addMemoryCallback(function(addr, value)
    if frame < gfrom then return end
    local st = emu.getState()
    local pc = (st["cpu.k"] << 16) | st["cpu.pc"]
    local key = pc * 65536 + (gbucket > 0 and frame // gbucket or 0)
    if seen[key] then return end
    seen[key] = true
    log(string.format("guard %06X-%06X pc=%06X addr=%06X f=%d", lo, hi, pc, addr, frame))
  end, emu.callbackType.write, lo, hi, emu.cpuType.snes)
end

-- VWRITES "addr,..." (hex, SNES vram byte address): writes logged with the
--         frame, scanline and pc (first 300)
local vw = 0
for _, e in ipairs(split(env("VWRITES", ""), ",")) do
  local wa = tonumber(e, 16)
  emu.addMemoryCallback(function(addr, value)
    if vw >= 300 or frame < tonumber(env("VWFROM", "0")) then return end
    vw = vw + 1
    local st = emu.getState()
    log(string.format("f%05d vwrite %05X=%02X line=%d pc=%02X%04X", frame, addr, value,
      st["ppu.scanline"] or -1, st["cpu.k"], st["cpu.pc"]))
  end, emu.callbackType.write, wa, wa, emu.cpuType.snes, emu.memType.snesVideoRam)
end

-- GTRACE "name=hexaddr,..." (GBA): logs r0-r3 and lr when the cpu runs there
for _, e in ipairs(split(env("GTRACE", ""), ",")) do
  local nm, a = e:match("([^=]+)=(%x+)")
  emu.addMemoryCallback(function()
    if traced >= tonumber(env("TRACEMAX", "400")) then return end
    traced = traced + 1
    local st = emu.getState()
    local function r(n) return st["cpu.r" .. n] or st[string.format("cpu.r[%d]", n)] or -1 end
    log(string.format("f%05d %s r0=%08X r1=%08X r2=%08X r3=%08X lr=%08X", frame, nm,
      r(0), r(1), r(2), r(3), r(14)))
  end, emu.callbackType.exec, tonumber(a, 16), tonumber(a, 16), emu.cpuType.gba, emu.memType.gbaMemory)
end

do
  local ma, mf, mm, mx, my = env("MAPHOOK", ""):match("(%x+):(%d+):(%d+):(%d+):(%d+)")
  if ma then
    local done = false
    emu.addMemoryCallback(function()
      if done or frame < tonumber(mf) then return end
      local w = emu.memType.snesWorkRam
      if emu.read(0x0ad4, w) + 256 * emu.read(0x0ad5, w) < 5 then return end
      done = true
      local m = tonumber(mm)
      for _, a in ipairs({ 0x0ad4, 0x0ad6 }) do
        emu.write(a, m % 256, w); emu.write(a + 1, m // 256, w)
      end
      emu.write(0x1088, tonumber(mx), w); emu.write(0x1089, tonumber(my), w)
      emu.write(0x0ad8, tonumber(mx), w); emu.write(0x0ad9, tonumber(my), w)
      log(string.format("f%05d maphook: map %d at %d,%d", frame, m, tonumber(mx), tonumber(my)))
    end, emu.callbackType.exec, tonumber(ma, 16), tonumber(ma, 16), emu.cpuType.snes)
  end
end

do
  local fs = env("FIELD", "")
  local ff, acts = fs:match("^(%d+):(.+)$")
  if ff then
    ff = tonumber(ff)
    local q = split(acts, ";")
    local FL = tonumber(env("FIELDLOOP", "C000B7"), 16)
    local w = emu.memType.snesWorkRam
    local function push16(v)
      local st = emu.getState()
      local sp = st["cpu.sp"]
      emu.write(sp, (v >> 8) & 0xFF, emu.memType.snesMemory)
      emu.write(sp - 1, v & 0xFF, emu.memType.snesMemory)
      emu.setState({["cpu.sp"] = sp - 2})
    end
    emu.addMemoryCallback(function()
      if frame < ff then return end
      while #q > 0 do
        local at = q[1]:match("^@(%d+)$")
        if at then
          if frame < tonumber(at) then return end
          table.remove(q, 1)
          goto continue
        end
        local a = table.remove(q, 1)
        local sg, bk, fl = a:match("^f([%+%-])(%d)(%x%x)$")
        local pa, pv = a:match("^p:(%x+)=(%x+)$")
        local wm, wx, wy = a:match("^w:(%d+):(%d+):(%d+)$")
        local ev = a:match("^e:(%d+)$")
        local dl = a:match("^d:(%d+)$")
        local kb = a:match("^k:(.+)$")
        if sg then
          local n = tonumber(fl, 16)
          local base = ({[0] = 0x0a14, [1] = 0x0a34, [2] = 0x0a0c})[tonumber(bk)]
          local addr, bit = base + (n >> 3), 1 << (n & 7)
          local v = emu.read(addr, w)
          v = sg == "+" and (v | bit) or (v & ~bit & 0xFF)
          emu.write(addr, v, w)
          log(string.format("f%05d flag %s%s%s ($%04X=%02X)", frame, sg, bk, fl, addr, v))
        elseif pa then
          emu.write(tonumber(pa, 16), tonumber(pv, 16), w)
          log(string.format("f%05d poke %s=%s", frame, pa, pv))
        elseif wm then
          local m, x, y = tonumber(wm), tonumber(wx), tonumber(wy)
          for _, ad in ipairs({ 0x0ad4, 0x0ad6 }) do
            emu.write(ad, m % 256, w); emu.write(ad + 1, m // 256, w)
          end
          emu.write(0x0ad8, x, w); emu.write(0x0ad9, y, w)
          emu.write(0x1088, x, w); emu.write(0x1089, y, w)
          push16((FL - 1) & 0xFFFF)
          emu.setState({["cpu.pc"] = tonumber(env("LOADMAP"), 16) & 0xFFFF})
          log(string.format("f%05d warp map %d at %d,%d", frame, m, x, y))
          return
        elseif ev then
          local n = tonumber(ev)
          local dp = emu.getState()["cpu.d"]      -- the field runs with d = $0b00
          emu.write(dp + 0xce, n & 0xFF, w); emu.write(dp + 0xcf, n >> 8, w)
          emu.write(dp + 0x57, 1, w)
          push16((FL - 1) & 0xFFFF)
          push16((tonumber(env("NOEVENT"), 16) - 1) & 0xFFFF)
          emu.setState({["cpu.pc"] = tonumber(env("EXECEVENT"), 16) & 0xFFFF})
          log(string.format("f%05d event %d", frame, n))
          return
        elseif kb then
          presses[#presses + 1] = { f = frame + 10, btn = split(kb, "+") }
          log(string.format("f%05d press %s", frame + 10, kb))
          return
        elseif dl then
          local n = tonumber(dl)
          local dp = emu.getState()["cpu.d"]
          emu.write(dp + 0xaf, n & 0xFF, w); emu.write(dp + 0xb0, n >> 8, w)
          push16((FL - 1) & 0xFFFF)
          emu.setState({["cpu.pc"] = tonumber(env("SHOWDLG"), 16) & 0xFFFF})
          log(string.format("f%05d dialogue %d", frame, n))
          return
        else
          log("FIELD: bad action " .. a)
        end
        ::continue::
      end
    end, emu.callbackType.exec, FL, FL, emu.cpuType.snes)
  end
end

if env("WIN", "") ~= "" then
  local wf = tonumber(env("WIN"))
  local w = emu.memType.snesWorkRam
  emu.addMemoryCallback(function()
    if frame < wf then return end
    for m = 0, 7 do
      local a = 0x2200 + 0x80 * m + 6               -- CharStruct4 + monster, CurHP
      local hp = emu.read(a, w) + 256 * emu.read(a + 1, w)
      if hp > 1 then emu.write(a, 1, w); emu.write(a + 1, 0, w) end
    end
  end, emu.callbackType.exec, tonumber(env("BTLNMI"), 16), tonumber(env("BTLNMI"), 16), emu.cpuType.snes)
end

if env("GOD", "") ~= "" then
  -- party members in battle keep full HP (raised to GODHP, default 9999), full MP
  -- and lose stone/toad/mini/zombie/aging/sleep/paralyze/charm/berserk/mute;
  -- a member found wounded is raised (for long fights: the Cloister, superbosses)
  local gf = tonumber(env("GOD"))
  local ghp = tonumber(env("GODHP", "9999"))
  local w = emu.memType.snesWorkRam
  local function w16(a, v) emu.write(a, v & 255, w); emu.write(a + 1, v >> 8, w) end
  emu.addMemoryCallback(function()
    if frame < gf then return end
    emu.write(0x947, 0x7f, w); emu.write(0x948, 0x96, w); emu.write(0x949, 0x98, w)  -- 9,999,999 gil
    for c = 0, 3 do
      local b = 0x2000 + 0x80 * c
      if emu.read(b, w) & 0x40 == 0 then
        w16(b + 8, ghp); w16(b + 6, ghp)
        w16(b + 10, emu.read(b + 12, w) + 256 * emu.read(b + 13, w))
        emu.write(b + 0x1a, emu.read(b + 0x1a, w) & 0x0d, w)
        emu.write(b + 0x1b, emu.read(b + 0x1b, w) & 0x03, w)
      end
    end
  end, emu.callbackType.exec, tonumber(env("BTLNMI"), 16), tonumber(env("BTLNMI"), 16), emu.cpuType.snes)
end

do
  local wa, wb = env("WMAP", ""):match("(%x+):(%x+)")
  if wa then
    wa, wb = tonumber(wa, 16), tonumber(wb, 16)
    local state = 0
    emu.addMemoryCallback(function()
      if state ~= 0 then return end
      state = 1
      emu.resetAccessCounters()
      local mt0 = emu.memType.snesWorkRam
      local t0 = {}
      for i = 0, emu.getMemorySize(mt0) - 1 do t0[#t0 + 1] = string.char(emu.read(i, mt0)) end
      local f0 = io.open(out .. "/start.wram", "wb"); f0:write(table.concat(t0)); f0:close()
      log(string.format("f%05d wmap start", frame))
    end, emu.callbackType.exec, wa, wa, emu.cpuType.snes)
    emu.addMemoryCallback(function()
      if state ~= 1 then return end
      state = 2
      local mt = emu.memType.snesWorkRam
      local w = emu.getAccessCounters(mt, emu.counterType.writeCount)
      local r = emu.getAccessCounters(mt, emu.counterType.readCount)
      local t = {}
      for i = 0, emu.getMemorySize(mt) - 1 do
        t[#t + 1] = string.char(w[i] > 0 and 1 or (r[i] > 0 and 2 or 0))
      end
      local f = io.open(out .. "/wmap.bin", "wb"); f:write(table.concat(t)); f:close()
      log(string.format("f%05d wmap stop", frame))
      -- RESTORE "lo-hi,..." (hex work RAM offsets) with RESTOREFILE (a .wram
      -- snapshot): those bytes are put back at stop (bisecting what a
      -- battle clobbers)
      if env("RESTORE", "") ~= "" then
        local rf = io.open(env("RESTOREFILE"), "rb"); local snap = rf:read("a"); rf:close()
        for _, e in ipairs(split(env("RESTORE"), ",")) do
          local lo, hi = e:match("(%x+)-(%x+)")
          lo, hi = tonumber(lo, 16), tonumber(hi, 16)
          for i = lo, hi do emu.write(i, snap:byte(i + 1), mt) end
          log(string.format("restored %05X-%05X", lo, hi))
        end
      end
    end, emu.callbackType.exec, wb, wb, emu.cpuType.snes)
  end
end

-- TRACEW "addr:len" (hex work RAM): those bytes are added to each TRACE line
local function traceMem()
  local a, n = env("TRACEW", ""):match("(%x+):(%x+)")
  if not a then return "" end
  local t = {}
  for i = 0, tonumber(n, 16) - 1 do
    t[#t + 1] = string.format("%02X", emu.read(tonumber(a, 16) + i, emu.memType.snesWorkRam))
  end
  return " mem " .. table.concat(t, " ")
end
for _, e in ipairs(split(env("TRACE", ""), ",")) do
  local nm, a = e:match("([^=]+)=(%x+)")
  emu.addMemoryCallback(function()
    if traced >= tonumber(env("TRACEMAX", "400")) then return end
    if frame < tonumber(env("TRACEFROM", "0")) then return end
    traced = traced + 1
    local st = emu.getState()
    local sp = st["cpu.sp"]
    local function rd(o) return emu.read(sp + o, emu.memType.snesMemory) end
    log(string.format("f%05d %s A=%04X X=%04X Y=%04X P=%02X DB=%02X S+1=%02X%02X%02X line=%s stk %02X %02X %02X %02X %02X %02X", frame, nm,
      st["cpu.a"], st["cpu.x"], st["cpu.y"], st["cpu.ps"], st["cpu.dbr"], rd(3), rd(2), rd(1),
      tostring(st["ppu.scanline"]), rd(4), rd(5), rd(6), rd(7), rd(8), rd(9)) .. traceMem())
  end, emu.callbackType.exec, tonumber(a, 16), tonumber(a, 16), emu.cpuType.snes)
end

for fb in string.gmatch(env("FORCEBATTLE", ""), "[^;]+") do
  local fbf, fbi, fbl, fbr = fb:match("(%d+):(%x+):(%x+):(%x+)")
  local fbx = fb:match("^%d+:%x+:%x+:%x+:(%x+)$")   -- optional: x (hex)
  if fbf then
    fbf, fbi, fbl, fbr = tonumber(fbf), tonumber(fbi, 16), tonumber(fbl, 16), tonumber(fbr, 16)
    local armed = false
    emu.addMemoryCallback(function()
      if armed or frame < fbf then return end
      armed = true
      local st = emu.getState()
      local sp = st["cpu.sp"]
      local ret = (fbl - 1) & 0xFFFF          -- rts adds one: back to the loop top
      emu.write(sp, ret >> 8, emu.memType.snesMemory)
      emu.write(sp - 1, ret & 0xFF, emu.memType.snesMemory)
      local ns = {["cpu.sp"] = sp - 2, ["cpu.pc"] = fbr & 0xFFFF,
                  ["cpu.a"] = (st["cpu.a"] & 0xFF00) | fbi}
      if fbx then ns["cpu.x"] = tonumber(fbx, 16) end
      emu.setState(ns)
      log(string.format("f%05d called %06X a=%02X", frame, fbr, fbi))
    end, emu.callbackType.exec, fbl, fbl, emu.cpuType.snes)
  end
end

-- FORCECALL (see the header): as FORCEBATTLE, but a long call (jsl, 24-bit
-- routine, rtl back to the loop top) with a = a
for fc in string.gmatch(env("FORCECALL", ""), "[^;]+") do
  local fcf, fca, fcl, fcr = fc:match("(%d+):(%x+):(%x+):(%x+)")
  if fcf then
    fcf, fca, fcl, fcr = tonumber(fcf), tonumber(fca, 16), tonumber(fcl, 16), tonumber(fcr, 16)
    local armed = false
    emu.addMemoryCallback(function()
      if armed or frame < fcf then return end
      armed = true
      local st = emu.getState()
      local sp = st["cpu.sp"]
      local ret = (fcl - 1) & 0xFFFF
      emu.write(sp, (fcl >> 16) & 0xFF, emu.memType.snesMemory)
      emu.write(sp - 1, ret >> 8, emu.memType.snesMemory)
      emu.write(sp - 2, ret & 0xFF, emu.memType.snesMemory)
      emu.setState({["cpu.sp"] = sp - 3, ["cpu.pc"] = fcr & 0xFFFF,
                    ["cpu.k"] = (fcr >> 16) & 0xFF, ["cpu.a"] = (st["cpu.a"] & 0xFF00) | fca})
      log(string.format("f%05d called long %06X a=%02X", frame, fcr, fca))
    end, emu.callbackType.exec, fcl & 0xFFFFFF, fcl & 0xFFFFFF, emu.cpuType.snes)
  end
end

-- BADPC "lo-hi" (hex, 24-bit): the first instruction run in that range is
-- logged with the registers and 8 stack bytes, then the run stops
if env("BADPC", "") ~= "" then
  local lo, hi = env("BADPC", ""):match("(%x+)-(%x+)")
  lo, hi = tonumber(lo, 16), tonumber(hi, 16)
  local done = false
  emu.addMemoryCallback(function(addr)
    if done then return end
    done = true
    local st = emu.getState()
    local sp = st["cpu.sp"]
    local stk = {}
    for k = 1, 8 do stk[#stk + 1] = string.format("%02X", emu.read(sp + k, emu.memType.snesMemory)) end
    log(string.format("f%05d BADPC %06X a=%04X x=%04X y=%04X p=%02X db=%02X d=%04X sp=%04X stack %s",
      frame, addr, st["cpu.a"], st["cpu.x"], st["cpu.y"], st["cpu.ps"], st["cpu.dbr"],
      st["cpu.d"] or 0, sp, table.concat(stk, " ")))
    emu.stop(0)
  end, emu.callbackType.exec, lo, hi, emu.cpuType.snes)
end

local function shot(name)
  local f = io.open(string.format("%s/%s_%05d.png", out, name, frame), "wb")
  f:write(emu.takeScreenshot()); f:close()
end

emu.addEventCallback(function()
  local input = {}
  for _, p in ipairs(presses) do
    if frame >= p.f and frame < p.f + hold then
      for _, b in ipairs(p.btn) do input[b] = true end
    end
  end
  emu.setInput(input, 0)
end, emu.eventType.inputPolled)

emu.addEventCallback(function()
  frame = frame + 1
  -- savestates are only allowed inside a cpu exec callback: arm a one-shot one
  local function at_exec(fn)
    local id
    local cpu = isGba and emu.cpuType.gba or emu.cpuType.snes
    -- gba: exec callbacks fire only with the memory type given (gbaMemory)
    -- (and only on rom code, $08000000-$09ffffff)
    local lo = isGba and 0x08000000 or 0
    local hi = isGba and 0x08FFFFFF or 0xFFFFFF
    local mt = isGba and emu.memType.gbaMemory or emu.memType.snesMemory
    local done = false
    id = emu.addMemoryCallback(function()
      if done then return end
      done = true
      fn()
      pcall(emu.removeMemoryCallback, id, emu.callbackType.exec, lo, hi, cpu, mt)
    end, emu.callbackType.exec, lo, hi, cpu, mt)
  end
  if frame == 1 and env("LOAD", "") ~= "" then
    local f = io.open(env("LOAD", ""), "rb"); local st = f:read("a"); f:close()
    at_exec(function() emu.loadSavestate(st) end)
  end
  local sv = env("SAVE", "")
  if sv ~= "" then
    local sf, sp = sv:match("(%d+):(.+)")
    if tonumber(sf) == frame then
      at_exec(function()
        local f = io.open(sp, "wb"); f:write(emu.createSavestate()); f:close()
      end)
    end
  end
  if frame == 1 then
    local prg = isGba and emu.memType.gbaPrgRom or emu.memType.snesPrgRom
    for _, p in ipairs(prgpokes) do
      for i = 0, #p.b / 2 - 1 do
        emu.write(p.a + i, tonumber(p.b:sub(2 * i + 1, 2 * i + 2), 16), prg)
      end
    end
  end
  for _, p in ipairs(pokes) do
    if p.f == frame then emu.write(p.a, p.v, mem) end
  end
  for _, o in ipairs(onces) do
    if not o.done and emu.read(o.a, emu.memType.snesWorkRam) == o.v then
      o.done = true
      log(string.format("f%05d once %04X=%02X", frame, o.a, o.v))
      for _, st in ipairs(o.steps) do
        presses[#presses + 1] = { f = frame + st.d, btn = st.btn }
      end
    end
  end
  for _, w in ipairs(watch) do
    local v = emu.read(w.a, w.m or mem)
    if v ~= w.v then log(string.format("f%05d %06X=%02X", frame, w.a, v)); w.v = v end
  end
  for _, e in ipairs(split(env("VSNAP", ""), ",")) do
    local vf, vn = e:match("(%d+):(.+)")
    if tonumber(vf) == frame then
      local function dump(name, mt, n)
        local t = {}
        for i = 0, n - 1 do t[#t + 1] = string.char(emu.read(i, mt)) end
        local f = io.open(out .. "/" .. name, "wb"); f:write(table.concat(t)); f:close()
      end
      dump(vn .. ".vram", emu.memType.snesVideoRam, 0x10000)
      dump(vn .. ".cgram", emu.memType.snesCgRam, 0x200)
      dump(vn .. ".wram", emu.memType.snesWorkRam, 0x20000)
      local st = emu.getState()
      local keys = {}
      for k, _ in pairs(st) do if k:find("^ppu") then keys[#keys + 1] = k end end
      table.sort(keys)
      local f = io.open(out .. "/" .. vn .. ".ppu", "w")
      for _, k in ipairs(keys) do f:write(k .. " = " .. tostring(st[k]) .. "\n") end
      f:close()
      shot(vn)
    end
  end
  if shots[frame] or (step > 0 and frame % step == 0) then shot("s") end
  if env("RAMUSE", "") ~= "" and frame == tonumber(env("RAMUSE", "")) then
    emu.resetAccessCounters()
  end
  if frame >= last and env("RAMUSE", "") ~= "" and not isGba then
    local mt = emu.memType.snesWorkRam
    local w = emu.getAccessCounters(mt, emu.counterType.writeCount)
    local r = emu.getAccessCounters(mt, emu.counterType.readCount)
    local f = io.open(out .. "/ramuse.txt", "w")
    local start, size = nil, emu.getMemorySize(mt)
    for i = 0, size do
      local unused = i < size and w[i] == 0 and r[i] == 0
      if unused and start == nil then start = i end
      if not unused and start ~= nil then
        if i - start >= 16 then f:write(string.format("%05X-%05X %d\n", start, i - 1, i - start)) end
        start = nil
      end
    end
    f:close()
  end
  if frame >= last then
    for _, e in ipairs(split(env("DUMP", ""), ",")) do
      local a, n = e:match("(%x+):(%x+)")
      a, n = tonumber(a, 16), tonumber(n, 16)
      local t = {}
      for i = 0, n - 1 do t[#t + 1] = string.format("%02X", emu.read(a + i, mem)) end
      log(string.format("dump %06X: %s", a, table.concat(t, " ")))
    end
    if env("VDUMP", "") ~= "" and not isGba then
      local function dump(name, mt, n)
        local t = {}
        for i = 0, n - 1 do t[#t + 1] = string.char(emu.read(i, mt)) end
        local f = io.open(out .. "/" .. name, "wb"); f:write(table.concat(t)); f:close()
      end
      dump("vram.bin", emu.memType.snesVideoRam, 0x10000)
      dump("wram.bin", emu.memType.snesWorkRam, 0x20000)
      dump("cgram.bin", emu.memType.snesCgRam, 0x200)
      local st = emu.getState()
      local keys = {}
      for k, _ in pairs(st) do if k:find("^ppu") then keys[#keys + 1] = k end end
      table.sort(keys)
      local f = io.open(out .. "/ppu.txt", "w")
      for _, k in ipairs(keys) do f:write(k .. " = " .. tostring(st[k]) .. "\n") end
      f:close()
    end
    shot("end")
    if not isGba then
      local st = emu.getState()
      log(string.format("pc %02X%04X a=%04X x=%04X y=%04X", st["cpu.k"], st["cpu.pc"], st["cpu.a"], st["cpu.x"], st["cpu.y"]))
    end
    log("end " .. frame)
    logf:close()
    emu.stop(0)
  end
end, emu.eventType.endFrame)
