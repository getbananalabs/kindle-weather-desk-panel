-- Downloads the weather and air quality into the state folder.
-- Plain http on purpose: the certificates in old Kindle firmware are out of date.
local files, json, unix_time = require("files"), require("json"), require("dates")
local homeassistant, warnings = require("homeassistant"), require("warnings")
local picture = require("picture")
local M = {}

local GEOCODING = "http://geocoding-api.open-meteo.com/v1/search?count=10&name="
local FORECAST = "http://api.open-meteo.com/v1/forecast?forecast_days=8&past_days=1" -- yesterday evening tells whether the ground is wet
  .. "&current=temperature_2m,apparent_temperature,weather_code,is_day,precipitation,snowfall"
  .. "&hourly=temperature_2m,weather_code,is_day,precipitation,snowfall,precipitation_probability"
  .. "&daily=weather_code,sunrise,sunset&"
local AIR_QUALITY = "http://air-quality-api.open-meteo.com/v1/air-quality?current=european_aqi&"
-- For the screen with details, whatever the source of the other weather is
local DETAILS = "http://api.open-meteo.com/v1/forecast?forecast_days=4&hourly=temperature_2m,precipitation,wind_gusts_10m"
  .. ",uv_index,relative_humidity_2m,pressure_msl&"
local POLLEN = "http://air-quality-api.open-meteo.com/v1/air-quality"
  .. "?current=alder_pollen,birch_pollen,grass_pollen,mugwort_pollen,olive_pollen,ragweed_pollen&"
local THINGSPEAK = "http://api.thingspeak.com/channels/%s/feeds/last.json"
local OLDEST_READING = 3 * 3600 -- a sensor that has been silent for longer is ignored

local function encode(text)
  return (text:gsub("[^%w%-_%.]", function(c) return string.format("%%%02X", c:byte()) end))
end

local function download_text(url, state, options)
  local path = state .. "/download"
  os.remove(path)
  os.execute("curl -s -f -L -m 25 " .. (options or "") .. " -o '" .. path .. "' '" .. url:gsub("'", "%%27") .. "'")
  local text = files.read(path)
  os.remove(path)
  return text
end

local function download(url, state)
  local text = download_text(url, state)
  local data = json(text)
  return type(data) == "table" and data or nil, text
end

-- Returns latitude and longitude, or nil and the reason: "offline" or "unknown"
local function coordinates(conf, state)
  if conf.LATITUDE or conf.LONGITUDE then
    local function number(text) return tonumber(((text or ""):gsub(",", "."))) end
    local lat, lon = number(conf.LATITUDE), number(conf.LONGITUDE)
    if lat and lon and math.abs(lat) <= 90 and math.abs(lon) <= 180 then return lat, lon end
    return nil, "unknown"
  end
  local known = json(files.read(state .. "/place.json"))
  if known and known.location == conf.LOCATION then return known.lat, known.lon end

  local name, country = conf.LOCATION:match("^(.-)%s*,%s*(%a%a)$")
  local answer = download(GEOCODING .. encode(name or conf.LOCATION), state)
  if not answer then return nil, "offline" end
  for _, place in ipairs(answer.results or {}) do
    if not country or place.country_code == country:upper() then
      files.write(state .. "/place.json", string.format('{"location":"%s","lat":%.5f,"lon":%.5f}',
        (conf.LOCATION:gsub('["\\]', "\\%0")), place.latitude, place.longitude))
      return place.latitude, place.longitude
    end
  end
  return nil, "unknown"
end

-- Level from 1 to 6: own reading first, then ThingSpeak, then the Open-Meteo model
local function air_quality(conf, state, own, position, now)
  local level = tonumber(own.eaqi)
  if not level and conf.THINGSPEAK_CHANNEL then
    local feed = download(THINGSPEAK:format(encode(conf.THINGSPEAK_CHANNEL)), state)
    level = feed and now - (unix_time(feed.created_at) or 0) <= OLDEST_READING and tonumber(feed["field" .. conf.THINGSPEAK_EAQI_FIELD])
  end
  if not level then
    local answer = download(AIR_QUALITY .. position, state)
    local index = answer and answer.current and answer.current.european_aqi
    level = index and math.ceil(index / 20)
  end
  return level and math.max(1, math.min(6, math.floor(level + .5)))
end

-- Own readings, unless they are too old
local function own_readings(conf, state, now)
  if not conf.LOCAL_DATA_URL then return {}, nil, "LOCAL_DATA_URL is empty" end
  local own, text = download(conf.LOCAL_DATA_URL, state)
  if not own then return {}, nil, "nothing came from LOCAL_DATA_URL" end
  if tonumber(own.time) and now - own.time > OLDEST_READING then return {}, nil, "the data is old" end
  return own, text
end

-- Returns true when there is a new forecast. note = a function that takes a message for the log
function M.fetch(config, state, now, note, assets)
  local conf = config.conf
  local lat, lon = coordinates(conf, state)
  os.remove(state .. "/noplace")
  if not lat then
    if lon == "unknown" then files.write(state .. "/noplace", conf.LOCATION) end
    return false
  end

  local position = string.format("latitude=%.5f&longitude=%.5f&timezone=auto", lat, lon)
  local own, forecast_text, problem = own_readings(conf, state, now)
  if conf.WEATHER_SOURCE ~= "home-assistant" then
    forecast_text = nil
  elseif forecast_text then
    local ok, usable, reason = pcall(homeassistant.convert, own, lat, lon, now, homeassistant.HOURS_TO_START)
    if not (ok and usable) then forecast_text, problem = nil, ok and reason or usable end
  end
  if not forecast_text then
    if conf.WEATHER_SOURCE == "home-assistant" then note("Open-Meteo instead of Home Assistant: " .. tostring(problem)) end
    local forecast, text = download(FORECAST .. position, state)
    if not (forecast and forecast.current and forecast.hourly and forecast.daily) then return false end
    forecast_text = text
  end
  files.write(state .. "/weather.json", forecast_text)
  files.write(state .. "/fetched", string.format("%d", now))

  local function celsius(value)
    value = tonumber(value)
    return value and own.temperature_unit == "°F" and (value - 32) * 5 / 9 or value
  end

  local fields = { string.format('"lat":%.5f,"lon":%.5f', lat, lon) }
  local function add(name, format, value)
    if value then fields[#fields + 1] = string.format('"%s":' .. format, name, value) end
  end
  add("air", "%d", air_quality(conf, state, own, position, now))
  add("temperature", "%.2f", celsius(own.temperature))
  add("feels", "%.2f", celsius(own.feels_like))
  files.write(state .. "/extra.json", "{" .. table.concat(fields, ",") .. "}")

  if config.has_screen("details") then
    local details, text = download(DETAILS .. position, state)
    if details and details.hourly then
      files.write(state .. "/details.json", text)
      files.write(state .. "/details_fetched", string.format("%d", now))
      local pollen, pollen_text = download(POLLEN .. position, state)
      if pollen and pollen.current then files.write(state .. "/pollen.json", pollen_text)
      else os.remove(state .. "/pollen.json") end
    end
  end
  -- These servers only speak https. The certificates in the Kindle are old, so the panel brings its own
  local function secure(url) return download_text(url, state, "--cacert '" .. assets .. "/certificates.txt'") end
  warnings.fetch(conf, state, secure, note)
  if config.has_screen("picture") then
    local forecast = json(forecast_text)
    local offset = tonumber(forecast.utc_offset_seconds or forecast.utc_offset) or 0
    picture.fetch(state, os.date("!%m%d", now + offset), secure, note)
  end
  return true
end

return M
