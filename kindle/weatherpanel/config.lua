-- Settings from config.txt, with the choices made on the Kindle itself on top of them.
local files = require("files")
local M = {}

local DEFAULTS = {
  LOCATION = "Prague, CZ",
  LANGUAGE = "en",
  WEATHER_SOURCE = "open-meteo",
  UNITS = "metric",
  CLOCK = "24",
  REFRESH_MINUTES = "60",
  POWER = "awake",
  BRIGHTNESS = "auto",
  ROTATE = "right",
  FOOTER = "on",
  THINGSPEAK_EAQI_FIELD = "3",
}
local SHORTEST_REFRESH = 10

function M.load(config_path, settings_path)
  local conf, chosen = {}, {}
  for key, value in pairs(DEFAULTS) do conf[key] = value end
  for line in (files.read(config_path) or ""):gmatch("[^\r\n]+") do
    local key, value = line:match("^%s*([%u_]+)%s*=%s*(.-)%s*$")
    if key and value ~= "" then conf[key] = value end
  end
  for key, value in (files.read(settings_path) or ""):gmatch("([%u_]+)=([^\r\n]+)") do
    chosen[key] = value
    conf[key] = value
  end

  local self = { conf = conf }

  -- Remembers a choice made on the screen
  function self.choose(key, value)
    chosen[key] = value
    conf[key] = value
    local lines = {}
    for k, v in pairs(chosen) do lines[#lines + 1] = k .. "=" .. v .. "\n" end
    table.sort(lines)
    files.write(settings_path, table.concat(lines))
  end

  function self.refresh_minutes()
    return math.max(SHORTEST_REFRESH, math.floor(tonumber(conf.REFRESH_MINUTES) or 60))
  end

  -- LIGHT_OFF_HOURS such as 23:30-06:00 as two times in minutes since midnight, nil when it is empty or wrong
  function self.light_off_minutes()
    local h1, m1, h2, m2 = (conf.LIGHT_OFF_HOURS or ""):match("^(%d%d?):(%d%d)%s*%-%s*(%d%d?):(%d%d)$")
    if not h1 then return nil end
    local from, to = h1 * 60 + m1, h2 * 60 + m2
    if from == to or math.max(from, to) > 1440 or math.max(tonumber(m1), tonumber(m2)) > 59 then return nil end
    return from, to
  end

  -- Texts in the chosen language, English when there is no such language
  function self.texts()
    local ok, texts = pcall(require, "lang." .. conf.LANGUAGE)
    return ok and texts or require("lang.en")
  end

  return self
end

return M
