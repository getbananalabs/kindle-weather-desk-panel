-- The screen with the sky: the stars, the moon and the planets above the horizon, the planets of this night
-- and what comes next. Everything is calculated, so it needs no connection.
local format, planets, shapes, astro = require("format"), require("planets"), require("shapes"), require("astro")
local M = { offline = true }

local LEFT, RIGHT, MIDDLE = 60, 1388, 640
local TOP, BOTTOM, HORIZON = 150, 670, 622 -- the black box and the horizon in it
local HIGHER = 66 -- when the bar with buttons is below
local CENTER = (LEFT + RIGHT) / 2
local WIDE = 80 -- degrees from the middle to the sides
local SCALE = (RIGHT - LEFT) / 2 / (2 * math.tan(math.rad(WIDE / 2)))
local DARK, TWILIGHT = -8, -5 -- altitude of the sun when stars, and when bright planets can be seen
local LOWEST = 6 -- a planet lower than this is behind trees and houses
local SIZES = { venus = 11, jupiter = 10, mars = 7, saturn = 7, mercury = 6 }
-- Longitude of the sun at the maximum, from the equinox of 2000
local SHOWERS = {
  { "quadrantids", 283.15 }, { "lyrids", 32.3 }, { "aquariids", 45.5 }, { "perseids", 140 }, { "orionids", 208 },
  { "leonids", 235.3 }, { "geminids", 262.2 }, { "ursids", 270.7 },
}
local STEP = 600
local STILL = 43200 -- an event stays in the list for half a day
local EVENING = 21 * 3600

-- Where a point of the sky is in the box, nil when it is outside. Stereographic, so figures keep their shape
local function projection(direction)
  return function(azimuth, altitude, room) -- room = keep what is too high at the top edge, this far from it
    if altitude < 0 then return nil end
    local a, h = math.rad(azimuth - direction), math.rad(altitude)
    local k = 2 * SCALE / (1 + math.cos(h) * math.cos(a))
    if math.cos(a) < 0 then return nil end
    local x, y = CENTER + k * math.cos(h) * math.sin(a), HORIZON - k * math.sin(h)
    if room then y = math.max(y, TOP + 14 + room) end
    if x < LEFT + 14 or x > RIGHT - 14 or y < TOP + 14 then return nil end
    return x, y
  end
end

-- The moment to draw: now when it is dark. Before that, nine in the evening or the first darkness after it
local function moment(now, offset, sun)
  if sun(now) < DARK then return now end
  local evening = now - (now + offset) % 86400 + EVENING
  if evening > now then now = evening end
  local darkest, lowest = now, 90
  for time = now, now + 86400, 300 do
    local altitude = sun(time)
    if altitude < DARK then return time end
    if altitude < lowest then darkest, lowest = time, altitude end
  end
  return darkest -- a light night of the far north
end

-- The names of planets that can be seen in the night around a time, with their first and last moment
local function night(time, sun, p)
  time = time - time % STEP
  local from, to = time, time
  local now = p.now - p.now % STEP
  while sun(from - STEP) < TWILIGHT and time - from < 86400 do from = from - STEP end
  while sun(to + STEP) < TWILIGHT and to - time < 86400 do to = to + STEP end
  local list = {}
  for _, name in ipairs(planets.PLANETS) do
    local first, last, start -- the longest time without a break, which matters in a polar night
    for t = math.max(from, now), to, STEP do
      local _, altitude = planets.where(name, t, p.lat, p.lon)
      if altitude <= LOWEST then start = nil
      else
        start = start or t
        if not first or t - start > last - first then first, last = start, t end
      end
    end
    if last and last - first >= 2 * STEP then
      list[#list + 1] = { name = name, from = first > math.max(from, now) and first or nil, to = last < to and last or nil }
    end
  end
  return list
end

local function read_stars(path)
  local stars, figures = {}, {}
  for line in io.lines(path) do
    local kind, rest = line:match("^(%a) (.+)$")
    if kind == "s" then
      local ra, dec, magnitude = rest:match("^(%S+) (%S+) (%S+)$")
      stars[#stars + 1] = { ra = tonumber(ra), dec = tonumber(dec), magnitude = tonumber(magnitude) }
    elseif kind == "f" then
      local name, numbers = rest:match("^(%S+) (.+)$")
      local path_of = { name = name }
      for n in numbers:gmatch("%d+") do path_of[#path_of + 1] = stars[tonumber(n)] end
      figures[#figures + 1] = path_of
    end
  end
  return stars, figures
end

local function draw_map(p, texts, time)
  local canvas = p.canvas
  -- Look where most of the planets and the moon are
  local bodies = {}
  for _, name in ipairs({ "moon", "venus", "jupiter", "mars", "saturn", "mercury" }) do
    local azimuth, altitude = planets.where(name, time, p.lat, p.lon)
    if altitude > 2 then bodies[#bodies + 1] = { name = name, azimuth = azimuth, altitude = altitude } end
  end
  local stars, figures = read_stars(p.folder .. "/stars.txt")
  for _, star in ipairs(stars) do star.azimuth, star.altitude = planets.star(star.ra, star.dec, time, p.lat, p.lon) end
  local ahead = p.lat >= 0 and 180 or 0
  local direction, best = ahead, -1
  for _, turn in ipairs({ 0, 45, -45, 90, -90 }) do
    local place, count = projection(ahead + turn), 0
    for _, body in ipairs(bodies) do if place(body.azimuth, body.altitude, 30) then count = count + 2 end end
    for _, star in ipairs(stars) do -- then where the bright stars are
      if star.magnitude < 2 and place(star.azimuth, star.altitude) then count = count + .3 end
    end
    if count > best then direction, best = (ahead + turn) % 360, count end
  end
  local place = projection(direction)

  local taken = {} -- boxes of names
  local function free(x, y, w, h)
    if x < LEFT + 12 or x + w > RIGHT - 12 or y < TOP + 8 or y + h > HORIZON - 4 then return false end
    for _, b in ipairs(taken) do
      if x < b[1] + b[3] and b[1] < x + w and y < b[2] + b[4] and b[2] < y + h then return false end
    end
    return true
  end
  local function take(x, y, w, h) taken[#taken + 1] = { x, y, w, h } end

  local function name_body(text, x, y, radius)
    local w = canvas.width("hour", text)
    for _, spot in ipairs({ { x + radius + 10, y + 12 }, { x - radius - 10 - w, y + 12 }, { x - w / 2, y + radius + 38 }, { x - w / 2, y - radius - 16 } }) do
      if free(spot[1] - 4, spot[2] - 30, w + 8, 40) then
        canvas.text("hour", spot[1], spot[2], text)
        return take(spot[1] - 4, spot[2] - 30, w + 8, 40)
      end
    end
  end

  -- The moon and the planets first, so that nothing is written over them
  for _, body in ipairs(bodies) do
    body.radius = body.name == "moon" and 30 or SIZES[body.name]
    local x, y = place(body.azimuth, body.altitude, body.radius)
    if x then
      body.x, body.y = x, y
      take(x - body.radius - 4, y - body.radius - 4, 2 * body.radius + 8, 2 * body.radius + 8)
    end
  end
  for _, body in ipairs(bodies) do
    if body.x then
      if body.name == "moon" then
        shapes.moon(canvas, math.floor(body.x - 30), math.floor(body.y - 30), 60, p.lat < 0 and 1 - astro.phase(time) or astro.phase(time), shapes.ON_SKY)
        name_body(p.texts.moon, body.x, body.y, 30)
      else
        canvas.disc(body.x, body.y, body.radius)
        name_body(texts.planet[body.name], body.x, body.y, body.radius)
      end
    end
  end

  for _, star in ipairs(stars) do
    star.x, star.y = place(star.azimuth, star.altitude)
    if star.x and free(star.x, star.y, 1, 1) then
      canvas.disc(star.x, star.y, math.max(1.6, 6.4 - 1.25 * star.magnitude))
    end
  end
  local whole = {} -- name > where its stars are
  for _, figure in ipairs(figures) do
    local middle = whole[figure.name] or { name = figure.name, x = 0, y = 0, n = 0, top = HORIZON, bottom = 0, left = RIGHT, right = LEFT }
    for i, star in ipairs(figure) do
      if star.x then
        middle.x, middle.y, middle.n = middle.x + star.x, middle.y + star.y, middle.n + 1
        middle.top, middle.bottom = math.min(middle.top, star.y), math.max(middle.bottom, star.y)
        middle.left, middle.right = math.min(middle.left, star.x), math.max(middle.right, star.x)
        local before = figure[i - 1]
        if before and before.x then canvas.line(before.x, before.y, star.x, star.y, 1.8, 120) end
      else middle.hidden = true end
    end
    if not whole[figure.name] then whole[#whole + 1] = middle end
    whole[figure.name] = middle
  end
  for _, star in ipairs(stars) do if star.x then take(star.x - 5, star.y - 5, 10, 10) end end
  for _, middle in ipairs(whole) do
    local text = texts.figures[middle.name]
    if text and middle.n > 1 and not middle.hidden then
      local w = canvas.width("label", text)
      local cx, cy = middle.x / middle.n - w / 2, middle.y / middle.n + 10
      for _, spot in ipairs({
        { cx, middle.bottom + 36 }, { cx, middle.top - 14 }, { middle.right + 14, cy }, { middle.left - 14 - w, cy },
        { middle.left - w, middle.bottom + 36 }, { middle.right, middle.bottom + 36 },
      }) do
        local x, baseline = spot[1], spot[2]
        if free(x - 4, baseline - 26, w + 8, 34) then
          canvas.text("label", x, math.floor(baseline), text)
          take(x - 4, baseline - 26, w + 8, 34)
          break
        end
      end
    end
  end

  canvas.rect(LEFT, HORIZON, RIGHT - LEFT, 2)
  for i, letter in ipairs(texts.letters) do
    local a = ((i - 1) * 45 - direction + 180) % 360 - 180
    if math.abs(a) < WIDE - 3 then
      canvas.text("hour", CENTER + 2 * SCALE * math.tan(math.rad(a / 2)), BOTTOM - 13, letter, "center")
    end
  end
  canvas.invert(LEFT, TOP, RIGHT - LEFT, BOTTOM - TOP, 16)
  return direction
end

-- "clear", "partly cloudy" or "cloudy" from the forecast for that hour
local function clouds(p, texts, time)
  local stamp = format.local_stamp(p, time + 1800):sub(1, 13)
  for i, hour in ipairs(p.hourly and p.hourly.time or {}) do
    local code = p.hourly.weather_code[i]
    if hour:sub(1, 13) == stamp and code then return texts.clouds[code <= 1 and 1 or code == 2 and 2 or 3] end
  end
end

local function next_shower(now)
  local best, name
  for _, shower in ipairs(SHOWERS) do
    local ahead = (shower[2] - planets.longitude_2000("sun", now)) % 360
    local time = now + ahead / 360 * 365.2422 * 86400
    for _ = 1, 4 do -- the sun does not move evenly
      time = time + ((shower[2] - planets.longitude_2000("sun", time) + 180) % 360 - 180) * 365.2422 / 360 * 86400
    end
    if time > now and (not best or time < best) then best, name = time, shower[1] end
  end
  return best, name
end

function M.draw(p)
  local up = p.bar and HIGHER or 0
  BOTTOM, HORIZON = 670 - up, 622 - up
  local canvas, texts, extra = p.canvas, p.own, p.extra or {}
  if not extra.lat then return nil, p.texts.nodata end
  p.lat, p.lon = extra.lat, extra.lon
  local function sun(time)
    local _, altitude = planets.where("sun", time, p.lat, p.lon)
    return altitude
  end

  local time = moment(p.now, p.offset, sun)
  canvas.text("title", LEFT, 87, texts.title)
  local direction = draw_map(p, texts, time)
  local side = texts.directions[math.floor(direction / 45 + .5) % 8 + 1]
  local line = texts.at(side, format.clock_at(p, time), time ~= p.now)
  local cover = clouds(p, texts, time)
  canvas.text("label", LEFT, 127, cover and line .. ", " .. cover or line)

  local y = BOTTOM + 60
  canvas.text("label", LEFT, y, texts.planets)
  local list = night(time, sun, p)
  if #list == 0 then canvas.text("body", LEFT, y + 52, texts.none) end
  for i, planet in ipairs(list) do
    local baseline = y + 10 + i * 44
    local when = planet.from and planet.to and texts.between:format(format.clock_at(p, planet.from), format.clock_at(p, planet.to))
      or planet.from and texts.from:format(format.clock_at(p, planet.from))
      or planet.to and texts.till:format(format.clock_at(p, planet.to)) or texts.all_night
    canvas.text("value2", LEFT, baseline, texts.planet[planet.name])
    canvas.text("body", LEFT + 190, baseline, when)
  end

  canvas.text("label", MIDDLE, y, texts.next)
  local events = { { texts.full, planets.next_phase(p.now - STILL, 180) } }
  local peak, shower = next_shower(p.now - STILL)
  events[#events + 1] = { texts.meteors:format(texts.showers[shower]), peak }
  local kind, when, covered = planets.next_eclipse(p.now, p.lat, p.lon, 30)
  if kind then events[#events + 1] = { (covered < 1 and kind ~= "annular" and texts.partial or texts.eclipse)[kind], when } end
  table.sort(events, function(a, b) return a[2] < b[2] end)
  for i, event in ipairs(events) do
    local stamp = format.local_stamp(p, event[2])
    local date = format.date(p, stamp)
    if stamp:sub(1, 4) ~= p.stamp:sub(1, 4) then date = texts.with_year:format(date, stamp:sub(1, 4)) end
    local wide = canvas.width("value2", event[1]) + canvas.width("body", date) > RIGHT - MIDDLE - 20
    canvas.text(wide and "hour" or "value2", MIDDLE, y + 10 + i * 44, event[1])
    canvas.text(wide and "label" or "body", RIGHT, y + 10 + i * 44, date, "right")
  end
  return nil
end

return M
