-- What to expect in the morning: one line for the evening and the night on the main screen
local format = require("format")
local M = {}

local EVENING, DAWN = 18, 5 -- hours between which the line is shown
local WET = .1 -- mm an hour
local FREEZING = { [56] = true, [57] = true, [66] = true, [67] = true }

-- Returns the line, or nil in the daytime, when it is turned off or when the forecast does not reach that far.
-- sky(code) = the name of the weather in texts.sky
function M.line(p, sky)
  local hour, texts, hourly = format.hour_of(p.stamp), p.texts.morning, p.hourly
  if p.conf.SHOW_MORNING == "off" or hour < EVENING and hour >= DAWN then return nil end
  local day = hour >= EVENING and p.today + 1 or p.today
  local seven
  for i, time in ipairs(hourly.time) do
    if time == p.daily.time[day] .. "T07:00" then seven = i; break end
  end
  if not seven or not hourly.temperature_2m[seven] then return nil end

  -- Before leaving home: the worst weather between 6 and 8
  local code
  for i = seven - 1, seven + 1 do
    if hourly.weather_code[i] then code = math.max(code or 0, hourly.weather_code[i]) end
  end
  if not code then return nil end

  -- The night: does water freeze on the ground, does ice or snow cover the car
  local ice, cover, wet = false, false, (p.current.precipitation or 0) >= WET
  for i = math.max(1, seven - 15), seven + 1 do
    local degrees, weather = hourly.temperature_2m[i], hourly.weather_code[i]
    if degrees and weather then
      if (hourly.precipitation[i] or 0) >= WET then wet = true end
      local snow = (hourly.snowfall[i] or 0) > 0
      if FREEZING[weather] then ice, cover = true, true end
      if degrees <= 0 and wet then ice, cover = true, true end
      -- Under a clear sky glass gets a few degrees colder than the air
      if i < seven - 11 then snow = false
      elseif degrees <= 0 and weather <= 48 and weather ~= 3 or degrees <= 2 and weather <= 1 and hourly.is_day[i] == 0 then cover = true end
      if snow and degrees <= 1 then cover = true end
    end
  end
  if hourly.temperature_2m[seven] > 3 then ice, cover = false, false end -- it has melted

  local name = p.texts.sky[sky(code)]:gsub("^%u", string.lower)
  local line = (day == p.today and texts.today or texts.tomorrow):format(format.degrees(p, hourly.temperature_2m[seven]), name)
  local advice = ice and cover and texts.both or ice and texts.ice or cover and texts.cover
  return advice and line .. ", " .. advice or line
end

return M
