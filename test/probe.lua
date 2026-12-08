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
-- PRGPOKE "romoffset=hexbytes,..." written to the ROM at the first frame
local function env(k, d) local v = os.getenv(k); if v == nil or v == "" then return d end; return v end

local out = env("OUT", ".")
local last = tonumber(env("END", "600"))
local step = tonumber(env("STEP", "0"))
local hold = tonumber(env("HOLD", "4"))
local isGba = emu.getRomInfo().consoleType == "Gba"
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

local prgpokes = {}
for _, e in ipairs(split(env("PRGPOKE", ""), ",")) do
  local a, b = e:match("(%x+)=(%x+)")
  prgpokes[#prgpokes + 1] = { a = tonumber(a, 16), b = b }
end

local frame = 0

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
    local v = emu.read(w.a, mem)
    if v ~= w.v then log(string.format("f%05d %06X=%02X", frame, w.a, v)); w.v = v end
  end
  if shots[frame] or (step > 0 and frame % step == 0) then shot("s") end
  if frame >= last then
    for _, e in ipairs(split(env("DUMP", ""), ",")) do
      local a, n = e:match("(%x+):(%x+)")
      a, n = tonumber(a, 16), tonumber(n, 16)
      local t = {}
      for i = 0, n - 1 do t[#t + 1] = string.format("%02X", emu.read(a + i, mem)) end
      log(string.format("dump %06X: %s", a, table.concat(t, " ")))
    end
    shot("end")
    log("end " .. frame)
    logf:close()
    emu.stop(0)
  end
end, emu.eventType.endFrame)
