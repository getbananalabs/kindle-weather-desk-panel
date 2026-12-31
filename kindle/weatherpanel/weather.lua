-- Downloads the weather and air quality into the state folder.
-- Plain http on purpose: the certificates in old Kindle firmware are out of date.
local files, json = require("files"), require("json")
local M = {}

local GEOCODING = "http://geocoding-api.open-meteo.com/v1/search?count=10&name="
local FORECAST = "http://api.open-meteo.com/v1/forecast?forecast_days=8"
  .. "&current=temperature_2m,apparent_temperature,weather_code,is_day,precipitation,snowfall"
  .. "&hourly=temperature_2m,weather_code,is_day,precipitation,snowfall,precipitation_probability"
  .. "&daily=weather_code,sunrise,sunset&"
local AIR_QUALITY = "http://air-quality-api.open-meteo.com/v1/air-quality?current=european_aqi&"
local THINGSPEAK = "http://api.thingspeak.com/channels/%s/feeds/last.json"
local OLDEST_READING = 3 * 3600 -- a sensor that has been silent for longer is ignored

local function encode(text)
  return (text:gsub("[^%w%-_%.]", function(c) return string.format("%%%02X", c:byte()) end))
end

local function download(url, state)
  local path = state .. "/download"
  os.remove(path)
  os.execute("curl -s -f -L -m 25 -o '" .. path .. "' '" .. url:gsub("'", "%%27") .. "'")
  local text = files.read(path)
  os.remove(path)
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

-- Unix time of a stamp in UTC such as 2027-01-31T08:00:00Z
local function utc(stamp)
  local y, m, d, hour, minute, second = tostring(stamp):match("^(%d+)-(%d+)-(%d+)T(%d+):(%d+):(%d+)Z")
  if not y then return 0 end
  if tonumber(m) <= 2 then y, m = y - 1, m + 12 end
  local days = 365 * y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400)
    + math.floor((153 * (m - 3) + 2) / 5) + d - 719469
  return days * 86400 + hour * 3600 + minute * 60 + second
end

-- Level from 1 to 6: own reading first, then ThingSpeak, then the Open-Meteo model
local function air_quality(conf, state, own, position, now)
  local level = tonumber(own.eaqi)
  if not level and conf.THINGSPEAK_CHANNEL then
    local feed = download(THINGSPEAK:format(encode(conf.THINGSPEAK_CHANNEL)), state)
    level = feed and now - utc(feed.created_at) <= OLDEST_READING and tonumber(feed["field" .. conf.THINGSPEAK_EAQI_FIELD])
  end
  if not level then
    local answer = download(AIR_QUALITY .. position, state)
    local index = answer and answer.current and answer.current.european_aqi
    level = index and math.ceil(index / 20)
  end
  return level and math.max(1, math.min(6, math.floor(level + .5)))
end

-- Returns true when there is a new forecast
function M.fetch(conf, state, now)
  local lat, lon = coordinates(conf, state)
  os.remove(state .. "/noplace")
  if not lat then
    if lon == "unknown" then files.write(state .. "/noplace", conf.LOCATION) end
    return false
  end

  local position = string.format("latitude=%.5f&longitude=%.5f&timezone=auto", lat, lon)
  local forecast, text = download(FORECAST .. position, state)
  if not (forecast and forecast.current and forecast.hourly and forecast.daily) then return false end
  files.write(state .. "/weather.json", text)
  files.write(state .. "/fetched", string.format("%d", now))

  local own = conf.LOCAL_DATA_URL and download(conf.LOCAL_DATA_URL, state) or {}
  if tonumber(own.time) and now - own.time > OLDEST_READING then own = {} end

  local fields = { string.format('"lat":%.5f,"lon":%.5f', lat, lon) }
  local function add(name, format, value)
    if value then fields[#fields + 1] = string.format('"%s":' .. format, name, value) end
  end
  add("air", "%d", air_quality(conf, state, own, position, now))
  add("temperature", "%.2f", tonumber(own.temperature))
  add("feels", "%.2f", tonumber(own.feels_like))
  files.write(state .. "/extra.json", "{" .. table.concat(fields, ",") .. "}")
  return true
end

return M
