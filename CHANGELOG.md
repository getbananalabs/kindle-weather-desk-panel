# Changelog

## 1.4.1

- The picture of the day stays clean: official weather warnings no longer cover it. They are still on all the other screens

To update, copy the files from the new folder `weatherpanel` into the old one and keep your `config.txt`, `settings.txt` and `update.pem`, or run `npm run send`.

## 1.4.0

- **Picture of the day**, a new screen: a different print, drawing or painting for every day of the year, with a few words about it. They come from the open collection of the [Cleveland Museum of Art](https://www.clevelandart.org/art/collection/search). [See all 366](docs/pictures.md)
- **Tonight's sky**, a new screen: a map of the sky from your place with the moon, planets and constellations, when each planet can be seen, and the next full moon, meteor shower and eclipse. It is calculated on the Kindle
- In the evening, the main screen says what to expect in the morning: the temperature, the weather, icy roads and frost on cars. Turn it off with `SHOW_MORNING=off` or in the settings
- All of them can be turned on and off in the settings under **Screens**. If you have already chosen your screens, the new ones wait there for you
- With `WEATHER_SOURCE=home-assistant`, the picture is off until you turn it on, because it comes from the internet

To update, copy the files from the new folder `weatherpanel` into the old one and keep your `config.txt`, `settings.txt` and `update.pem`, or run `npm run send`.

## 1.3.0

- Two new screens. **Weather details** shows the next 36 hours: temperature, precipitation, wind gusts, UV index, humidity, pressure and pollen. **This day in history** has about six events for every day of the year
- Move a finger sideways to turn the screens. Dots at the bottom show which one you see
- Official weather warnings from MeteoAlarm for countries in Europe. Set for example `WARNINGS=czechia, Praha`
- Everybody chooses what the panel shows, in the settings under **Screens** or with `SCREENS` in `config.txt`. With `SCREENS=weather` it looks the same as before
- With `WEATHER_SOURCE=home-assistant`, the details are off until you turn them on, because they come from Open-Meteo
- The panel takes up 1 MB, because the events for the whole year are stored on the Kindle

To update, copy the files from the new folder `weatherpanel` into the old one and keep your `config.txt`, `settings.txt` and `update.pem`, or run `npm run send`.

## 1.2.1

- The panel takes up 0.5 MB instead of 1.9 MB and looks exactly the same. Letters and icons are packed without any loss and unpacked only when they are drawn
- `npm run send` and `npm run log` also keep the battery level when the automatic brightness is shifted

## 1.2.0

- All the weather can come from Home Assistant. Set `WEATHER_SOURCE=home-assistant` and see [docs/home-assistant.md](docs/home-assistant.md)
- Automatic brightness now follows the light in the room. Before, it hardly moved
- It also remembers your taste. Make the light brighter or dimmer once and it keeps the difference as the room changes. Tap **Automatic** in the settings to go back to the default, or **Manual** for a fixed level. A brightness chosen in version 1.0.0 stays fixed, so tap **Automatic** first
- The front light can go off at night. Set for example `LIGHT_OFF_HOURS=23:00-06:00`; a touch lights the screen for a minute
- `log.txt` notes each change of the automatic brightness, the light it measured and why Home Assistant was not used

To update, copy the files from the new folder `weatherpanel` into the old one and keep your `config.txt`, `settings.txt` and `update.pem`, or run `npm run send`. Do not let the Finder replace the whole folder, because that deletes them. Version 1.1.0 was only a test and was not published.

## 1.0.0

- First public version: weather, air quality, sun and moon on a Kindle Voyage
- Settings on the screen: brightness, update interval and language
- Page sensors on the frame control the front light
- English and Czech, Celsius and Fahrenheit, 24-hour and 12-hour clock
- Own temperature and air quality, for example from Home Assistant
- Signed updates over Wi-Fi
