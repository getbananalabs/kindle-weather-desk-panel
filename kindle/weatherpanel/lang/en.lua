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

  warning = { -- an official weather warning
    kinds = {
      wind = "Strong wind", snow = "Snow and ice", storm = "Storms", fog = "Dense fog", heat = "Extreme heat",
      frost = "Severe frost", coast = "High waves", fire = "Wildfires", avalanche = "Avalanches",
      rain = "Heavy rain", flood = "Flooding", other = "Warning",
    },
    levels = { nil, "high risk", "extreme risk" }, -- from yellow to red
    today = "today",
    tomorrow = "tomorrow",
    same_day = "%s %s–%s", -- day, from, to
    two_days = "%s %s – %s %s",
    starts = "%s from %s",
    starts_today = "from %s",
    until_time = "until %s", -- it has already begun
    until_day = "until %s %s",
    more = "%d more",
  },

  details = {
    title = "Weather details",
    subtitle = "Next 36 hours",
    temperature = "Temperature",
    rain = "Precipitation: %s",
    wind = "Wind gusts in %s, black from %d",
    uv = "UV index today",
    uv_tomorrow = "UV index tomorrow",
    uv_levels = { "low", "moderate", "high", "very high", "extreme" },
    humidity = "Humidity",
    percent = "%d%%",
    pressure = "Pressure",
    trend = { "falling", "steady", "rising" },
    pollen = "Pollen",
    no_pollen = "none",
    pollen_levels = { "low", "medium", "high" },
    plants = { alder = "alder", birch = "birch", grass = "grass", mugwort = "mugwort", olive = "olive", ragweed = "ragweed" },
  },

  history = {
    title = function(date) return date, "in history" end, -- bold part, light part
    subtitle = "What happened on this day",
    source = "Based on Wikipedia, CC BY-SA 4.0",
    file = "en", -- assets/history-en.txt
  },

  morning = { -- the evening and night line on the main screen: temperature, weather
    tomorrow = "Tomorrow morning %s, %s",
    today = "This morning %s, %s",
    ice = "icy roads",
    cover = "frost on cars",
    both = "ice, frost on cars",
  },

  picture = { file = "pictures-en.txt" }, -- in the folder assets

  night_sky = {
    title = "Tonight's sky",
    at = function(side, time, later) return "Looking " .. side .. (later and " tonight at " or " at ") .. time end,
    directions = { "north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest" },
    letters = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" },
    clouds = { "clear", "partly cloudy", "cloudy" },
    planets = "Planets tonight",
    planet = { mercury = "Mercury", venus = "Venus", mars = "Mars", jupiter = "Jupiter", saturn = "Saturn" },
    none = "None can be seen tonight",
    all_night = "all night",
    from = "from %s",
    till = "until %s",
    between = "%s–%s",
    next = "Coming up",
    with_year = "%s, %s",
    full = "Full moon",
    eclipse = { annular = "Annular solar eclipse", sun = "Total solar eclipse", moon = "Total lunar eclipse" },
    partial = { sun = "Partial solar eclipse", moon = "Partial lunar eclipse" },
    meteors = "%s meteor shower",
    showers = {
      quadrantids = "Quadrantid", lyrids = "Lyrid", aquariids = "Eta Aquariid", perseids = "Perseid",
      orionids = "Orionid", leonids = "Leonid", geminids = "Geminid", ursids = "Ursid",
    },
    figures = {
      orion = "Orion", bear = "Big Dipper", little_bear = "Little Dipper", cassiopeia = "Cassiopeia", leo = "Leo",
      gemini = "Gemini", taurus = "Taurus", auriga = "Auriga", great_dog = "Canis Major", bootes = "Boötes", virgo = "Virgo",
      scorpius = "Scorpius", sagittarius = "Sagittarius", lyra = "Lyra", cygnus = "Cygnus", aquila = "Aquila",
      pegasus = "Pegasus", andromeda = "Andromeda", perseus = "Perseus", aries = "Aries", hercules = "Hercules",
      corona = "Corona Borealis", corvus = "Corvus", cross = "Southern Cross", centaurus = "Centaurus",
    },
  },

  settings = {
    title = "Settings",
    light = "Brightness",
    auto = "Automatic",
    manual = "Manual",
    every = "Update every",
    times = { "30 min", "1 hour", "3 hours" }, -- 30, 60 and 180 minutes
    screens = "Screens",
    choose = "Choose what to show",
    names = { weather = "Weather", details = "Weather details", history = "This day in history", sky = "Tonight's sky", picture = "Picture of the day" },
    morning = "Morning outlook",
    warnings = "Weather warnings",
    in_config = "Area in config.txt",
    on = "On",
    off = "Off",
    back = "Back to settings",
    swipe = "Swipe sideways to go to another screen",
    language = "Language",
    refresh = "Refresh now",
    exit = "Exit panel",
    info = "Battery %d%%, version %s",
  },

  -- Messages in the middle of the screen: { heading, text }
  nodata = { "Weather could not be loaded", "Check the Wi-Fi connection. The panel will try again soon." },
  nodetails = { "No weather details yet", "Tap the screen to download them." },
  nopicture = { "Today's picture is not here yet", "It will come with the next update." },
  noplace = { "Location not found", "Check the location in config.txt." },
}
