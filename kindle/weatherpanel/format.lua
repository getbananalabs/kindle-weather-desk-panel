-- Times and numbers the way the settings ask for them. p = the picture that is being drawn, see screen.lua
local M = {}

-- The forecast uses local times such as 2027-01-31T08:00
function M.local_stamp(p, time) return os.date("!%Y-%m-%dT%H:%M", math.floor(time + p.offset)) end
function M.hour_of(stamp) return tonumber(stamp:sub(12, 13)) end
function M.minutes_of(stamp) return M.hour_of(stamp) * 60 + tonumber(stamp:sub(15, 16)) end

-- form: nil = 3:05 PM, "hour" = 3 PM, "bare" = 3:05. The 24-hour clock is always 15:05
function M.clock(p, stamp, form)
  local hour, minute = M.hour_of(stamp), tonumber(stamp:sub(15, 16))
  if p.conf.CLOCK ~= "12" then return string.format("%d:%02d", hour, minute) end
  local half = hour < 12 and "AM" or "PM"
  hour = (hour + 11) % 12 + 1
  if form == "hour" then return string.format("%d %s", hour, half) end
  if form == "bare" then return string.format("%d:%02d", hour, minute) end
  return string.format("%d:%02d %s", hour, minute, half)
end
function M.clock_at(p, time) return time and M.clock(p, M.local_stamp(p, time)) or "–" end

function M.date(p, stamp) return p.texts.date(tonumber(stamp:sub(9, 10)), tonumber(stamp:sub(6, 7))) end

local function in_units(p, celsius)
  return p.conf.UNITS == "imperial" and celsius * 9 / 5 + 32 or celsius
end
function M.degrees(p, celsius)
  local n = math.floor(in_units(p, celsius) + .5)
  return (n < 0 and "−" or "") .. string.format("%d°", math.abs(n))
end
-- To a tenth of a degree, without a needless zero
function M.exact_degrees(p, celsius)
  local value = in_units(p, celsius)
  local tenths = math.floor(math.abs(value) * 10 + .5)
  local text = string.format("%d", math.floor(tenths / 10))
  if tenths % 10 ~= 0 then text = text .. p.texts.point .. string.format("%d", tenths % 10) end
  return (value < 0 and tenths > 0 and "−" or "") .. text .. "°"
end

-- A positive number with a fixed count of decimals
function M.decimal(p, value, places)
  return (string.format("%." .. places .. "f", value):gsub("%.", p.texts.point))
end

return M
