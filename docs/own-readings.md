# Your own readings

The panel can show the temperature from your own sensor instead of the forecast. Put its address into `config.txt`:

```
LOCAL_DATA_URL=http://192.168.1.10:8123/local/kindle-weather.json
```

The address has to return JSON. Leave out what you do not have:

```json
{ "temperature": 2.9, "feels_like": 1.0, "eaqi": 1, "time": 1798750000 }
```

| Field | Meaning |
|---|---|
| `temperature` | Outdoor temperature in degrees Celsius, shown to a tenth of a degree |
| `feels_like` | Feels-like temperature in degrees Celsius. Without it, the forecast moves by the difference between your sensor and the forecast |
| `eaqi` | European Air Quality Index from 1 (good) to 6 (extreme) |
| `time` | Time of the reading in Unix seconds. Readings older than three hours are ignored |

Anything on your network can read this address and the Kindle asks without a password, so publish only what you would not mind others seeing.

## Example for Home Assistant

This writes the outdoor temperature into the folder `www` every ten minutes, where Home Assistant serves it as `/local/kindle-weather.json`. No access token has to leave Home Assistant. Replace `sensor.outdoor_temperature` with your sensor.

```yaml
shell_command:
  kindle_weather: >-
    sh -c "mkdir -p /config/www && echo '{\"temperature\":{{ temperature | float }},\"time\":{{ time | int }}}' > /config/www/kindle-weather.json"

automation:
  - alias: Weather for the Kindle panel
    triggers:
      - trigger: time_pattern
        minutes: "/10"
    conditions:
      - condition: template
        value_template: "{{ is_number(states('sensor.outdoor_temperature')) }}"
    actions:
      - action: shell_command.kindle_weather
        data:
          temperature: "{{ states('sensor.outdoor_temperature') | float | round(1) }}"
          time: "{{ states.sensor.outdoor_temperature.last_reported.timestamp() | int }}"
```

When the sensor goes silent, the panel returns to the forecast after three hours. If the folder `www` did not exist before, restart Home Assistant once.
