-- Turns weather from Home Assistant into the shape of an Open-Meteo forecast, which screen.lua draws.
-- docs/home-assistant.md describes the data.
local astro, unix_time = require("astro"), require("dates")
local M = {}

local HOUR, DAY, DAYS = 3600, 86400, 8
M.HOURS_TO_DRAW, M.HOURS_TO_START = 16, 25 -- new data must also cover the sentence about rain
local DAY_SHIFT = 6 * HOUR -- a daily entry may be stamped at midnight of another zone or before a clock change
local LARGEST_OFFSET = 14 * HOUR
local MM_IN_INCH = 25.4

-- Conditions of Home Assistant as WMO weather codes
local CODES = {
  ["clear-night"] = 0, sunny = 0, windy = 1, partlycloudy = 2, cloudy = 3, ["windy-variant"] = 3, exceptional = 3,
  fog = 45, rainy = 61, pouring = 65, hail = 65, snowy = 71, ["snowy-rainy"] = 71,
  lightning = 95, ["lightning-rainy"] = 95,
}
local SNOW = { snowy = true, ["snowy-rainy"] = true }
local WET = { rainy = true, pouring = true, hail = true, ["lightning-rainy"] = true, snowy = true, ["snowy-rainy"] = true }

-- Returns the forecast, or nil and what is missing. data = the downloaded file, hours = how many it must cover
function M.convert(data, lat, lon, now, hours)
  if type(data.hourly) ~= "table" or type(data.daily) ~= "table" then return nil, "no hourly or daily forecast" end
  local offset = tonumber(data.utc_offset)
  if not offset or offset ~= math.floor(offset) or math.abs(offset) > LARGEST_OFFSET then return nil, "no utc_offset" end
  local function celsius(value)
    value = tonumber(value)
    return value and data.temperature_unit == "°F" and (value - 32) * 5 / 9 or value
  end
  local function millimeters(value)
    value = tonumber(value)
    return value and data.precipitation_unit == "in" and value * MM_IN_INCH or value
  end
  local function stamp(time) return os.date("!%Y-%m-%dT%H:%M", time + offset) end

  local code, temperature = CODES[data.condition], celsius(data.temperature)
  if not (code and temperature) then return nil, "no current condition or temperature" end

  local hourly = {
    time = {}, temperature_2m = {}, weather_code = {}, is_day = {},
    precipitation = {}, snowfall = {}, precipitation_probability = {},
  }
  local daily = { time = {}, weather_code = {}, sunrise = {}, sunset = {}, high = {}, low = {} }
  local midnight = now - (now + offset) % DAY

  local light = {} -- sunrise and sunset of each day
  for day = 1, DAYS do
    local start = midnight + (day - 1) * DAY
    local rise, set = astro.suntimes(start + DAY / 2, lat, lon)
    rise, set = math.max(rise, start), math.min(set, start + DAY - 60) -- polar day
    light[day] = { rise, set }
    daily.time[day] = stamp(start):sub(1, 10)
    daily.sunrise[day], daily.sunset[day] = stamp(rise), stamp(set)
  end
  local function is_day(time)
    local today = light[math.floor((time - midnight) / DAY) + 1]
    return today and time >= today[1] and time < today[2] and 1 or 0
  end
  for i = 1, DAYS * 24 do
    local time = midnight + (i - 1) * HOUR
    hourly.time[i], hourly.is_day[i] = stamp(time), is_day(time)
  end

  for _, entry in ipairs(data.hourly) do
    local time = unix_time(entry.datetime)
    local i = time and math.floor((time - midnight) / HOUR) + 1
    if i and i >= 1 and i <= DAYS * 24 then
      hourly.temperature_2m[i], hourly.weather_code[i] = celsius(entry.temperature), CODES[entry.condition]
      -- Home Assistant counts rain from the time of the entry, Open-Meteo up to it
      -- Some integrations give only the condition
      local amount = millimeters(entry.precipitation) or WET[entry.condition] and 1 or 0
      hourly.precipitation[i + 1] = amount
      hourly.snowfall[i + 1] = SNOW[entry.condition] and amount or 0
      hourly.precipitation_probability[i + 1] = tonumber(entry.precipitation_probability)
    end
  end
  for _, entry in ipairs(data.daily) do
    local time = unix_time(entry.datetime)
    if not time then -- a date alone
      time = unix_time(tostring(entry.datetime) .. "T12:00:00Z")
      time = time and time - offset
    end
    local day = time and math.floor((time - midnight + DAY_SHIFT) / DAY) + 1
    if day and day >= 1 and day <= DAYS then
      daily.weather_code[day] = CODES[entry.condition]
      daily.high[day], daily.low[day] = celsius(entry.temperature), celsius(entry.templow)
    end
  end

  local next_hour = math.floor((now - midnight) / HOUR) + 2
  for i = next_hour, next_hour + hours - 1 do
    if not (hourly.temperature_2m[i] and hourly.weather_code[i]) then
      return nil, "the hourly forecast has no " .. (hourly.time[i] or "next hours")
    end
  end

  if not (daily.weather_code[2] and daily.high[2]) then return nil, "no daily forecast for tomorrow" end

  local wet, snow = WET[data.condition] and 1 or 0, SNOW[data.condition] and 1 or 0
  if not hourly.precipitation[next_hour] then -- the forecast begins at the next hour
    hourly.precipitation[next_hour], hourly.snowfall[next_hour] = wet, snow
  end
  return {
    utc_offset_seconds = offset, latitude = lat, longitude = lon, hourly = hourly, daily = daily,
    current = {
      temperature_2m = temperature, apparent_temperature = celsius(data.feels_like), weather_code = code,
      is_day = is_day(now), precipitation = wet, snowfall = snow,
    },
  }
end

return M
