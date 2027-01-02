return {
  en = {
    name = "Tonight's sky", tab = "Sky", -- in the settings, on the button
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

  cs = {
    name = "Dnešní obloha", tab = "Obloha", -- in the settings, on the button
    title = "Dnešní obloha",
    at = function(side, time, later)
      local hour = tonumber(time:match("^%d+"))
      local ve = hour == 3 or hour == 4 or hour >= 12 and hour <= 14 or hour >= 20
      return "Pohled na " .. side .. (later and " dnes " or " ") .. (ve and "ve " or "v ") .. time
    end,
    directions = { "sever", "severovýchod", "východ", "jihovýchod", "jih", "jihozápad", "západ", "severozápad" },
    letters = { "S", "SV", "V", "JV", "J", "JZ", "Z", "SZ" },
    clouds = { "jasno", "polojasno", "zataženo" },
    planets = "Planety této noci",
    planet = { mercury = "Merkur", venus = "Venuše", mars = "Mars", jupiter = "Jupiter", saturn = "Saturn" },
    none = "Tuto noc nebude vidět žádná",
    all_night = "celou noc",
    from = "od %s",
    till = "do %s",
    between = "%s–%s",
    next = "Co přijde",
    with_year = "%s %s",
    full = "Úplněk",
    eclipse = { annular = "Prstencové zatmění Slunce", sun = "Úplné zatmění Slunce", moon = "Úplné zatmění Měsíce" },
    partial = { sun = "Částečné zatmění Slunce", moon = "Částečné zatmění Měsíce" },
    meteors = "Meteory %s",
    showers = {
      quadrantids = "Kvadrantidy", lyrids = "Lyridy", aquariids = "Éta Aquaridy", perseids = "Perseidy",
      orionids = "Orionidy", leonids = "Leonidy", geminids = "Geminidy", ursids = "Ursidy",
    },
    figures = {
      orion = "Orion", bear = "Velký vůz", little_bear = "Malý vůz", cassiopeia = "Kasiopeja", leo = "Lev",
      gemini = "Blíženci", taurus = "Býk", auriga = "Vozka", great_dog = "Velký pes", bootes = "Pastýř", virgo = "Panna",
      scorpius = "Štír", sagittarius = "Střelec", lyra = "Lyra", cygnus = "Labuť", aquila = "Orel", pegasus = "Pegas",
      andromeda = "Andromeda", perseus = "Perseus", aries = "Beran", hercules = "Herkules", corona = "Koruna",
      corvus = "Havran", cross = "Jižní kříž", centaurus = "Kentaur",
    },
  },
}
