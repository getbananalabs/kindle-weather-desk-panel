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
  SHOW_WARNINGS = "on",
  SHOW_MORNING = "on",
  THINGSPEAK_EAQI_FIELD = "3",
}
local SHORTEST_REFRESH = 10
M.SCREENS = { "weather", "details", "sky", "picture", "history" } -- all there are, in the order of the settings window

local function complete(texts, english)
  for key, text in pairs(english) do
    if texts[key] == nil then texts[key] = text
    elseif type(text) == "table" and type(texts[key]) == "table" then complete(texts[key], text) end
  end
  return texts
end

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

  -- Details and pictures come from the internet, so with Home Assistant they have to be chosen
  conf.SCREENS = conf.SCREENS or (conf.WEATHER_SOURCE == "home-assistant" and "weather, sky, history" or "weather, details, sky, picture, history")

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

  -- The chosen screens in the order of SCREENS, the weather when there is none
  function self.screens()
    local list, known = {}, {}
    for _, name in ipairs(M.SCREENS) do known[name] = true end
    for name in conf.SCREENS:lower():gmatch("%a+") do
      if known[name] then list[#list + 1], known[name] = name, nil end
    end
    return #list > 0 and list or { "weather" }
  end

  function self.has_screen(name)
    for _, screen in ipairs(self.screens()) do
      if screen == name then return true end
    end
    return false
  end

  -- Adds or removes a screen. The last one stays
  function self.toggle_screen(name)
    local list, found = {}, false
    for _, screen in ipairs(self.screens()) do
      if screen == name then found = true else list[#list + 1] = screen end
    end
    if not found then
      list = {}
      for _, screen in ipairs(M.SCREENS) do
        if screen == name or self.has_screen(screen) then list[#list + 1] = screen end
      end
    end
    if #list > 0 then self.choose("SCREENS", table.concat(list, ", ")) end
  end

  -- The screen to draw and its position among the chosen ones
  function self.current_screen(state)
    local screens, current = self.screens(), (files.read(state .. "/screen") or ""):match("%a+")
    for i, name in ipairs(screens) do
      if name == current then return name, i end
    end
    return screens[1], 1
  end

  function self.turn(state, step)
    local screens, _, position = self.screens(), self.current_screen(state)
    if #screens < 2 then return false end
    files.write(state .. "/screen", screens[(position - 1 + step) % #screens + 1])
    return true
  end

  -- LIGHT_OFF_HOURS such as 23:30-06:00 as two times in minutes since midnight, nil when it is empty or wrong
  function self.light_off_minutes()
    local h1, m1, h2, m2 = (conf.LIGHT_OFF_HOURS or ""):match("^(%d%d?):(%d%d)%s*%-%s*(%d%d?):(%d%d)$")
    if not h1 then return nil end
    local from, to = h1 * 60 + m1, h2 * 60 + m2
    if from == to or math.max(from, to) > 1440 or math.max(tonumber(m1), tonumber(m2)) > 59 then return nil end
    return from, to
  end

  -- Texts in the chosen language, English when there is no such language or the text is missing in it
  function self.texts()
    local english = require("lang.en")
    local ok, texts = pcall(require, "lang." .. conf.LANGUAGE)
    return ok and type(texts) == "table" and complete(texts, english) or english
  end

  return self
end

return M
