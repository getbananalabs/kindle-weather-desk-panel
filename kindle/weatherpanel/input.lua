-- Waits for touches or for the page sensors and tells run.sh about them.
-- Usage: lua input.lua <device> touch|key <pid of run.sh> <working folder> right|left
--
-- Tap: writes "settings" or "refresh" and the position into the file tap, then signals USR1.
-- A finger that moves sideways writes "next" or "previous" instead.
-- A finger held for 2 seconds signals TERM, which ends the panel.
-- Page sensors on the frame: the right one adds light, the left one takes it away.
local device, kind, pid, dir, rotate = arg[1], arg[2], arg[3], arg[4], arg[5]
package.path = (arg[0]:match("^(.*)/") or ".") .. "/?.lua;" .. package.path
local touch, light = require("touch"), require("light")

local HOLD_TO_EXIT = 2
local SWIPE = 180 -- pixels, about 15 mm
local EDGE, SCREEN_WIDTH = 25, 1072 -- a finger on the page sensors also brushes the edge of the screen
local SENSOR_UPPER, SENSOR_LOWER = 104, 109
local flip = rotate == "left"

local function exists(name)
  local file = io.open(dir .. "/" .. name)
  if file then file:close() end
  return file ~= nil
end
local function write(name, mode, text)
  local file = io.open(dir .. "/" .. name, mode)
  if file then
    file:write(text)
    file:close()
  end
end
local function signal(name) os.execute("kill -" .. name .. " " .. pid) end

local function on_gear(x, y) return x > 1250 and y < 170 end

-- To the left = the next screen, like turning a page. nil = not a swipe
local function swipe(x, y, from_x, from_y)
  local dx, dy = x - from_x, y - from_y
  if math.abs(dx) < SWIPE or math.abs(dx) < 2 * math.abs(dy) then return nil end
  return dx < 0 and "next" or "previous"
end

local function watch_sensors()
  local brighter = flip and SENSOR_UPPER or SENSOR_LOWER
  local next_event = touch.events(device)
  while next_event do
    local event, code, value = next_event()
    if not event then return end
    if event == touch.KEY and value == 1 then
      local level = "-"
      if code == SENSOR_UPPER or code == SENSOR_LOWER then
        level = light.step(dir .. "/brightness", code == brighter, dir)
      end
      write("keys", "a", code .. ">" .. level .. "\n") -- for the log
    end
  end
end

local function watch_touches()
  local next_touch = touch.touches(device)
  while next_touch do
    local px, py, length, from_px, from_py = next_touch()
    if not px then return end
    local ignored = exists("modal") -- the settings window reads the touches itself
      or px < EDGE or px >= SCREEN_WIDTH - EDGE
    local x, y = touch.landscape(px, py, flip)
    local from_x, from_y = touch.landscape(from_px, from_py, flip)
    local still = math.abs(x - from_x) < SWIPE and math.abs(y - from_y) < SWIPE
    if not ignored and still and length >= HOLD_TO_EXIT then
      signal("TERM")
    elseif not ignored then
      local target = swipe(x, y, from_x, from_y) or on_gear(x, y) and "settings" or "refresh"
      write("tap", "w", string.format("%s %d %d\n", target, px, py))
      signal("USR1")
    end
  end
end

if kind == "key" then
  watch_sensors()
else
  -- Comes back only when the device is missing, closed or broken. Without touch, nobody could end the panel.
  local ok, message = pcall(watch_touches)
  write("touch_error", "w", ok and "no more touches from " .. device or tostring(message))
  signal("TERM")
end
os.exit(1)
