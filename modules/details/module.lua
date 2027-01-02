-- The screen with details: temperature, rain and gusts for 36 hours, and four numbers below.
local files, json, format = require("files"), require("json"), require("format")
local clock, hour_of = format.clock, format.hour_of
local M = {}

-- Open-Meteo, whatever the source of the other weather is
local DETAILS = "http://api.open-meteo.com/v1/forecast?forecast_days=4&hourly=temperature_2m,precipitation,wind_gusts_10m"
  .. ",uv_index,relative_humidity_2m,pressure_msl&"
local POLLEN_NOW = "http://air-quality-api.open-meteo.com/v1/air-quality"
  .. "?current=alder_pollen,birch_pollen,grass_pollen,mugwort_pollen,olive_pollen,ragweed_pollen&"

local LEFT, RIGHT = 60, 1388
local HOURS = 36
local FIRST_X, HOUR_WIDTH = 72, 36
local CURVE_TOP = 264
local RAIN_HEIGHT, LEAST_SCALE = 78, 2 -- a column of 2 mm an hour always fits
-- Positions alone, and with the bar of buttons below
local FREE = { curve = 440, area = 478, hours = 520, rain = 592, rain_line = 690, wind = 744, gusts = 800, line = 842, label = 890, value = 936 }
local ABOVE_BAR = { curve = 428, area = 466, hours = 508, rain = 574, rain_line = 668, wind = 718, gusts = 772, line = 812, label = 854, value = 897 }
local MPH, INCH, INHG = .621371, 1 / 25.4, .02953
local UV_LEVELS = { 2, 5, 7, 10 } -- the highest whole number of each level
-- Grains in a cubic meter where the medium and the high level begin. Below 1 there is none
local POLLEN = { alder = { 10, 100 }, birch = { 10, 100 }, olive = { 10, 100 }, grass = { 5, 50 }, mugwort = { 5, 50 }, ragweed = { 5, 50 } }

function M.fetch(context)
  local state = context.state
  local details, text = context.download(DETAILS .. context.position)
  if not (details and details.hourly) then return end
  files.write(state .. "/details.json", text)
  files.write(state .. "/details_fetched", string.format("%d", context.now))
  local pollen, pollen_text = context.download(POLLEN_NOW .. context.position)
  if pollen and pollen.current then files.write(state .. "/pollen.json", pollen_text)
  else os.remove(state .. "/pollen.json") end
end

local function draw_header(p, texts)
  p.canvas.text("title", LEFT, 87, texts.title)
  local fetched = tonumber(files.read(p.state .. "/details_fetched") or "") or p.fetched
  local age = p.now - fetched
  p.canvas.text("label", LEFT, 127,
    age > p.refresh * 90 + 600 and p.texts.stale:format(format.clock_at(p, fetched)) or texts.subtitle)
end

local function strongest_pollen(p, texts)
  local data, best, name = json(files.read(p.state .. "/pollen.json")), 0, nil
  local known = false
  for plant, limits in pairs(POLLEN) do
    local grains = data and data.current and data.current[plant .. "_pollen"]
    if grains then
      known = true
      -- comparable between plants: 0 to 1 = low, to 2 = medium, above = high
      local strength = grains < 1 and 0 or grains < limits[1] and grains / limits[1]
        or grains < limits[2] and 1 + grains / limits[2] or 2 + grains / limits[2]
      if strength > best then best, name = strength, plant end
    end
  end
  if not known then return nil end
  if not name then return texts.no_pollen end
  return texts.plants[name] .. ", " .. texts.pollen_levels[math.min(3, math.floor(best) + 1)]
end

function M.draw(p)
  local canvas, texts, imperial = p.canvas, p.own, p.conf.UNITS == "imperial"
  local data = json(files.read(p.state .. "/details.json"))
  local hourly = data and data.hourly
  local first
  for i, time in ipairs(hourly and hourly.time or {}) do
    if time > p.stamp then first = i - 1; break end
  end
  if not first or first < 1 or not hourly.time[first + HOURS] then return nil, p.own.missing end

  local last
  for i = first, first + HOURS do -- a missing temperature is the same as the one before it
    last = hourly.temperature_2m[i] or last
    hourly.temperature_2m[i] = last
  end
  for i = first + HOURS, first, -1 do
    last = hourly.temperature_2m[i] or last
    hourly.temperature_2m[i] = last
  end
  if not last then return nil, p.own.missing end
  draw_header(p, texts)
  local at = p.bar and ABOVE_BAR or FREE
  local CURVE_BOTTOM, AREA_BOTTOM, RAIN_BOTTOM = at.curve, at.area, at.rain_line

  local function x_of(i) return FIRST_X + i * HOUR_WIDTH end
  local function value(name, i) return hourly[name][first + i] end

  -- Temperature
  local low, high = math.huge, -math.huge
  for i = 0, HOURS do
    low, high = math.min(low, value("temperature_2m", i)), math.max(high, value("temperature_2m", i))
  end
  local span = math.max(high - low, 4) -- a calm day stays calm
  local function y_of(temperature) return CURVE_BOTTOM - (temperature - low) / span * (CURVE_BOTTOM - CURVE_TOP) end
  local tops = {}
  for i = 0, HOURS - 1 do
    local a, b = y_of(value("temperature_2m", i)), y_of(value("temperature_2m", i + 1))
    for step = 0, HOUR_WIDTH - 1 do tops[#tops + 1] = a + (b - a) * step / HOUR_WIDTH end
  end
  tops[#tops + 1] = y_of(value("temperature_2m", HOURS))
  canvas.text("label", LEFT, 186, texts.temperature)
  canvas.graph(x_of(0), tops, AREA_BOTTOM, 221, 6)
  canvas.rect(LEFT, AREA_BOTTOM, RIGHT - LEFT, 3)

  local total, most = 0, LEAST_SCALE
  for i = 1, HOURS do -- an amount covers the hour before its time
    local amount = value("precipitation", i) or 0
    total, most = total + amount, math.max(most, amount)
  end

  local strong = imperial and 40 or 60
  for i = 0, HOURS do
    local stamp, x = hourly.time[first + i], x_of(i)
    if hour_of(stamp) == 0 and i > 0 and i < HOURS - 4 then
      for y = 196, AREA_BOTTOM - 8, 12 do canvas.rect(x - 1, y, 3, 3) end
      local date = os.date("!*t", p.now + p.offset + i * 3600)
      canvas.text("hour", x + 14, 212, p.texts.days[date.wday])
    end
    if i % 3 == 0 and i > 0 and i < HOURS then
      local highest = math.min(y_of(value("temperature_2m", i - 1)), y_of(value("temperature_2m", i)), y_of(value("temperature_2m", i + 1)))
      canvas.text("hour", x, math.floor(highest) - 14, format.degrees(p, value("temperature_2m", i)), "center")
      canvas.text("label", x, at.hours, clock(p, stamp, "hour"), "center")
      local gust = 0
      for k = i, math.min(i + 2, HOURS) do gust = math.max(gust, value("wind_gusts_10m", k) or 0) end
      gust = math.floor(gust * (imperial and MPH or 1) + .5)
      canvas.text("hour", x, at.gusts, string.format("%d", gust), "center")
      if gust >= strong then canvas.invert(x - 40, at.gusts - 36, 80, 50, 14) end
    end
    if i < HOURS then
      local amount = value("precipitation", i + 1) or 0
      if amount > 0 then
        local height = math.max(4, math.floor(amount / most * RAIN_HEIGHT + .5))
        canvas.rect(x + 5, RAIN_BOTTOM - height, HOUR_WIDTH - 10, height)
      end
    end
  end
  local amount = imperial and format.decimal(p, total * INCH, 2) .. " in" or format.decimal(p, total, 1) .. " mm"
  canvas.text("label", LEFT, at.rain, texts.rain:format(amount))
  canvas.rect(LEFT, RAIN_BOTTOM, RIGHT - LEFT, 3)
  canvas.text("label", LEFT, at.wind, texts.wind:format(imperial and "mph" or "km/h", strong))
  canvas.rect(LEFT, at.line, RIGHT - LEFT, 3)

  -- Numbers
  local evening = hour_of(p.stamp) >= 18
  local day, uv = (evening and format.local_stamp(p, p.now + 86400) or p.stamp):sub(1, 10), nil
  for i, time in ipairs(hourly.time) do
    local index = hourly.uv_index and hourly.uv_index[i]
    if index and time:sub(1, 10) == day then uv = math.max(uv or 0, index) end
  end
  local numbers = {}
  local function add(label, text) if text then numbers[#numbers + 1] = { label, text } end end
  if uv then
    uv = math.floor(uv + .5)
    local level = 1
    for _, highest in ipairs(UV_LEVELS) do if uv > highest then level = level + 1 end end
    add(evening and texts.uv_tomorrow or texts.uv, string.format("%d, %s", uv, texts.uv_levels[level]))
  end
  local humidity = value("relative_humidity_2m", 0)
  add(texts.humidity, humidity and texts.percent:format(math.floor(humidity + .5)))
  local pressure, later = value("pressure_msl", 0), value("pressure_msl", 6)
  if pressure and later then
    local trend = later - pressure
    local number = imperial and format.decimal(p, pressure * INHG, 2) .. " inHg" or string.format("%.0f hPa", pressure)
    add(texts.pressure, number .. ", " .. texts.trend[trend < -1 and 1 or trend > 1 and 3 or 2])
  end
  add(texts.pollen, strongest_pollen(p, texts))

  -- Columns as wide as their texts, with the same space between them
  for _, style in ipairs({ "value", "value2", "label" }) do
    local widths, sum = {}, 0
    for i, number in ipairs(numbers) do
      widths[i] = math.max(canvas.width("label", number[1]), canvas.width(style, number[2]))
      sum = sum + widths[i]
    end
    local gap = (RIGHT - LEFT - sum) / math.max(1, #numbers - 1)
    if gap >= 36 or style == "label" then
      local x = LEFT
      for i, number in ipairs(numbers) do
        canvas.text("label", x, at.label, number[1])
        canvas.text(style, x, at.value, number[2])
        x = x + widths[i] + math.min(gap, 130)
      end
      break
    end
  end
  return "Open-Meteo"
end

return M
