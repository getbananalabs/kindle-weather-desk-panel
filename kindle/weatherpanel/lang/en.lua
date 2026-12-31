-- English. Copy this file to add a language, see docs/languages.md
return {
  -- Sunday first
  days = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" },
  date = function(day, month)
    local months = {
      "January", "February", "March", "April", "May", "June",
      "July", "August", "September", "October", "November", "December",
    }
    return months[month] .. " " .. day
  end,
  point = ".", -- decimal point

  -- The first %s is a time
  updated = "Updated %s, next at %s",
  stale = "Offline, last updated %s",

  feels = "Feels like %s",
  daytime = "Today %s, tonight %s", -- shown until 6 PM
  evening = "Tonight %s, tomorrow %s", -- shown from 6 PM

  hours = "Next hours",
  air = "Air quality",
  aqi = { "Good", "Fair", "Moderate", "Poor", "Very poor", "Extreme" },
  noair = "No data",
  sun = "Sun",
  moon = "Moon",
  rises = "Rises %s",
  sets = "Sets %s",
  phases = {
    "New moon", "Waxing crescent", "First quarter", "Waxing gibbous",
    "Full moon", "Waning gibbous", "Last quarter", "Waning crescent",
  },
  day = "day",
  night = "night",
  battery = "Battery %d%%",

  sky = {
    clear = "Clear",
    mostly = "Mostly clear",
    partly = "Partly cloudy",
    cloudy = "Cloudy",
    fog = "Fog",
    drizzle = "Drizzle",
    rain = "Rain",
    snow = "Snow",
    showers = "Showers",
    snowshowers = "Snow showers",
    storm = "Storms",
  },

  -- The sentence at the bottom
  precip = {
    dry = "No rain in the next 24 hours",
    rain = "Rain expected around %s",
    rainmaybe = "Rain possible around %s",
    rainstop = "Rain should stop around %s",
    rainsoon = "Rain should stop soon",
    rainall = "Rain for the next 24 hours",
    snow = "Snow expected around %s",
    snowmaybe = "Snow possible around %s",
    snowstop = "Snow should stop around %s",
    snowsoon = "Snow should stop soon",
    snowall = "Snow for the next 24 hours",
  },

  settings = {
    title = "Settings",
    light = "Brightness",
    auto = "Automatic",
    manual = "Manual",
    every = "Update every",
    times = { "30 min", "1 hour", "3 hours" }, -- 30, 60 and 180 minutes
    language = "Language",
    refresh = "Refresh now",
    exit = "Exit panel",
    info = "Battery %d%%, version %s",
  },

  -- Messages in the middle of the screen: { heading, text }
  nodata = { "Weather could not be loaded", "Check the Wi-Fi connection. The panel will try again soon." },
  noplace = { "Location not found", "Check the location in config.txt." },
}
