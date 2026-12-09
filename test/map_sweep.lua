-- Map warp sweep. State LOAD must be in the field loop. For each map: write the
-- map/position vars, call LoadMapNoFade from the field loop top (FIELDLOOP,
-- LOADMAP: hex addresses), wait WAIT frames, record pc and take a screenshot.
-- A crash (pc < $100 in a low bank, or the frame counter $0b.. not moving) reloads
-- the state and goes on with the next map. SAVEAS: save a state after the
-- first map instead (one map) and stop.
local function env(k, d) local v = os.getenv(k); if v == nil or v == "" then return d end; return v end
local out = env("OUT", ".")
local a, b = env("MAPS", "5-10"):match("(%d+)-(%d+)")
a, b = tonumber(a), tonumber(b)
local wait = tonumber(env("WAIT", "120"))
local FL = tonumber(env("FIELDLOOP"), 16)
local LM = tonumber(env("LOADMAP"), 16)
local px, py = tonumber(env("X", "8")), tonumber(env("Y", "8"))
local w = emu.memType.snesWorkRam
local pos = {}
if env("POSFILE", "") ~= "" then
  for l in io.lines(env("POSFILE")) do
    local m, x, y = l:match("(%d+) (%d+) (%d+)")
    if m then pos[tonumber(m)] = { tonumber(x), tonumber(y) } end
  end
end
local logf = io.open(out .. "/sweep.txt", "a")
local f = io.open(env("LOAD"), "rb"); local state = f:read("a"); f:close()
local frame, idx = 0, a
local phase = "start"          -- start | wait
local wait_until = 0
local cur
local function pc() local st = emu.getState(); return (st["cpu.k"] << 16) | st["cpu.pc"] end
local function at_exec(fn)
  local id
  id = emu.addMemoryCallback(function()
    emu.removeMemoryCallback(id, emu.callbackType.exec, 0, 0xFFFFFF, emu.cpuType.snes)
    fn()
  end, emu.callbackType.exec, 0, 0xFFFFFF, emu.cpuType.snes)
end
local function call_loadmap(map)
  local st = emu.getState()
  local sp = st["cpu.sp"]
  local ret = (FL - 1) & 0xFFFF
  emu.write(sp, ret >> 8, emu.memType.snesMemory)
  emu.write(sp - 1, ret & 0xFF, emu.memType.snesMemory)
  emu.write(0x0ad4, map % 256, w); emu.write(0x0ad5, map // 256, w)
  emu.write(0x0ad6, map % 256, w); emu.write(0x0ad7, map // 256, w)
  local x, y = px, py
  if pos[map] then x, y = pos[map][1], pos[map][2] end
  emu.write(0x0ad8, x, w); emu.write(0x0ad9, y, w)
  emu.write(0x1088, x, w); emu.write(0x1089, y, w)
  emu.setState({["cpu.sp"] = sp - 2, ["cpu.pc"] = LM & 0xFFFF})
end
-- at the field loop top: dispatch
emu.addMemoryCallback(function()
  if phase == "start" and idx <= b then
    cur = idx; idx = idx + 1
    call_loadmap(cur)
    phase = "wait"; wait_until = frame + wait
  end
end, emu.callbackType.exec, FL, FL, emu.cpuType.snes)
emu.addEventCallback(function()
  frame = frame + 1
  if frame == 1 then
    at_exec(function() emu.loadSavestate(state) end)
  end
  if phase == "wait" and frame >= wait_until then
    local p = pc()
    local crashed = ((p & 0xFFFF) < 0x0100 and (p >> 16) < 0x40)
    local live = emu.read(0x0ad6, w) + 256 * emu.read(0x0ad7, w)
    logf:write(string.format("map %d pc=%06X live=%d%s\n", cur, p, live, crashed and " CRASH" or "")); logf:flush()
    local fh = io.open(string.format("%s/m_%03d.png", out, cur), "wb"); fh:write(emu.takeScreenshot()); fh:close()
    if env("SAVEAS", "") ~= "" then
      at_exec(function()
        local fh2 = io.open(env("SAVEAS"), "wb"); fh2:write(emu.createSavestate()); fh2:close()
        emu.stop(0)
      end)
      return
    end
    if idx > b then emu.stop(0); return end
    phase = "start"
    at_exec(function() emu.loadSavestate(state) end)   -- every map from the same state
  end
end, emu.eventType.endFrame)
