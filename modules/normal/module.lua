-- The screen "Compared with average": the last two weeks and the next six days next to the usual range of 1991–2020.
-- The past comes from the ERA5 archive of Open-Meteo once, about 300 kB, and only averages and records are kept.
local files, json, format, astro = require("files"), require("json"), require("format"), require("astro")
local M = { offline = true }

local DAYS = "http://api.open-meteo.com/v1/forecast?daily=temperature_2m_max,temperature_2m_min&past_days=14&forecast_days=7&"
local ARCHIVE = "http://archive-api.open-meteo.com/v1/archive?daily=temperature_2m_max,temperature_2m_min"
  .. "&start_date=1991-01-01&end_date=%d-12-31&"
local LAST_NORMAL = 2020
local AROUND = 10 -- the average of a day counts also days around it
local LEFT, RIGHT = 60, 1388
local BEFORE, COUNT = 14, 21
local FULL_DAYS = { 0, 31, 60, 91, 121, 152, 182, 213, 244, 274, 305, 335 } -- days before each month in a leap year
local LINE = "%d %.2f %.2f %.1f %d %.1f %d\n" -- day of the year, average high and low, highest and its year, lowest and its year

local function index(date) return FULL_DAYS[tonumber(date:sub(6, 7))] + tonumber(date:sub(9, 10)) end

-- From all days of the past to one line for every day of the year
local function digest(daily)
  local days = {}
  for i = 1, 366 do days[i] = { high = 0, low = 0, n = 0 } end
  for i, date in ipairs(daily.time) do
    local day, year = days[index(date)], tonumber(date:sub(1, 4))
    local high, low = daily.temperature_2m_max[i], daily.temperature_2m_min[i]
    if high and low then
      if year <= LAST_NORMAL then day.high, day.low, day.n = day.high + high, day.low + low, day.n + 1 end
      if not day.top or high > day.top then day.top, day.top_year = high, year end
      if not day.bottom or low < day.bottom then day.bottom, day.bottom_year = low, year end
    end
  end
  for _, day in ipairs(days) do if not day.top then return nil end end
  local lines = {}
  for i, day in ipairs(days) do
    local high, low, n = 0, 0, 0
    for k = i - AROUND, i + AROUND do
      local near = days[(k - 1) % 366 + 1]
      high, low, n = high + near.high, low + near.low, n + near.n
    end
    lines[i] = LINE:format(i, high / n, low / n, day.top, day.top_year, day.bottom, day.bottom_year)
  end
  return table.concat(lines)
end

-- What was kept: a line for every day of the year, and the place it belongs to
local function read_normals(state)
  local text = files.read(state .. "/normals.txt") or ""
  local lat, lon, year = text:match("^(%S+) (%S+) (%d+)\n")
  local days = { year = tonumber(year) }
  for line in text:gmatch("[^\n]+") do
    local n = {}
    for number in line:gmatch("%S+") do n[#n + 1] = tonumber(number) end
    if #n == 7 then days[n[1]] = { high = n[2], low = n[3], top = n[4], top_year = n[5], bottom = n[6], bottom_year = n[7] } end
  end
  if year and #days == 366 then return days, tonumber(lat), tonumber(lon) end
end

function M.fetch(context)
  local days, text = context.download(DAYS .. context.position)
  if days and days.daily then files.write(context.state .. "/normal_days.json", text) end
  -- The archive is a few days behind, so a year counts from January 11
  local year = tonumber(os.date("!%Y", context.now - 10 * 86400)) - 1
  local key = string.format("%.2f %.2f %d\n", context.lat, context.lon, year)
  local kept, lat, lon = read_normals(context.state)
  if kept and string.format("%.2f %.2f %d\n", lat, lon, kept.year) == key then return end
  local wait = tonumber(files.read(context.state .. "/normals_wait") or "")
  if wait and context.now < wait then return end
  local past = context.download(ARCHIVE:format(year) .. context.position)
  local lines = past and past.daily and #past.daily.time > 10000 and digest(past.daily)
  if not lines then
    files.write(context.state .. "/normals_wait", string.format("%d", context.now + 3 * 3600)) -- it is large
    return context.note("no usual temperatures: the archive did not come")
  end
  context.keep("normals.txt", key .. lines)
end

-- Length of the day in minutes, and how much it has changed since the last solstice
local function daylight(p)
  local function minutes(time)
    local rise, set = astro.suntimes(time, p.extra.lat, p.extra.lon)
    return (set - rise) / 60
  end
  local noon = p.midnight - 43200
  local today, before = minutes(noon), minutes(noon - 86400)
  local growing = today > before
  local extreme = before
  for day = 2, 200 do
    local length = minutes(noon - day * 86400)
    if growing and length > extreme or not growing and length < extreme then break end
    extreme = length
  end
  return today, today - extreme
end

-- A short date: 24. 12. or 12/24
local function short(p, date)
  local month, day = tonumber(date:sub(6, 7)), tonumber(date:sub(9, 10))
  if p.conf.LANGUAGE == "en" then return string.format("%d/%d", month, day) end
  return string.format("%d. %d.", day, month)
end

function M.draw(p)
  local canvas, texts = p.canvas, p.own
  local normals, lat, lon = read_normals(p.state)
  local data = json(files.read(p.state .. "/normal_days.json"))
  local daily = data and data.daily
  local first
  for i, date in ipairs(daily and daily.time or {}) do if date == p.stamp:sub(1, 10) then first = i - BEFORE end end
  if normals and p.extra.lat and math.max(math.abs(lat - p.extra.lat), math.abs(lon - p.extra.lon)) > .02 then normals = nil end -- it has moved
  if not normals or not first or not p.extra.lat then return nil, texts.missing end

  local days, lowest, highest = {}, math.huge, -math.huge
  for i = 1, COUNT do
    local date = daily.time[first + i - 1]
    local high, low = daily.temperature_2m_max[first + i - 1], daily.temperature_2m_min[first + i - 1]
    if date then
      local usual = normals[index(date)]
      days[i] = { date = date, high = high, low = low, usual = usual }
      lowest, highest = math.min(lowest, usual.low, low or 99), math.max(highest, usual.high, high or -99)
    end
  end
  local today = days[BEFORE + 1]
  if not (today and today.high and today.low) then return nil, texts.missing end

  -- from the numbers on the screen, so that they agree with the title
  local function shown(degrees) return tonumber((format.degrees(p, degrees):gsub("−", "-"):match("-?%d+"))) end
  local difference = shown(today.high) - shown(today.usual.high)
  local amount = string.format("%d", math.abs(difference))
  local title = difference == 0 and texts.usual or (difference > 0 and texts.warmer or texts.colder):format(amount .. "°")
  canvas.text("title", LEFT, 87, title)
  canvas.text("label", LEFT, 127, texts.subtitle:format(format.degrees(p, today.high), format.degrees(p, today.usual.high)))

  local top, bottom, labels, facts = 268, 640, 712, 776
  if p.bar then bottom, labels, facts = 580, 650, 700 end
  local function y_of(t) return math.floor(bottom - (t - lowest) / (highest - lowest) * (bottom - top) + .5) end
  local width = (RIGHT - LEFT) / COUNT
  for i = 1, COUNT do
    local day = days[i]
    if day then
      local x, next_x = math.floor(LEFT + (i - 1) * width + .5), math.floor(LEFT + i * width + .5)
      local now, labeled = i == BEFORE + 1, i % 3 == 0
      canvas.rect(x, y_of(day.usual.high), next_x - x, y_of(day.usual.low) - y_of(day.usual.high), 221)
      if day.high and day.low then
        local y = y_of(day.high)
        canvas.clear(x + 18, y, 28, math.max(6, y_of(day.low) - y))
        canvas.rect(x + 18, y, 28, math.max(6, y_of(day.low) - y), i > BEFORE + 1 and 119 or 0)
        if now or labeled then canvas.text("hour", x + width / 2, y - 14, format.degrees(p, day.high), "center") end
      end
      if now then canvas.text("hour", x + width / 2, labels, texts.today, "center")
      elseif labeled then
        local text = short(p, day.date)
        canvas.text("label", math.min(x + width / 2, RIGHT - canvas.width("label", text) / 2), labels, text, "center")
      end
    end
  end
  local x = LEFT
  for _, entry in ipairs({ { 0, texts.real }, { 119, texts.forecast }, { 221, texts.range } }) do
    canvas.rect(x, 184, 28, 20, entry[1])
    x = math.floor(x + 42 + canvas.text("label", x + 42, 204, entry[2]) + 56)
  end

  local length, change = daylight(p)
  length, change = math.floor(length + .5), math.floor(change + .5)
  local usual, moved = today.usual, math.abs(change)
  moved = (change > 0 and "+" or "−") .. (moved < 60 and moved .. " min" or texts.hours:format(math.floor(moved / 60), moved % 60))
  local columns = {
    { texts.usually, format.degrees(p, usual.high) .. " / " .. format.degrees(p, usual.low), texts.day_night },
    { texts.hottest, format.degrees(p, usual.top), texts.since:format(usual.top_year) },
    { texts.coldest, format.degrees(p, usual.bottom), texts.since:format(usual.bottom_year) },
    { texts.length, texts.hours:format(math.floor(length / 60), length % 60),
      change ~= 0 and texts.solstice:format(moved) or "" },
  }
  canvas.rect(LEFT, facts, RIGHT - LEFT, 3)
  local room, sum = RIGHT - LEFT, 0
  for _, column in ipairs(columns) do
    column.width = math.max(canvas.width("label", column[1]), canvas.width("value", column[2]), canvas.width("label", column[3]))
    sum = sum + column.width
  end
  x = LEFT
  for _, column in ipairs(columns) do
    canvas.text("label", x, facts + 52, column[1])
    canvas.text("value", x, facts + 102, column[2])
    canvas.text("label", x, facts + 142, column[3])
    x = x + column.width + (room - sum) / (#columns - 1)
  end
  return texts.source
end

return M
