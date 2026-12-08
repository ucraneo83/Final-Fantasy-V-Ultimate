-- Work RAM never read or written during a run (to place new variables).
-- RESET: frame at which counting starts (after the boot-time RAM clear).
-- LOAD: savestate loaded at the first frame.
-- Same input settings as probe.lua (SEQ, HOLD, END); writes OUT/ramuse.txt:
-- the untouched ranges of 16 bytes or more in $0000-$1FFF and $7E2000-$7FFFFF.
local function env(k, d) local v = os.getenv(k); if v == nil or v == "" then return d end; return v end
local out = env("OUT", ".")
local last = tonumber(env("END", "600"))
local hold = tonumber(env("HOLD", "4"))
local reset = tonumber(env("RESET", "0"))  -- frame at which the counters restart (after boot)
local function split(s, sep) local t = {}; for p in string.gmatch(s, "[^" .. sep .. "]+") do t[#t + 1] = p end; return t end
local presses = {}
for _, e in ipairs(split(env("SEQ", ""), ",")) do
  local f, b = e:match("(%d+):(.+)")
  presses[#presses + 1] = { f = tonumber(f), btn = split(b, "+") }
end
local frame = 0
local load = env("LOAD", "")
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
  if frame == 1 and load ~= "" then
    local f = io.open(load, "rb"); local st = f:read("a"); f:close()
    local id
    id = emu.addMemoryCallback(function()
      emu.removeMemoryCallback(id, emu.callbackType.exec, 0, 0xFFFFFF, emu.cpuType.snes)
      emu.loadSavestate(st)
    end, emu.callbackType.exec, 0, 0xFFFFFF, emu.cpuType.snes)
  end
  if frame == reset then emu.resetAccessCounters() end
  if frame < last then return end
  local mt = emu.memType.snesWorkRam
  local w = emu.getAccessCounters(mt, emu.counterType.writeCount)
  local r = emu.getAccessCounters(mt, emu.counterType.readCount)
  local f = io.open(out .. "/ramuse.txt", "w")
  local start = nil
  local size = emu.getMemorySize(mt)
  for i = 0, size do
    local unused = i < size and w[i] == 0 and r[i] == 0
    if unused and start == nil then start = i end
    if not unused and start ~= nil then
      if i - start >= 16 then f:write(string.format("%05X-%05X %d\n", start, i - 1, i - start)) end
      start = nil
    end
  end
  f:close()
  emu.stop(0)
end, emu.eventType.endFrame)
