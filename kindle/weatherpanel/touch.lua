-- Reads the raw input devices of the Kindle (struct input_event on 32-bit ARM, 16 bytes).
local M = {}

local EV_SYN, EV_KEY, EV_ABS = 0, 1, 3
local BTN_TOUCH, ABS_SLOT, ABS_X, ABS_Y, ABS_TRACKING_ID = 330, 47, 53, 54, 57
local LIFTED = 4294967295 -- tracking id -1
local LONG_SIDE, SHORT_SIDE = 1448, 1072

M.KEY = EV_KEY

-- Returns a function that waits for the next event and gives its type, code, value and time in seconds
function M.events(device)
  local file = io.open(device, "rb")
  if not file then return nil end
  file:setvbuf("no")
  return function()
    local event = file:read(16)
    if not event or #event < 16 then return nil end
    local b = { event:byte(1, 16) }
    local function u16(i) return b[i] + b[i + 1] * 256 end
    local function u32(i) return u16(i) + u16(i + 2) * 65536 end
    return u16(9), u16(11), u32(13), u32(1) + u32(5) / 1e6
  end
end

-- Returns a function that waits for one touch and gives x and y on the portrait screen, its length in
-- seconds and the x, y and time where it began. The screen reports a position only when it changes, so the last one has to be remembered.
function M.touches(device, x, y)
  local next_event, down, from_x, from_y = M.events(device), nil, nil, nil
  if not next_event then return nil end
  local finger = 0
  return function()
    while true do
      local kind, code, value, time = next_event()
      if not kind then return nil end
      if kind == EV_ABS and code == ABS_SLOT then finger = value
      elseif kind == EV_ABS and finger > 0 then code = nil -- only the first finger counts
      elseif kind == EV_ABS and code == ABS_X then x = value
      elseif kind == EV_ABS and code == ABS_Y then y = value
      elseif kind == EV_SYN then -- the end of one report, the first one says where the finger came down
        if down and not from_x then from_x, from_y = x or 0, y or 0 end
      elseif (kind == EV_KEY and code == BTN_TOUCH) or (kind == EV_ABS and code == ABS_TRACKING_ID) then
        local pressed = value ~= (kind == EV_KEY and 0 or LIFTED)
        if pressed then
          down = down or time
        elseif down then
          local length, began = time - down, down
          local start_x, start_y = from_x or x or 0, from_y or y or 0
          down, from_x, from_y = nil, nil, nil
          return x or 0, y or 0, length, start_x, start_y, began
        end
      end
    end
  end
end

-- Portrait position to landscape. flip = the panel is turned to the left
function M.landscape(x, y, flip)
  if flip then return LONG_SIDE - 1 - y, x end
  return y, SHORT_SIDE - 1 - x
end

return M
