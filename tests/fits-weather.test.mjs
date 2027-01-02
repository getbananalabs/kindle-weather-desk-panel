// Does everything fit, whatever the weather, the day and the language.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import { assertFits } from './lib/fits.mjs';
import { temporary, texts } from './lib/panel.mjs';
import { at, DAY, details, forecast, HOUR, writeState } from './lib/sample.mjs';

const SUMMER = 2 * HOUR;
const MORNING = at('2027-05-14T10:12', SUMMER);

function screen(t, { now = MORNING, change, config, battery, page, details: data, pollen, warnings, ...state } = {}) {
  const folder = temporary(t);
  writeState(folder, { now, weather: forecast(now, { change }), ...state });
  const files = { screen: page, 'details.json': data, 'pollen.json': pollen, 'warnings.json': warnings };
  for (const [name, content] of Object.entries(files)) {
    if (content) fs.writeFileSync(path.join(folder, name), typeof content === 'string' ? content : JSON.stringify(content));
  }
  const all = texts({ folder, now, config, battery });
  return { folder, all, says: text => all.some(item => item.text === text), last: all.at(-1).text };
}

const WIND = { kind: 'wind', level: 1, from: at('2027-05-14T19:00', SUMMER), to: at('2027-05-15T13:00', SUMMER) - 1 };
const PRAGUE = { WARNINGS: 'czechia, Praha' };

test('fits in every language, on every day of the year and in every kind of weather', t => {
  const codes = [0, 1, 2, 3, 45, 51, 61, 71, 80, 85, 95];
  for (const LANGUAGE of ['en', 'cs']) {
    for (let day = 0; day < 365; day += 5) {
      const now = MORNING + day * DAY + (day % 2) * 11 * HOUR;
      const cold = day % 3 === 0;
      const change = weather => {
        weather.current.weather_code = codes[day % codes.length];
        if (cold) {
          Object.assign(weather.current, { temperature_2m: -25.4, apparent_temperature: -31 });
          weather.hourly.temperature_2m.fill(-25.4);
        }
      };
      const { all } = screen(t, {
        now, change, config: { LANGUAGE, BAR: day % 2 ? 'on' : 'off', CLOCK: day % 4 ? '24' : '12', UNITS: day % 4 ? 'metric' : 'imperial' },
        extra: { air: day % 6 + 1, ...(day % 2 && { temperature: cold ? -25.4 : 28.8 }) },
      });
      assertFits(all);
    }
  }
});

test('a warning never reaches the footer', t => {
  for (const LANGUAGE of ['en', 'cs']) for (const CLOCK of ['12', '24']) {
    for (const kind of ['wind', 'snow', 'storm', 'fog', 'heat', 'frost', 'coast', 'fire', 'avalanche', 'rain', 'flood', 'other']) {
      for (const level of [1, 2, 3]) for (const before of [level - 1, 20]) {
        const battery = level === 3 ? 9 : 80;
        const from = at('2027-09-29T22:30', SUMMER); // long names of months
        const warnings = [{ kind, level, from, to: from + 40 * HOUR }, { ...WIND, from, to: from + HOUR }];
        const { all } = screen(t, { now: from - HOUR * before, warnings, battery, config: { ...PRAGUE, LANGUAGE, CLOCK } });
        assertFits(all);
        const { text, right } = all.at(-1);
        assert.ok(right <= 918 - 26, `${all.at(-2).text} ${text} ends at ${right}`);
        if (level > 1) assert.match(text, /risk|riziko/, 'the level');
        if (level > 1) assert.match(text, /from|today|tomorrow|od |dnes/, 'the start');
      }
    }
  }
});
