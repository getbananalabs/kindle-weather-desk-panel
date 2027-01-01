// Made-up weather in Prague. Used by the tests and by the pictures in the README.
import fs from 'node:fs';
import path from 'node:path';

export const HOUR = 3600;
export const DAY = 24 * HOUR;
const pad = n => String(n).padStart(2, '0');

// Unix time of a local time such as '2027-05-14T10:12'
export const at = (local, offset) => Date.parse(local + 'Z') / 1000 - offset;

const DAYS = [ // weather code, low, high
  [2, 9, 19], [1, 10, 22], [61, 11, 17], [3, 8, 16], [80, 7, 15], [0, 8, 20], [2, 10, 23], [95, 13, 21],
];

// The answer of the Open-Meteo forecast. change(forecast, next) may edit it, next = the row of the next full hour.
export function forecast(now, { offset = 2 * HOUR, sun = ['05:13', '20:41'], change } = {}) {
  const midnight = now - (now + offset) % DAY;
  const stamp = time => new Date((time + offset) * 1000).toISOString().slice(0, 16);
  const hourly = { time: [], temperature_2m: [], weather_code: [], is_day: [], precipitation: [], snowfall: [], precipitation_probability: [] };
  const daily = { time: [], weather_code: [], sunrise: [], sunset: [] };
  DAYS.forEach(([code, low, high], day) => {
    const date = stamp(midnight + day * DAY).slice(0, 10);
    daily.time.push(date);
    daily.weather_code.push(code);
    daily.sunrise.push(`${date}T${sun[0]}`);
    daily.sunset.push(`${date}T${sun[1]}`);
    for (let hour = 0; hour < 24; hour++) {
      const time = `${date}T${pad(hour)}:00`;
      hourly.time.push(time);
      hourly.temperature_2m.push(+(low + (high - low) * (1 + Math.cos((hour - 15) / 12 * Math.PI)) / 2).toFixed(1));
      hourly.weather_code.push([code, code, 3, code, 1, 0, 2, code][Math.floor(hour / 3)]);
      hourly.is_day.push(time.slice(11) > sun[0] && time.slice(11) < sun[1] ? 1 : 0);
      hourly.precipitation.push(0);
      hourly.snowfall.push(0);
      hourly.precipitation_probability.push(0);
    }
  });
  const result = {
    latitude: 50.08, longitude: 14.44, utc_offset_seconds: offset, hourly, daily,
    current: {
      time: stamp(now), temperature_2m: 16.4, apparent_temperature: 15.2, weather_code: 2, is_day: 1,
      precipitation: 0, snowfall: 0,
    },
  };
  change?.(result, hourly.time.findIndex(time => time > stamp(now)));
  return result;
}

// The same weather as the file from Home Assistant in docs/home-assistant.md. hours = how many the forecast has
export function homeAssistant(now, { hours = 48, offset = 2 * HOUR, ...changes } = {}) {
  const { hourly, daily } = forecast(now, { offset });
  const conditions = { 0: 'sunny', 1: 'sunny', 2: 'partlycloudy', 3: 'cloudy', 61: 'rainy', 80: 'pouring', 95: 'lightning-rainy' };
  const utc = local => new Date((at(local, offset)) * 1000).toISOString().replace('.000Z', '+00:00');
  const first = hourly.time.findIndex(time => at(time, offset) > now) - 1;
  return {
    time: now, utc_offset: offset, temperature_unit: '°C', precipitation_unit: 'mm',
    condition: 'partlycloudy', temperature: 16.4, feels_like: 15.2,
    hourly: hourly.time.slice(first, first + hours).map((time, i) => ({
      datetime: utc(time), condition: conditions[hourly.weather_code[first + i]],
      temperature: hourly.temperature_2m[first + i], precipitation: 0, precipitation_probability: null,
    })),
    daily: daily.time.map((day, i) => ({
      datetime: utc(`${day}T12:00`), condition: conditions[daily.weather_code[i]], temperature: DAYS[i][2], templow: DAYS[i][1],
    })),
    ...changes,
  };
}

// Rain (mm an hour) in the given hours, counted from the next full hour
export const rainIn = (hours, { chance = 80, snow = false } = {}) => (weather, next) => {
  for (const hour of hours) {
    weather.hourly.precipitation[next + hour] = 1;
    weather.hourly.precipitation_probability[next + hour] = chance;
    if (snow) weather.hourly.snowfall[next + hour] = 1;
  }
};

// Writes the state folder as "main.lua fetch" would leave it
export function writeState(folder, { now, weather = forecast(now), extra = { lat: 50.08, lon: 14.44, air: 2 }, fetched = now }) {
  fs.mkdirSync(folder, { recursive: true });
  fs.writeFileSync(path.join(folder, 'weather.json'), JSON.stringify(weather));
  fs.writeFileSync(path.join(folder, 'extra.json'), JSON.stringify(extra));
  fs.writeFileSync(path.join(folder, 'fetched'), String(fetched));
}

// The answer for the screen with details: rain 3.5 mm, gusts of 72 km/h in the afternoon, falling pressure
export function details(now, { offset = 2 * HOUR, low = 8, swing = 11 } = {}) {
  const midnight = now - (now + offset) % DAY;
  const hourly = { time: [], temperature_2m: [], precipitation: [], wind_gusts_10m: [], uv_index: [], relative_humidity_2m: [], pressure_msl: [] };
  const first = Math.floor((now - midnight) / HOUR);
  for (let hour = 0; hour < 4 * 24; hour++) {
    const ahead = hour - first;
    hourly.time.push(new Date((midnight + hour * HOUR + offset) * 1000).toISOString().slice(0, 16));
    hourly.temperature_2m.push(+(low + swing * (1 + Math.cos((hour % 24 - 15) / 12 * Math.PI)) / 2).toFixed(1));
    hourly.precipitation.push({ 4: .5, 5: 3 }[ahead] ?? 0);
    hourly.wind_gusts_10m.push(ahead === 6 ? 72 : 20);
    hourly.uv_index.push(hour % 24 === 13 ? 5.2 : 0);
    hourly.relative_humidity_2m.push(60);
    hourly.pressure_msl.push(1010 - ahead);
  }
  return { hourly };
}
