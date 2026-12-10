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
-- VWRITES "addr,..." (hex, SNES vram byte address) each write, with the line
-- PRGPOKE "romoffset=hexbytes,..." written to the ROM at the first frame
-- SAVE    "frame:file" writes a savestate at that frame
-- LOAD    "file" loads a savestate at the first frame (frames count from 1 again)
-- BADPC   "lo-hi": log the first instruction run in that range, then stop
-- TRACE   "name=hexaddr,..." logs A X Y P and the stack top at those cpu
--         addresses (SNES), first 400 hits
-- FORCECALL  "frame:a:loop:routine;..." (hex): at that frame, when the loop
--         (24-bit) runs, jsl the routine (24-bit) with a = a; rtl to the loop
-- FORCEBATTLE "frame:index:loop:routine[:x];..." (x: optional X, hex) (hex addresses): at that frame, when
--         the field main loop (loop) runs, call the event battle routine
--         (routine, _c0bde6) with A = event battle index; it returns to the loop
-- VDUMP   1: at END also write vram.bin, wram.bin, cgram.bin and ppu.txt (SNES)
-- RAMUSE  frame: access counters restart there; at END OUT/ramuse.txt lists
--         the work RAM ranges (16+ bytes) never read or written since (SNES)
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
    local st = emu.getState()
    log(string.format("f%05d write %06X=%02X pc=%02X%04X", frame, addr, value, st["cpu.k"], st["cpu.pc"]))
  end, emu.callbackType.write, wa, wa, emu.cpuType.snes)
end

-- VWRITES "addr,..." (hex, SNES vram byte address): writes logged with the
--         frame, scanline and pc (first 300)
local vw = 0
for _, e in ipairs(split(env("VWRITES", ""), ",")) do
  local wa = tonumber(e, 16)
  emu.addMemoryCallback(function(addr, value)
    if vw >= 300 then return end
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

for _, e in ipairs(split(env("TRACE", ""), ",")) do
  local nm, a = e:match("([^=]+)=(%x+)")
  emu.addMemoryCallback(function()
    if traced >= tonumber(env("TRACEMAX", "400")) then return end
    traced = traced + 1
    local st = emu.getState()
    local sp = st["cpu.sp"]
    local function rd(o) return emu.read(sp + o, emu.memType.snesMemory) end
    log(string.format("f%05d %s A=%04X X=%04X Y=%04X P=%02X DB=%02X S+1=%02X%02X%02X line=%s", frame, nm,
      st["cpu.a"], st["cpu.x"], st["cpu.y"], st["cpu.ps"], st["cpu.dbr"], rd(3), rd(2), rd(1),
      tostring(st["ppu.scanline"])))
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
  for _, w in ipairs(watch) do
    local v = emu.read(w.a, w.m or mem)
    if v ~= w.v then log(string.format("f%05d %06X=%02X", frame, w.a, v)); w.v = v end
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
