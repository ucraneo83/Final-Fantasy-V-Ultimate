-- Exit sweep: step onto map exits for real. State LOAD must be in the field
-- loop. EXITS: a file of lines "map x y button dest tag": for each line the
-- state is loaded, the party is put on (x, y) of map (LoadMapNoFade called
-- from the field loop top, FIELDLOOP / LOADMAP hex addresses), WAIT frames
-- later the button is held HOLD frames (one step onto the exit), and STEPWAIT
-- frames after that the map is read: OUT/exits.txt gets "tag map x y button
-- dest got", and a screenshot OUT/e_<tag>.png.
local function env(k, d) local v = os.getenv(k); if v == nil or v == "" then return d end; return v end
local out = env("OUT", ".")
local wait = tonumber(env("WAIT", "90"))
local hold = tonumber(env("HOLD", "10"))
local stepwait = tonumber(env("STEPWAIT", "200"))
local FL = tonumber(env("FIELDLOOP"), 16)
local LM = tonumber(env("LOADMAP"), 16)
local w = emu.memType.snesWorkRam
local items = {}
for l in io.lines(env("EXITS")) do
  local m, x, y, btn, d, tag = l:match("(%d+) (%d+) (%d+) (%a+) (%d+) (%S+)")
  if m then items[#items + 1] = { m = tonumber(m), x = tonumber(x), y = tonumber(y), btn = btn, d = tonumber(d), tag = tag } end
end
local logf = io.open(out .. "/exits.txt", "a")
local f = io.open(env("LOAD"), "rb"); local state = f:read("a"); f:close()
local frame, idx = 0, 1
local phase = "start"          -- start | settle | step | after
local t_until = 0
local cur
local function at_exec(fn)
  local id
  id = emu.addMemoryCallback(function()
    emu.removeMemoryCallback(id, emu.callbackType.exec, 0, 0xFFFFFF, emu.cpuType.snes)
    fn()
  end, emu.callbackType.exec, 0, 0xFFFFFF, emu.cpuType.snes)
end
local function call_loadmap(it)
  local st = emu.getState()
  local sp = st["cpu.sp"]
  local ret = (FL - 1) & 0xFFFF
  emu.write(sp, ret >> 8, emu.memType.snesMemory)
  emu.write(sp - 1, ret & 0xFF, emu.memType.snesMemory)
  emu.write(0x0ad4, it.m % 256, w); emu.write(0x0ad5, it.m // 256, w)
  emu.write(0x0ad6, it.m % 256, w); emu.write(0x0ad7, it.m // 256, w)
  emu.write(0x0ad8, it.x, w); emu.write(0x0ad9, it.y, w)
  emu.write(0x1088, it.x, w); emu.write(0x1089, it.y, w)
  emu.setState({["cpu.sp"] = sp - 2, ["cpu.pc"] = LM & 0xFFFF})
end
emu.addMemoryCallback(function()
  if phase == "start" and idx <= #items then
    cur = items[idx]; idx = idx + 1
    call_loadmap(cur)
    phase = "settle"; t_until = frame + wait
  end
end, emu.callbackType.exec, FL, FL, emu.cpuType.snes)
emu.addEventCallback(function()
  local input = {}
  if phase == "step" then input[cur.btn] = true end
  emu.setInput(input, 0)
end, emu.eventType.inputPolled)
emu.addEventCallback(function()
  frame = frame + 1
  if frame == 1 then at_exec(function() emu.loadSavestate(state) end) end
  if phase == "settle" and frame >= t_until then
    phase = "step"; t_until = frame + hold
  elseif phase == "step" and frame >= t_until then
    phase = "after"; t_until = frame + stepwait
  elseif phase == "after" and frame >= t_until then
    local got = emu.read(0x0ad6, w) + 256 * emu.read(0x0ad7, w)
    logf:write(string.format("%s %d %d %d %s %d %d%s\n", cur.tag, cur.m, cur.x, cur.y, cur.btn,
      cur.d, got, got == cur.d and " ok" or "")); logf:flush()
    local fh = io.open(string.format("%s/e_%s.png", out, cur.tag), "wb"); fh:write(emu.takeScreenshot()); fh:close()
    if idx > #items then emu.stop(0); return end
    phase = "start"
    at_exec(function() emu.loadSavestate(state) end)
  end
end, emu.eventType.endFrame)
