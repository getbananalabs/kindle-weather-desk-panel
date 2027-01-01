# Home Assistant and your own readings

The panel can take data from an address on your network, in two steps:

1. **Your own sensor.** The large temperature or the air quality comes from you, the forecast from Open-Meteo.
2. **All the weather.** With `WEATHER_SOURCE=home-assistant`, the current weather and the forecast come from the weather integration in your Home Assistant as well.

```
WEATHER_SOURCE=home-assistant
LOCAL_DATA_URL=http://192.168.1.10:8123/local/kindle-weather.json
```

Home Assistant writes a small file and the Kindle reads it. No access token ever leaves Home Assistant. The file can be read without a password by anybody who can open your Home Assistant, also from the internet if you made it reachable from there, so publish only what you would not mind others seeing. The example below contains the weather and nothing about your home or its location.

When the file is missing, incomplete or more than three hours old, the panel shows the weather from Open-Meteo until it comes back. The reason is in `log.txt`.

## Set it up in Home Assistant

1. Save this as `packages/kindle_weather.yaml` in your configuration. Replace `weather.forecast_home` with your weather entity.

   ```yaml
   shell_command:
     kindle_weather: >-
       sh -c "mkdir -p /config/www && echo {{ data | to_json | base64_encode }} | base64 -d > /config/www/kindle-weather.new && mv /config/www/kindle-weather.new /config/www/kindle-weather.json"

   automation:
     - id: kindle_weather
       alias: Weather for the Kindle panel
       triggers:
         - trigger: time_pattern
           minutes: "/10"
       variables:
         entity: weather.forecast_home
       conditions:
         - condition: template
           value_template: "{{ is_number(state_attr(entity, 'temperature')) }}"
       actions:
         - action: weather.get_forecasts
           target:
             entity_id: "{{ entity }}"
           data:
             type: hourly
           response_variable: hourly
         - action: weather.get_forecasts
           target:
             entity_id: "{{ entity }}"
           data:
             type: daily
           response_variable: daily
         - action: shell_command.kindle_weather
           data:
             data: >-
               {% set ns = namespace(hourly=[], daily=[]) %}
               {% for f in hourly[entity].forecast[:192] %}
                 {% set ns.hourly = ns.hourly + [{'datetime': f.datetime, 'condition': f.condition, 'temperature': f.temperature,
                    'precipitation': f.precipitation | default(none), 'precipitation_probability': f.precipitation_probability | default(none)}] %}
               {% endfor %}
               {% for f in daily[entity].forecast[:8] %}
                 {% set ns.daily = ns.daily + [{'datetime': f.datetime, 'condition': f.condition,
                    'temperature': f.temperature, 'templow': f.templow | default(none)}] %}
               {% endfor %}
               {{ {'time': now().timestamp() | int,
                   'utc_offset': now().utcoffset().total_seconds() | int,
                   'temperature_unit': state_attr(entity, 'temperature_unit'),
                   'precipitation_unit': state_attr(entity, 'precipitation_unit'),
                   'condition': states(entity),
                   'temperature': state_attr(entity, 'temperature'),
                   'feels_like': state_attr(entity, 'apparent_temperature'),
                   'hourly': ns.hourly, 'daily': ns.daily} }}
   ```

2. If you do not use packages yet, add this to `configuration.yaml`:

   ```yaml
   homeassistant:
     packages: !include_dir_named packages
   ```

3. Restart Home Assistant and run the automation once. If your configuration had no folder `www` before, restart once more, because Home Assistant looks for it only when it starts. Then open `/local/kindle-weather.json` in a browser to see the result.

To show the temperature from your own sensor, use `states('sensor.outdoor_temperature') | float(none)` instead of `state_attr(entity, 'temperature')`, and `states.sensor.outdoor_temperature.last_reported.timestamp() | int` as `'time'`. When the sensor goes silent, the panel then returns to Open-Meteo after three hours instead of showing the last value forever. For the air quality, add `'eaqi'`.

## The data

Leave out what you do not have. With `WEATHER_SOURCE=open-meteo`, the first five fields are enough, for example `{ "temperature": 2.9, "eaqi": 1 }`.

| Field | Meaning |
|---|---|
| `time` | Time of the data in Unix seconds. Data older than three hours is ignored |
| `temperature` | Outdoor temperature, shown to a tenth of a degree |
| `feels_like` | Feels-like temperature |
| `eaqi` | European Air Quality Index from 1 (good) to 6 (extreme) |
| `temperature_unit` | `°C` (default) or `°F`, for all temperatures in the file |

For all the weather, these are needed too:

| Field | Meaning |
|---|---|
| `condition` | Current weather in the [words of Home Assistant](https://www.home-assistant.io/integrations/weather/#condition-mapping), such as `partlycloudy` |
| `utc_offset` | Difference between your local time and UTC in seconds |
| `precipitation_unit` | `mm` (default) or `in` |
| `hourly` | List of `datetime`, `condition`, `temperature`, `precipitation` and `precipitation_probability`, for at least the next 25 hours |
| `daily` | List of `datetime`, `condition`, `temperature` and `templow`, at least until tomorrow |

Sunrise and sunset are calculated on the Kindle. The town from `config.txt` is still looked up at Open-Meteo once; fill in `LATITUDE` and `LONGITUDE` if you do not want that. Without `eaqi`, the air quality comes from Open-Meteo as well. So does the screen **Weather details**, which is off with Home Assistant until you turn it on in the settings.
