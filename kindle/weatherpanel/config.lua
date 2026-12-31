-- Settings from config.txt, with the choices made on the Kindle itself on top of them.
local files = require("files")
local M = {}

local DEFAULTS = {
  LOCATION = "Prague, CZ",
  LANGUAGE = "en",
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

  -- Texts in the chosen language, English when there is no such language
  function self.texts()
    local ok, texts = pcall(require, "lang." .. conf.LANGUAGE)
    return ok and texts or require("lang.en")
  end

  return self
end

return M
