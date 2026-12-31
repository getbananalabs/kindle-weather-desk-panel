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

  settings = {
    title = "Nastavení",
    light = "Jas",
    auto = "Automaticky",
    manual = "Ručně",
    every = "Obnovovat",
    times = { "30 minut", "1 hodina", "3 hodiny" }, -- 30, 60 and 180 minutes
    language = "Jazyk",
    refresh = "Obnovit data",
    exit = "Ukončit panel",
    info = "Baterie %d %%, verze %s",
  },

  -- Messages in the middle of the screen: { heading, text }
  nodata = { "Počasí se nepodařilo načíst", "Zkontrolujte připojení k Wi-Fi. Panel to brzy zkusí znovu." },
  noplace = { "Místo se nepodařilo najít", "Zkontrolujte místo v souboru config.txt." },
}
