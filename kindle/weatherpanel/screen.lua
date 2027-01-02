-- Lays out the weather screen. All positions are pixels in landscape, 1448 x 1072.
local files, json, astro, shapes = require("files"), require("json"), require("astro"), require("shapes")
local homeassistant, format, warnings = require("homeassistant"), require("format"), require("warnings")
local morning, modules, bar = require("morning"), require("modules"), require("bar")
local local_stamp, hour_of, minutes_of = format.local_stamp, format.hour_of, format.minutes_of
local clock, clock_at, degrees, exact_degrees = format.clock, format.clock_at, format.degrees, format.exact_degrees
local M = {}

local LEFT, RIGHT = 60, 1388
local ICON_X, ICON_Y = RIGHT - 50, 49 -- the gear, or its dark versions right after a tap
local DAY = 86400
local LOW_BATTERY = 20
local WET = .1 -- mm an hour that count as rain
local BOX_END = 918 -- the black box of a warning is left of the footer
-- Where the lowest parts are: without the bar with buttons, and above it
local LOW = { line = 1042, box = 972, box_height = 70, days = 656, name = 76, icon = 110, icon_y = 90, degrees = 250, label = 292 }
local ABOVE_BAR = { line = 948, box = 908, box_height = 62, days = 642, name = 52, icon = 88, icon_y = 64, degrees = 204, label = 242 }

-- Texts and icons for WMO weather codes: { highest code, text, icon }
local SKY = {
  { 0, "clear", "sun" }, { 1, "mostly", "sun" }, { 2, "partly", "partly" }, { 3, "cloudy", "cloud" },
  { 49, "fog", "fog" }, { 57, "drizzle", "drizzle" }, { 67, "rain", "rain" }, { 77, "snow", "snow" },
  { 82, "showers", "rain" }, { 86, "snowshowers", "snow" }, { 99, "storm", "storm" },
}
local AT_NIGHT = { sun = "moon", partly = "partlynight" }

local function sky(code)
  for _, row in ipairs(SKY) do
    if code <= row[1] then return row[2], row[3] end
  end
  return "storm", "storm"
end

local function weather_icon(p, code, is_day, size, x, y)
  local _, name = sky(code)
  if not is_day then name = AT_NIGHT[name] or name end
  p.canvas.image(name .. size, x, y)
end

-- Highest or lowest (better = math.max or math.min) temperature in some hours of a day
local function extreme(p, day, from, count, better)
  local hourly, first = p.hourly, nil
  for i, time in ipairs(hourly.time) do
    if time == p.daily.time[day] .. from then first = i; break end
  end
  local result, found = nil, 0
  for i = first or 1, first and first + count - 1 or 0 do
    local value = hourly.temperature_2m[i]
    if value then result, found = result and better(result, value) or value, found + 1 end
  end
  return result, found == count
end
-- Home Assistant often has hours for two days only. The daily forecast then gives the temperature, for a night
-- the low of the day after it, because nights are coldest in the morning.
local function day_high(p, day)
  local result, complete = extreme(p, day, "T08:00", 12, math.max)
  return not complete and p.daily.high and p.daily.high[day] or result
end
local function night_low(p, day)
  local result, complete = extreme(p, day, "T20:00", 13, math.min)
  local low = p.daily.low
  return not complete and low and (low[day + 1] or low[day]) or result
end

-- Parts of the screen

local function draw_footer(p)
  if p.conf.FOOTER == "off" then return end
  p.canvas.image("footer", RIGHT - p.canvas.size("footer"), p.low.line - 28)
end

local function draw_settings_icon(p)
  p.canvas.image("gear", ICON_X, ICON_Y)
  for _, name in ipairs({ "busy", "gearbusy" }) do
    local at = p.canvas.save_image(name, p.state .. "/" .. name .. ".pgm", ICON_X, ICON_Y, p.flip)
    files.write(p.state .. "/" .. name .. ".pos", at)
  end
end

local function draw_message(p, message)
  if p.battery and p.battery <= LOW_BATTERY then
    p.canvas.text("label", LEFT, p.low.line, p.texts.battery:format(p.battery))
  end
  p.canvas.text("title", 724, 500, message[1], "center")
  p.canvas.text("body", 724, 566, message[2], "center")
end

local function draw_header(p)
  local canvas, texts = p.canvas, p.texts
  local width = canvas.text("title", LEFT, 87, texts.days[p.weekday])
  canvas.text("titlel", LEFT + width + 14, 87, format.date(p, p.stamp))
  if texts.names then -- name days, in languages that have them
    local function name(time)
      local date = os.date("!*t", time + p.offset)
      return texts.names[date.month][date.day]
    end
    canvas.text("label", LEFT, 127, texts.nameday:format(name(p.now), name(p.now + DAY)))
  end

  local refresh, status = p.refresh * 60, nil
  if p.now - p.fetched > refresh * 1.5 + 600 then
    status = texts.stale:format(clock_at(p, p.fetched))
  else
    local next_update = math.min(p.fetched + refresh, math.max(p.midnight, p.fetched))
    status = texts.updated:format(clock_at(p, p.fetched), clock_at(p, next_update))
  end
  canvas.text("label", ICON_X - 16, 87, status, "right")
end

local function draw_now(p)
  local canvas, texts, current, own = p.canvas, p.texts, p.current, p.extra
  -- Name days above it push the whole column a little lower
  local down = texts.names and { 28, 24, 18, 14 } or { 0, 0, 0, 0 }

  local now = own.temperature and exact_degrees(p, own.temperature) or degrees(p, current.temperature_2m)
  canvas.text(canvas.fit(445, now, "temp", "temp2", "temp3"), 52, 344 + down[1], now)

  weather_icon(p, current.weather_code, current.is_day ~= 0, 120, 46, 393 + down[2])
  local condition = texts.sky[(sky(current.weather_code))]
  local first, second = condition:match("^(%S+)%s+(.+)$")
  if canvas.width("cond", condition) <= 320 then
    canvas.text("cond", 180, 471 + down[2], condition)
  elseif first then
    canvas.text("value", 180, 446 + down[2], first)
    canvas.text("value", 180, 494 + down[2], second)
  else
    canvas.text("value2", 180, 468 + down[2], condition)
  end

  -- With an own thermometer, the forecast of "feels like" moves by the same difference
  local difference = own.temperature and own.temperature - current.temperature_2m or 0
  local feels = own.feels or current.apparent_temperature and current.apparent_temperature + difference
  if feels then canvas.text("body", LEFT, 562 + down[3], texts.feels:format(degrees(p, feels))) end

  local ahead
  if hour_of(p.stamp) >= 18 then
    ahead = texts.evening:format(degrees(p, night_low(p, p.today)), degrees(p, day_high(p, p.today + 1)))
  else
    ahead = texts.daytime:format(degrees(p, day_high(p, p.today)), degrees(p, night_low(p, p.today)))
  end
  canvas.text(canvas.fit(450, ahead, "body", "label"), LEFT, feels and 610 + down[4] or 586 + down[3], ahead)
end

local function draw_hours(p)
  local canvas, hourly = p.canvas, p.hourly
  local line = morning.line(p, sky)
  if line then canvas.text(canvas.fit(850, line, "value2", "hour", "label"), 538, 165, line)
  else canvas.text("label", 538, 165, p.texts.hours) end
  for k = 0, 5 do
    local i, center = p.next_hour + k * 3, 600 + k * 145.2
    canvas.text("hour", center, 222, clock(p, hourly.time[i], "hour"), "center")
    weather_icon(p, hourly.weather_code[i], hourly.is_day[i] ~= 0, 88, center - 44, 237)
    canvas.text("num", center, 371, degrees(p, hourly.temperature_2m[i]), "center")
  end
  canvas.rect(538, 405, 850, 3)
end

local function draw_air(p)
  local canvas, level = p.canvas, p.extra.air
  local text = level and p.texts.aqi[level] or p.texts.noair
  canvas.text("label", 538, 459, p.texts.air)
  canvas.text(canvas.fit(236, text, "value", "value2", "hour"), 538, 507, text)
  if not level then return end
  for i = 1, 6 do canvas.image(i <= level and "pill1" or "pill0", 538 + (i - 1) * 38, 537) end
end

local function draw_sun(p)
  local sunrise, sunset = p.daily.sunrise[p.today], p.daily.sunset[p.today]
  p.canvas.text("label", 792, 459, p.texts.sun)
  p.canvas.text("value2", 792, 506, clock(p, sunrise, "bare") .. "–" .. clock(p, sunset, "bare"))
  shapes.sun_path(p.canvas, 792, 519, 246, 92, minutes_of(sunrise), minutes_of(sunset), minutes_of(p.stamp))
end

local function draw_moon(p)
  local canvas, texts, phase = p.canvas, p.texts, astro.phase(p.now)
  local rise, set = astro.moontimes(p.now, p.extra.lat or p.weather.latitude, p.extra.lon or p.weather.longitude)
  local name = texts.phases[astro.name(phase)]
  canvas.text("label", 1069, 459, texts.moon)
  canvas.text(canvas.fit(320, name, "value2", "hour", "label"), 1069, 506, name)
  -- A smaller moon makes room for longer texts
  local rises, sets = texts.rises:format(clock_at(p, rise)), texts.sets:format(clock_at(p, set))
  local text_x = math.floor(math.min(1178, RIGHT - math.max(canvas.width("label", rises), canvas.width("label", sets))))
  local size = text_x - 14 - 1068
  local lit = (p.extra.lat or 0) < 0 and 1 - phase or phase -- from the southern half of the world, it is the other way round
  shapes.moon(canvas, 1068, math.floor(573 - size / 2), size, lit)
  canvas.text("label", text_x, 564, rises)
  canvas.text("label", text_x, 604, sets)
end

local function draw_days(p)
  local canvas, texts, daily, top = p.canvas, p.texts, p.daily, p.low.days
  local baseline, label_y = top + p.low.degrees, top + p.low.label
  canvas.rect(LEFT, top, RIGHT - LEFT, 3)
  local name_style = "day"
  for _, name in ipairs(texts.days) do
    if canvas.width("day", name) > 200 then name_style = "hour" end
  end
  for k = 1, 6 do
    local i, center = p.today + k, 155 + (k - 1) * 227.6
    if daily.time[i] and daily.weather_code[i] then
      canvas.text(name_style, center, top + p.low.name, texts.days[(p.weekday - 1 + k) % 7 + 1], "center")
      weather_icon(p, daily.weather_code[i], true, p.low.icon, center - p.low.icon / 2, top + p.low.icon_y)
      local high, low = day_high(p, i), night_low(p, i)
      if high and low then -- side by side, as far apart as the numbers allow
        high, low = degrees(p, high), degrees(p, low)
        local high_width = math.max(canvas.width("title", high), canvas.width("label", texts.day))
        local low_width = math.max(canvas.width("night", low), canvas.width("label", texts.night))
        local gap = math.max(12, math.min(26, 206 - high_width - low_width))
        local half = (high_width + gap + low_width) / 2
        local high_x, low_x = center - half + high_width / 2, center + half - low_width / 2
        canvas.text("title", high_x, baseline, high, "center")
        canvas.text("label", high_x, label_y, texts.day, "center")
        canvas.text("night", low_x, baseline, low, "center")
        canvas.text("label", low_x, label_y, texts.night, "center")
      end
    end
  end
end

-- One sentence about rain or snow in the next 24 hours.
-- An hourly amount covers the hour before its time, so rain starts one row earlier.
local function precipitation(p)
  local hourly, current, texts, first = p.hourly, p.current, p.texts.precip, p.next_hour
  local function wet(i) return (hourly.precipitation[i] or 0) >= WET end
  local function kind(snowfall) return (snowfall or 0) > 0 and "snow" or "rain" end
  local function at(i) return clock(p, hourly.time[math.max(i, 1)], "hour") end

  if (current.precipitation or 0) >= WET then
    local now = kind(current.snowfall)
    for i = first, first + 24 do
      if not wet(i) then return i == first and texts[now .. "soon"] or texts[now .. "stop"]:format(at(i - 1)) end
    end
    return texts[now .. "all"]
  end
  for i = first, first + 24 do
    if wet(i) then
      local chance = hourly.precipitation_probability and hourly.precipitation_probability[i]
      local certainty = chance and chance < 50 and "maybe" or ""
      return texts[kind(hourly.snowfall[i]) .. certainty]:format(at(i - 1))
    end
  end
  return texts.dry
end

-- The official warning in a black box, in the longest wording that fits. False when there is none.
local function draw_warning(p, low_battery)
  local warning, count = warnings.current(p.conf, p.state, p.now)
  if not warning then return false end
  local canvas, texts = p.canvas, p.texts.warning
  local function day(time)
    local stamp = local_stamp(p, time)
    if stamp:sub(1, 10) == p.stamp:sub(1, 10) then return texts.today end
    if stamp:sub(1, 10) == local_stamp(p, p.now + DAY):sub(1, 10) then return texts.tomorrow end
    return format.date(p, stamp)
  end
  local function hour(time) -- mostly a full hour, which is shorter with AM and PM
    return clock(p, local_stamp(p, time), time % 3600 == 0 and "hour" or nil)
  end
  -- Services end a warning at 12:59:59
  local from, to = warning.from, math.floor((warning.to + 59) / 60) * 60
  local ending = day(to) == texts.today and texts.until_time:format(hour(to)) or texts.until_day:format(day(to), hour(to))
  local time, short = ending, ending
  if from > p.now then
    short = day(from) == texts.today and texts.starts_today:format(hour(from)) or texts.starts:format(day(from), hour(from))
    time = day(from) == day(to) and texts.same_day:format(day(from), hour(from), hour(to))
      or texts.two_days:format(day(from), hour(from), day(to), hour(to))
  end
  local level = texts.levels[warning.level]
  local more = count > 1 and texts.more:format(count - 1) or nil
  local function tail(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = select(i, ...) end
    return table.concat(parts, ", ")
  end
  local name = texts.kinds[warning.kind] or texts.kinds.other
  local space = (p.conf.FOOTER == "off" and RIGHT or BOX_END) - LEFT - 84 - 26
  local rest, style
  for _, candidate in ipairs({ -- the level and the start are never left out
    { "body", tail(time, level, more, low_battery) }, { "label", tail(time, level, more, low_battery) },
    { "label", tail(time, level, low_battery) }, { "label", tail(short, level, low_battery) },
    { "label", tail(time, level) }, { "label", tail(short, level) },
  }) do
    style, rest = candidate[1], candidate[2]
    if canvas.width("value2", name) + 14 + canvas.width(style, rest) <= space then break end
  end
  local width = math.ceil(84 + canvas.width("value2", name) + 14 + canvas.width(style, rest) + 26)
  local y, height = p.low.box, p.low.box_height
  local baseline = y + height / 2 + 15
  canvas.image("warning", LEFT + 20, y + height / 2 - 24)
  canvas.text("value2", LEFT + 84, baseline, name)
  canvas.text(style, LEFT + 98 + canvas.width("value2", name), baseline, rest)
  canvas.invert(LEFT, y, width, height, 16)
  return true
end

local function draw_bottom_line(p, line)
  local low = p.battery and p.battery <= LOW_BATTERY and p.texts.battery:format(p.battery) or nil
  if not p.box_y and draw_warning(p, low) then return end -- the picture stays without warnings
  if low and p.box_y then -- over a picture
    local width = math.ceil(p.canvas.width("value2", low)) + 52
    p.canvas.clear(LEFT, p.box_y, width, LOW.box_height)
    p.canvas.text("value2", LEFT + 26, p.box_y + 50, low)
    p.canvas.invert(LEFT, p.box_y, width, LOW.box_height, 16)
    return
  end
  if low then line = line and line .. ". " .. low or low end
  if line then p.canvas.text("label", LEFT, p.low.line, line) end
end

-- A row of dots says which of the screens this is
local function draw_dots(p)
  local count = #p.screens
  if count < 2 or p.bar == "bar" then return end
  for i = 1, count do
    p.canvas.image(i == p.position and "dot1" or "dot0", 724 - (count * 26 - 12) / 2 + (i - 1) * 26, 1053)
  end
end

-- Finds today and the next full hour in the forecast. False when it is missing or too old.
local function locate(p)
  p.weather = json(files.read(p.state .. "/weather.json"))
  p.extra = json(files.read(p.state .. "/extra.json")) or {}
  p.fetched = tonumber(files.read(p.state .. "/fetched") or "")
  if not (p.weather and p.fetched) then return false end
  if p.weather.temperature then -- the file from Home Assistant
    p.weather = homeassistant.convert(p.weather, p.extra.lat, p.extra.lon, p.now, homeassistant.HOURS_TO_DRAW)
    if not p.weather then return false end
  end
  p.offset = p.weather.utc_offset_seconds or 0
  p.current, p.hourly, p.daily = p.weather.current, p.weather.hourly, p.weather.daily
  p.stamp = local_stamp(p, p.now)
  p.weekday = tonumber(os.date("!%w", p.now + p.offset)) + 1
  for i, time in ipairs(p.hourly.time) do
    if time > p.stamp then p.next_hour = i; break end
  end
  for i, time in ipairs(p.daily.time) do
    if time == p.stamp:sub(1, 10) then p.today = i end
  end
  return p.next_hour and p.today and p.hourly.time[p.next_hour + 15] and p.daily.time[p.today + 1] and true or false
end

-- Everything that does not need a forecast: the offset of the local time and the midnight when the date changes.
-- run.sh draws the panel again then, or when a warning ends
local function set_time(p)
  p.offset = p.offset or tonumber(files.read(p.state .. "/offset") or "")
  if not p.offset then return false end
  p.stamp = local_stamp(p, p.now)
  p.midnight = p.now - (p.now + p.offset) % DAY + DAY
  local warning = warnings.current(p.conf, p.state, p.now)
  files.write(p.state .. "/midnight", string.format("%d", math.min(p.midnight, warning and warning.to or p.midnight) + 10))
  files.write(p.state .. "/offset", string.format("%d", p.offset))
  return true
end

local function draw_weather(p)
  draw_header(p)
  draw_now(p)
  draw_hours(p)
  draw_air(p)
  draw_sun(p)
  draw_moon(p)
  draw_days(p)
  return precipitation(p)
end

-- options: config, state (folder), now (Unix time), image (where to save), battery (percent or nil), assets (folder)
-- Returns nil, or what went wrong when it could only draw a message
function M.render(canvas, options)
  local config = options.config
  local p = {
    canvas = canvas, config = config, conf = config.conf, texts = config.texts(), refresh = config.refresh_minutes(),
    flip = config.conf.ROTATE == "left", state = options.state, now = options.now, battery = options.battery,
    assets = options.assets, screens = config.screens(),
  }
  p.screen, p.position = config.current_screen(options.state)
  p.bar = bar.kind(config, p.screen)
  p.low = p.bar == "bar" and ABOVE_BAR or LOW
  local module = p.screen ~= "weather" and modules.load(p.screen, config.conf.LANGUAGE) or nil
  if module then p.own, p.folder, p.in_language = module.texts, module.folder, module.in_language end
  p.dots = function() draw_dots(p) end
  local function frame()
    draw_footer(p)
    draw_settings_icon(p)
    draw_dots(p)
    if p.bar == "bar" then bar.draw(p) end
  end
  local function page()
    local usable = locate(p)
    local time_known = set_time(p)
    if not time_known or not usable and not (module and module.offline) then return draw_message(p, p.texts.nodata) end
    local line, message = (module and module.draw or draw_weather)(p)
    if message then return draw_message(p, message) end
    draw_bottom_line(p, line)
  end

  frame()
  local ok, problem = true, nil
  if files.read(p.state .. "/noplace") then
    draw_message(p, p.texts.noplace)
  else
    ok, problem = pcall(page)
    if not ok then -- something is missing in the forecast
      canvas.erase()
      frame()
      draw_message(p, p.texts.nodata)
    end
  end
  canvas.save(options.image, p.flip)
  if p.bar == "menu" then bar.save_menu(p) end
  return not ok and problem or nil
end

return M
