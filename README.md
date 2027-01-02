![An old Kindle on its side showing the weather](docs/kindle.png)

# Kindle Weather & Desk Panel

Give an old Kindle a second life as a calm weather panel for your desk. It shows the weather now, the next hours and days, air quality, the sun and the moon on a screen that is easy on the eyes and readable in full sunlight.

- **Runs on the Kindle itself.** No server, no account, no API key. The Kindle downloads the forecast and draws the screen on its own.
- **Nothing private on display.** No calendar, no messages, not even the name of your town, so it can stand where anybody sees it.
- **Small, and only what you want.** The panel itself is a 0.25 MB download with the weather. Every other screen is a module of a few kilobytes that the Kindle downloads when you choose it in the settings.
- **Works by touch.** Go to another screen with the buttons at the bottom or by moving a finger sideways, tap to refresh, open the settings with the gear, change the light with the page sensors on the frame.
- **Your own readings if you have them.** The temperature, the air quality or all the weather can come from your Home Assistant.
- **Updates over Wi-Fi.** Change the panel on your computer and the Kindle picks up the signed version by itself.

The pictures on this page show sample data.

| Settings on the screen | In Czech, with name days |
|---|---|
| ![The settings window](docs/settings.png) | ![The panel in Czech](docs/czech.png) |

| Weather details | This day in history |
|---|---|
| ![Temperature, precipitation and wind for 36 hours](docs/details.png) | ![Events that happened on this day](docs/history.png) |

| Compared with average | A page a day |
|---|---|
| ![The last two weeks and the forecast against the usual range](docs/normal.png) | ![A page of a book in two columns](docs/book.png) |

| Tonight's sky | Icy roads in the morning |
|---|---|
| ![A map of the evening sky with planets and constellations](docs/sky.png) | ![The evening line with the outlook for the morning](docs/morning.png) |

## Picture of the day

A different print, drawing or painting for every day of the year, 366 in all, with its title, author, year and a few words about what it shows and how it was made. The pictures are prepared for the 16 grays of the Kindle. These are straight from its screen:

| | |
|---|---|
| ![Evening Snow at Kambara by Utagawa Hiroshige](docs/pictures/0114.jpg) | ![The Rhinoceros by Albrecht Dürer](docs/pictures/0210.jpg) |
| ![Ships in a breeze by J. M. W. Turner](docs/pictures/0820.jpg) | ![A moth, butterflies and beetles by Wenceslaus Hollar](docs/pictures/0514.jpg) |
| ![Warwick Castle by Paul Sandby](docs/pictures/0701.jpg) | ![The Notre-Dame pump in Paris by Charles Meryon](docs/pictures/0129.jpg) |
| ![Yosemite by Albert Bierstadt](docs/pictures/1015.jpg) | ![Ernest Renan by Anders Zorn](docs/pictures/0503.jpg) |

All of them come from the open collection of the [Cleveland Museum of Art](https://www.clevelandart.org/art/collection/search), which gives its images of works in the public domain to everybody under [CC0](https://creativecommons.org/publicdomain/zero/1.0/). [docs/pictures.md](docs/pictures.md) lists every work with a note about it and a link to its page at the museum, where you can see it in color and read more about it.

The Kindle downloads one picture a day, about 0.4 MB, from [a release of this project](https://github.com/getbananalabs/kindle-weather-desk-panel/releases/tag/pictures).

## A page a day

Read a book slowly, one page every day. Tap to go on whenever you feel like more; the panel remembers the place in every book. The settings offer six books under **Options** and **Book**, whatever the language of the panel:

| In English | In Czech |
|---|---|
| The Adventures of Sherlock Holmes, Arthur Conan Doyle | Zahradníkův rok, Karel Čapek |
| Three Men in a Boat, Jerome K. Jerome | Povídky z jedné kapsy, Karel Čapek |
| The Four Million, O. Henry | Povídky z druhé kapsy, Karel Čapek |

We chose books whose short chapters suit one page a day, and read each of them from beginning to end to correct errors left by scanning. All are free of copyright in the European Union and in the United States. [books/README.md](books/README.md) says where each text comes from. It also lists the places with racist language of the time, which we left as the authors wrote them.

You can read your own book as well. Copy any text file to `weatherpanel/books` on the Kindle.

## What you need

- A jailbroken Kindle with a 1072 × 1448 screen. We use a Kindle Voyage, see [Tested Kindles](#tested-kindles)
- The [Universal Hotfix](https://kindlemodding.org/jailbreaking/Legacy/post-jailbreak/setting-up-a-hotfix/) from KindleModding, which lets the Kindle start scripts from its library
- A USB data cable for the first installation

Jailbreaking is at your own risk and may void the warranty. Follow the guide at [kindlemodding.org](https://kindlemodding.org/jailbreaking/) for your model and firmware. Ours was a Voyage with firmware 5.13.6 and the [WatchThis](https://kindlemodding.org/jailbreaking/Legacy/WatchThis/) method. Copy your books to a computer first, because some methods erase the Kindle.

## Install

1. Download the [latest release](https://github.com/getbananalabs/kindle-weather-desk-panel/releases/latest) and unpack it.
2. In the folder `kindle/weatherpanel`, copy `config.example.txt` to `config.txt` and set your town:

   ```
   LOCATION=Prague, CZ
   ```

3. Connect the Kindle to the computer and copy
   - the folder `kindle/weatherpanel` to the top folder of the Kindle,
   - `kindle/documents/Weather Panel.sh` to its folder `documents`.
4. Eject the Kindle and open **Weather Panel** in the library.

The first picture appears in about half a minute. Then tap the gear, open **Screens** and download the ones you like. To get the Kindle back, open the settings and choose **Exit panel**, or hold a finger on the screen for two seconds. If it ever stops responding, hold the power button for about 40 seconds. After a restart, the Kindle starts as usual and you open the panel again from the library.

A firmware update from Amazon can remove the jailbreak. The guide above explains how to prevent it. On our Voyage we used [`extras/Block Updates.sh`](extras/Block%20Updates.sh), which works the same way as the panel: copy it to `documents` and open it once. It changes the system of the Kindle, so read it first.

## Using the panel

| Do this | And it |
|---|---|
| Tap a button at the bottom | Goes to that screen. On the picture of the day, tap the bottom first and the buttons appear |
| Move a finger left or right | Shows the next or the previous screen |
| Tap the screen | Downloads new data. In a book, the right half turns a page and the left half goes back |
| Tap the gear | Opens the settings: brightness, update interval, screens, language, exit |
| Press the right or left page sensor | Makes the light brighter or dimmer |
| Hold a finger on the screen for 2 seconds | Closes the panel |

The line at the bottom tells you when to expect rain or snow in the next 24 hours. From 6 PM to 5 AM, the line above the hours says what to expect in the morning: the temperature, the weather, icy roads and frost on cars. The last two are estimated from the forecast, so still check the road yourself. An official weather warning takes the place of the line at the bottom while it lasts and up to 24 hours before it starts. Only the picture of the day stays without it.

## Screens and warnings

The weather is always there. Everything else is a module. Open the settings, tap **Screens** and then **Download** next to the one you want. Turn it off and you can also remove it from the Kindle. Screens that you name in `SCREENS` are downloaded by themselves.

| Module | Size | What it shows |
|---|---|---|
| `details` | 4 kB | The next 36 hours: temperature, precipitation and wind gusts, then the UV index, humidity, pressure and pollen. Pollen is available only in Europe |
| `normal` | 4 kB | Comparison with the average: the last two weeks and the forecast against the usual range of 1991–2020 at your place, the hottest and the coldest year on this day, and how the day gets longer or shorter |
| `sky` | 14 kB | The sky as you see it from your place, now or at nine in the evening, with the moon, the planets and the constellations. Under it, when each planet can be seen and when to expect the next full moon, meteor shower and eclipse. All of it is calculated on the Kindle |
| `picture` | 33 kB | The [picture of the day](#picture-of-the-day). To open the settings on this screen, tap the top right corner |
| `history` | 91 kB | About six events that happened on this day. They are stored on the Kindle |
| `book` | 4 kB | [A page a day](#a-page-a-day) from a book |

You can also install modules without Wi-Fi: copy their folders from `modules` in this repository to `weatherpanel/modules` on the Kindle. Would you like to write your own? See [docs/modules.md](docs/modules.md).

The Kindle downloads modules and books from [a release of this project](https://github.com/getbananalabs/kindle-weather-desk-panel/releases/tag/modules). It knows the SHA-256 fingerprint of each file and never opens one that does not match. With a new version of the panel, it updates the modules it downloaded by itself and leaves alone those you copied.

`details`, `normal` and `picture` need the internet, also with `WEATHER_SOURCE=home-assistant`. The weather details and the comparison always use Open-Meteo.

Warnings come from the national weather services in Europe through [MeteoAlarm](https://meteoalarm.org). Write the country and your area, for example `WARNINGS=czechia, Praha`. The country is the end of the address of its feed, such as `https://feeds.meteoalarm.org/feeds/meteoalarm-legacy-atom-czechia`. Write the area exactly as the feed does. It lists only areas with a warning at the moment. In Czechia the areas are the municipalities with extended powers, such as `Brno` or `Kladno`.

![A warning on the main screen](docs/warning.png)

Warnings appear only on the weather screen. The panel is not a safety device. It downloads warnings only as often as the weather, and it cannot show one that did not arrive.

## Settings

Everything is in `config.txt`. After a change, start the panel again.

| Setting | Values | Meaning |
|---|---|---|
| `LOCATION` | `Prague, CZ` | Town and an optional two-letter country code |
| `LATITUDE`, `LONGITUDE` | `50.08`, `14.44` | Exact place, used instead of the town |
| `LANGUAGE` | `en`, `cs` | English or Czech. [Add your own](docs/languages.md) |
| `WEATHER_SOURCE` | `open-meteo`, `home-assistant` | Where the forecast comes from. [Set up Home Assistant](docs/home-assistant.md) |
| `SCREENS` | `weather, details, sky` | [Which screens to show](#screens-and-warnings) and in what order. Empty = all that are on the Kindle |
| `BAR` | `on`, `off` | Buttons at the bottom for going to another screen |
| `BOOK` | `sherlock-holmes` | The book to read: its file in `books` without `.txt` |
| `SHOW_MORNING` | `on`, `off` | What to expect in the morning, on the main screen in the evening |
| `WARNINGS` | `czechia, Praha` | Country and area for [official warnings](#screens-and-warnings). Empty = none |
| `UNITS` | `metric`, `imperial` | Celsius or Fahrenheit |
| `CLOCK` | `24`, `12` | 24-hour or 12-hour clock |
| `REFRESH_MINUTES` | `10` or more | How often to download new data |
| `POWER` | `awake`, `battery`, `auto` | See [Battery](#battery) |
| `BRIGHTNESS` | `auto`, `0` to `24` | Front light: follows the light in the room, or a fixed level. `auto+3` is always 3 levels brighter |
| `LIGHT_OFF_HOURS` | such as `23:00-06:00` | Front light off at night. A touch lights the screen for a minute |
| `ROTATE` | `right`, `left` | Which way the Kindle is turned |
| `FOOTER` | `on`, `off` | The line with the author at the bottom of the settings |
| `THINGSPEAK_CHANNEL`, `THINGSPEAK_EAQI_FIELD` | `123456`, `3` | Air quality from a public ThingSpeak channel |
| `LOCAL_DATA_URL` | `http://…` | [Home Assistant and your own readings](docs/home-assistant.md) |
| `UPDATE_URL` | `http://…` | [Updates over Wi-Fi](docs/updates.md) |

Brightness, update interval, screens, the buttons, the book and language can also be changed on the screen. Those choices are kept in `settings.txt` and win over `config.txt`.

## Front light

The automatic light follows the room, but not everybody likes it equally bright. Make it brighter or dimmer once, with the page sensors or in the settings, and the panel remembers how much. It keeps that difference as the room gets lighter or darker, so you do not have to adjust it every morning and evening.

- To go back to the default, tap **Automatic** in the settings.
- For a light that never changes, choose **Manual**.
- To rest at night, set for example `LIGHT_OFF_HOURS=23:00-06:00`. The light is off during these hours, which also saves the battery, and a touch lights the screen for a minute. With `POWER=battery`, the Kindle sleeps between updates, so the light follows the room and these hours only when it is awake.

## Battery

- `awake` keeps the Kindle on, so touch always works. This is how we use ours. We are still measuring how long it lasts without a charger.
- `battery` puts it to sleep between updates. The power button wakes it early. We have not tried this mode on a real Kindle for longer yet.
- `auto` stays awake on a charger and saves the battery without one.

At 20% or less, the panel shows the battery level at the bottom.

## Where the data comes from

The weather details and the comparison with the usual weather always come from Open-Meteo. The comparison uses [ERA5](https://cds.climate.copernicus.eu/datasets/reanalysis-era5-single-levels) data of the Copernicus Climate Change Service, which the Kindle downloads once for your place, about 0.3 MB. Unless you choose Home Assistant, the forecast, the search for your town and the European Air Quality Index come from [Open-Meteo](https://open-meteo.com), free for non-commercial use and licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Its air quality data is generated using Copernicus Atmosphere Monitoring Service information. The sun, the moon, the planets and eclipses are calculated on the Kindle and checked against [JPL Horizons](https://ssd.jpl.nasa.gov/horizons/). The stars come from the [Bright Star Catalogue](https://heasarc.gsfc.nasa.gov/w3browse/star-catalog/bsc5p.html).

Warnings come from [MeteoAlarm](https://meteoalarm.org), a service of EUMETNET, the network of European national weather services. Delays between this panel and MeteoAlarm are possible, so for the latest warnings use [meteoalarm.org](https://meteoalarm.org) or your national weather service. The events in history were chosen and shortened from [Wikipedia](https://en.wikipedia.org), [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). The pictures come from the [Cleveland Museum of Art](https://www.clevelandart.org/open-access), [CC0](https://creativecommons.org/publicdomain/zero/1.0/).

The Kindle asks for the weather over plain HTTP, because the certificates in old firmware are out of date. Your network and Open-Meteo can therefore see the approximate place you ask about. Warnings, pictures, modules and books are downloaded over HTTPS with the certificates in `assets/certificates.txt`. Warnings are always for the whole country, so they say nothing more about your place, and the picture is the same for everybody. No passwords or tokens are ever sent, so do not put any into the settings.

## How it works

| Part | Role |
|---|---|
| `kindle/weatherpanel/run.sh` | Stops the Kindle interface, runs the main loop and puts everything back at the end |
| `weather.lua`, `homeassistant.lua` | Download the forecast, air quality and your own readings |
| `warnings.lua` | Downloads and picks official warnings |
| `screen.lua`, `shapes.lua` | Lay out the main screen, the sun and the moon |
| `morning.lua` | Says what to expect in the morning |
| `bar.lua` | The buttons at the bottom and the menu over the picture |
| `modules.lua`, `store.lua`, `module.sh` | Find, download, check and remove modules and books |
| `catalog.lua` | What can be downloaded, with fingerprints |
| `modules/` in this repository | The other screens, each in its own folder |
| `books/` in this repository | The books |
| `draw.lua` | Draws text and icons into an image in memory. `fbink` from the jailbreak shows it |
| `input.lua`, `touch.lua`, `settings.lua` | Read the touch screen and the page sensors, show the settings |
| `update.sh` | Checks and installs signed updates |
| `lang/` | Texts |
| `tools/` | Runs on a computer: prepares the graphics, sends updates, draws previews |

An old Kindle has no comfortable way to draw a typeface, so all letters and icons are drawn once on a computer and stored in `assets/sprites.bin`, packed so that they take up little space. The Kindle only puts them together, which takes about three seconds with the Lua that is already in its firmware.

## Change it

You need [Node.js](https://nodejs.org) 22.2 or newer and Lua. With [Homebrew](https://brew.sh): `brew install node lua`. There are no other dependencies to install.

```sh
npm run preview   # draws the panel with sample data into the folder preview
npm test          # runs the tests, including a pretend Kindle
npm run build     # prepares the graphics again after a change in tools/assets
npm run modules   # packs modules and books again after a change in them
```

`preview` and `build` also need Google Chrome or Chromium. To send your version to the Kindle without a cable, see [Updates over Wi-Fi](docs/updates.md).

## Tested Kindles

| | Kindle Voyage (2014) |
|---|---|
| Firmware | 5.13.6 |
| Screen | 6 inches, 1072 × 1448 |
| Jailbreak | WatchThis with Universal Hotfix 2.5.0 |
| Result | Touch, page sensors, front light and updates over Wi-Fi work |

Other models with the same resolution, such as the Paperwhite 3 and 4, may work without the page sensors, but we have not tried them. Models with a different resolution need a new layout.

If you try another Kindle, please [open an issue](https://github.com/getbananalabs/kindle-weather-desk-panel/issues/new) with the model, the firmware, what worked, what did not, and a photo if you have one. The file `weatherpanel/log.txt` on the Kindle helps with problems. Reports of problems help just as much as success stories.

## License

[MIT](LICENSE). The books are free of copyright in the European Union and in the United States. Three parts have their own license: the events in history ([CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/), from Wikipedia), the Jost typeface ([SIL Open Font License 1.1](tools/assets/Jost-OFL.txt)) and the banana from [Noto Emoji](https://github.com/googlefonts/noto-emoji) (Apache License 2.0 or SIL Open Font License 1.1, its authors mention both). The names and logos of Banana Labs and BananaHouseHold. are not covered by the MIT license, see [NOTICE](NOTICE); if you publish your own version, please turn the footer off.

The idea came from [re-kindle](https://github.com/abdenourgnx/re-kindle). Thanks to [KindleModding](https://kindlemodding.org) and to the authors of [FBInk](https://github.com/NiLuJe/FBInk) and [KOReader](https://github.com/koreader/koreader), without whom old Kindles would stay closed.

Kindle is a trademark of Amazon.com, Inc. or its affiliates. This project is not affiliated with Amazon.
