-- Czech
return {
  -- Sunday first
  days = { "Neděle", "Pondělí", "Úterý", "Středa", "Čtvrtek", "Pátek", "Sobota" },
  date = function(day, month)
    local months = {
      "ledna", "února", "března", "dubna", "května", "června",
      "července", "srpna", "září", "října", "listopadu", "prosince",
    }
    return day .. ". " .. months[month]
  end,

  -- Name days, only for languages that have them
  names = require("lang.names_cs"),
  nameday = "Svátek: %s, zítra %s",

  point = ",", -- decimal point

  -- The first %s is a time
  updated = "Aktualizováno %s, příště %s",
  stale = "Bez připojení, údaje z %s",

  feels = "Pocitově %s",
  daytime = "Přes den %s, v noci %s", -- shown until 6 PM
  evening = "V noci %s, zítra %s", -- shown from 6 PM

  hours = "Předpověď na nejbližší hodiny",
  air = "Ovzduší",
  aqi = { "Dobré", "Přijatelné", "Zhoršené", "Špatné", "Velmi špatné", "Extrémní" },
  noair = "Bez údajů",
  sun = "Slunce",
  moon = "Měsíc",
  rises = "Vychází %s",
  sets = "Zapadá %s",
  phases = {
    "Nov", "Dorůstající srpek", "První čtvrť", "Dorůstající Měsíc",
    "Úplněk", "Ubývající Měsíc", "Poslední čtvrť", "Ubývající srpek",
  },
  day = "den",
  night = "noc",
  battery = "Baterie %d %%",

  sky = {
    clear = "Jasno",
    mostly = "Skoro jasno",
    partly = "Polojasno",
    cloudy = "Zataženo",
    fog = "Mlha",
    drizzle = "Mrholení",
    rain = "Déšť",
    snow = "Sněžení",
    showers = "Přeháňky",
    snowshowers = "Sněhové přeháňky",
    storm = "Bouřky",
  },

  -- The sentence at the bottom
  precip = {
    dry = "V příštích 24 hodinách nebude pršet",
    rain = "Déšť čekejte kolem %s",
    rainmaybe = "Kolem %s může pršet",
    rainstop = "Déšť ustane kolem %s",
    rainsoon = "Déšť brzy ustane",
    rainall = "Pršet bude i příštích 24 hodin",
    snow = "Sněžení čekejte kolem %s",
    snowmaybe = "Kolem %s může sněžit",
    snowstop = "Sněžení ustane kolem %s",
    snowsoon = "Sněžení brzy ustane",
    snowall = "Sněžit bude i příštích 24 hodin",
  },

  warning = { -- an official weather warning
    kinds = {
      wind = "Silný vítr", snow = "Sníh a náledí", storm = "Silné bouřky", fog = "Hustá mlha", heat = "Vysoké teploty",
      frost = "Silný mráz", coast = "Vlnobití", fire = "Hrozba požárů", avalanche = "Hrozba lavin",
      rain = "Vydatný déšť", flood = "Povodně", other = "Výstraha",
    },
    levels = { nil, "vysoké riziko", "extrémní riziko" }, -- from yellow to red
    today = "dnes",
    tomorrow = "zítra",
    same_day = "%s %s–%s", -- day, from, to
    two_days = "%s od %s, %s do %s",
    starts = "%s od %s",
    starts_today = "od %s",
    until_time = "do %s", -- it has already begun
    until_day = "%s do %s",
    more = "další výstrahy: %d",
  },

  details = {
    title = "Podrobné počasí",
    subtitle = "Příštích 36 hodin",
    temperature = "Teplota",
    rain = "Srážky, celkem %s",
    wind = "Nárazy větru v %s, od %d černě",
    uv = "UV index dnes",
    uv_tomorrow = "UV index zítra",
    uv_levels = { "nízký", "střední", "vysoký", "velmi vysoký", "extrémní" },
    humidity = "Vlhkost",
    percent = "%d %%",
    pressure = "Tlak",
    trend = { "klesá", "stálý", "stoupá" },
    pollen = "Pyl",
    no_pollen = "žádný",
    pollen_levels = { "málo", "středně", "hodně" },
    plants = { alder = "olše", birch = "bříza", grass = "trávy", mugwort = "pelyněk", olive = "oliva", ragweed = "ambrozie" },
  },

  history = {
    title = function(date) return date, "v historii" end, -- bold part, light part
    subtitle = "Co se stalo v tento den",
    source = "Podle české Wikipedie, CC BY-SA 4.0",
    file = "cs", -- assets/history-cs.txt
  },

  morning = { -- the evening and night line on the main screen: temperature, weather
    tomorrow = "Zítra ráno %s, %s",
    today = "Dnes ráno %s, %s",
    ice = "náledí",
    cover = "škrábání auta",
    both = "náledí a škrábání auta",
  },

  picture = { file = "pictures-cs.txt" }, -- in the folder assets

  night_sky = {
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

  settings = {
    title = "Nastavení",
    light = "Jas",
    auto = "Automaticky",
    manual = "Ručně",
    every = "Obnovovat",
    times = { "30 minut", "1 hodina", "3 hodiny" }, -- 30, 60 and 180 minutes
    screens = "Obrazovky",
    choose = "Vybrat, co se zobrazuje",
    names = { weather = "Počasí", details = "Podrobné počasí", history = "Tento den v historii", sky = "Dnešní obloha", picture = "Obraz dne" },
    morning = "Výhled na ráno",
    warnings = "Meteorologické výstrahy",
    in_config = "Oblast v config.txt",
    on = "Ano",
    off = "Ne",
    back = "Zpět do nastavení",
    swipe = "Mezi obrazovkami přejíždějte prstem do stran",
    language = "Jazyk",
    refresh = "Obnovit data",
    exit = "Ukončit panel",
    info = "Baterie %d %%, verze %s",
  },

  -- Messages in the middle of the screen: { heading, text }
  nodata = { "Počasí se nepodařilo načíst", "Zkontrolujte připojení k Wi-Fi. Panel to brzy zkusí znovu." },
  nodetails = { "Podrobné počasí zatím chybí", "Klepněte na obrazovku a údaje se stáhnou." },
  nopicture = { "Obraz dne zatím chybí", "Stáhne se při příští aktualizaci." },
  noplace = { "Místo se nepodařilo najít", "Zkontrolujte místo v souboru config.txt." },
}
