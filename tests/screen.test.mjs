// What the panel says and whether everything fits.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import { main, temporary, texts } from './lib/panel.mjs';
import { at, DAY, details, forecast, homeAssistant, HOUR, rainIn, writeState } from './lib/sample.mjs';

const SUMMER = 2 * HOUR;
const MORNING = at('2027-05-14T10:12', SUMMER);
const EVENING = at('2027-05-14T21:40', SUMMER);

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

// Texts on the same line must not touch and all of them must stay on the screen
function assertFits(all) {
  for (const a of all) {
    assert.ok(a.left >= 40 && a.right <= 1408, `off the screen: ${a.text} (${a.left} to ${a.right})`);
    for (const b of all) {
      if (a !== b && a.y === b.y && a.left <= b.left) assert.ok(a.right + 4 <= b.left, `"${a.text}" touches "${b.text}"`);
    }
  }
}

test('shows the day, both temperatures and the next hours', t => {
  const { says } = screen(t);
  for (const text of ['Friday', 'May 14', '16°', 'Feels like 15°', 'Today 19°, tonight 10°', 'Fair', '5:13–20:41', '11:00', '14:00']) {
    assert.ok(says(text), text);
  }
});

test('looks ahead to tomorrow in the evening', t => {
  assert.ok(screen(t, { now: EVENING }).says('Tonight 10°, tomorrow 22°'));
});

test('speaks Czech, with name days', t => {
  const { says } = screen(t, { config: { LANGUAGE: 'cs' } });
  for (const text of ['Pátek', '14. května', 'Svátek: Bonifác, zítra Žofie', 'Pocitově 15°']) assert.ok(says(text), text);
});

test('an unknown language falls back to English', t => {
  assert.ok(screen(t, { config: { LANGUAGE: 'xx' } }).says('Friday'));
});

test('uses Fahrenheit and the 12-hour clock', t => {
  const { says } = screen(t, { config: { UNITS: 'imperial', CLOCK: '12' } });
  for (const text of ['62°', '11 AM', '2 PM', 'Updated 10:12 AM, next at 11:12 AM', '5:13–8:41']) assert.ok(says(text), text);
});

test('shows an own temperature exactly, without a needless zero', t => {
  const own = temperature => screen(t, { extra: { air: 1, temperature } });
  assert.ok(own(2.94).says('2.9°'));
  assert.ok(own(3.0).says('3°'));
  assert.ok(own(-0.04).says('0°'));
  assert.ok(own(-7.25).says('−7.3°'));
  assert.ok(own(2.94).says('Feels like 2°'), 'the forecast of "feels like" moves with the thermometer');
});

test('describes rain and snow in one sentence', t => {
  const falling = (snow = 0) => weather => Object.assign(weather.current, { precipitation: 1, snowfall: snow });
  const both = (...changes) => (weather, next) => changes.forEach(change => change(weather, next));
  const all = [...Array(30).keys()];
  const cases = [
    [undefined, 'No rain in the next 24 hours'],
    [rainIn([3]), 'Rain expected around 13:00'],
    [rainIn([3], { chance: 30 }), 'Rain possible around 13:00'],
    [rainIn([5], { snow: true }), 'Snow expected around 15:00'],
    [both(falling(), rainIn([0, 1, 2])), 'Rain should stop around 13:00'],
    [falling(), 'Rain should stop soon'],
    [both(falling(1), rainIn(all, { snow: true })), 'Snow for the next 24 hours'],
  ];
  for (const [change, sentence] of cases) assert.equal(screen(t, { change }).last, sentence);
});

test('warns about a low battery, and only then', t => {
  assert.equal(screen(t, { battery: 20 }).last, 'No rain in the next 24 hours. Battery 20%');
  assert.equal(screen(t, { battery: 21 }).last, 'No rain in the next 24 hours');
});

test('says when the data is old', t => {
  assert.ok(screen(t, { fetched: MORNING - 3 * HOUR }).says('Offline, last updated 7:12'));
});

test('draws weather from Home Assistant the same way', t => {
  const show = changes => screen(t, {
    weather: homeAssistant(MORNING, changes), extra: { lat: 50.08, lon: 14.44, air: 2, temperature: 16.4, feels: 15.2 },
  });
  const { all, says } = show();
  assertFits(all);
  for (const text of ['Friday', '16.4°', 'Partly cloudy', 'Feels like 15°', 'Today 19°, tonight 10°', '5:18–20:39', '11:00', 'Thursday',
    'No rain in the next 24 hours']) assert.ok(says(text), text);
  const fromOpenMeteo = screen(t).all.filter(item => item.y === 906).map(item => item.text);
  const days = all.filter(item => item.y === 906).map(item => item.text);
  assert.equal(days.length, 12, 'six days with day and night, though there are hours for two days only');
  assert.deepEqual(days.slice(0, 2), fromOpenMeteo.slice(0, 2));
  assert.deepEqual(days.slice(2, 4), ['17°', '8°'], 'the night before a day with a low of 8');
});

test('rain from Home Assistant starts at the time of the hour', t => {
  const weather = homeAssistant(MORNING);
  weather.hourly[3].precipitation = 1; // 13:00
  assert.equal(screen(t, { weather }).last, 'Rain expected around 13:00');
  Object.assign(weather.hourly[3], { condition: 'snowy' });
  assert.equal(screen(t, { weather }).last, 'Snow expected around 13:00');
  assert.equal(screen(t, { weather: homeAssistant(MORNING, { condition: 'rainy' }) }).last, 'Rain should stop soon');
});

test('variants of the forecast from Home Assistant', t => {
  const extra = { lat: 50.08, lon: 14.44, air: 2, temperature: 16.4 };
  const days = weather => screen(t, { weather, extra }).all.filter(item => item.y === 906).map(item => item.text);
  const usual = days(homeAssistant(MORNING));

  const dates = homeAssistant(MORNING);
  for (const entry of dates.daily) entry.datetime = entry.datetime.slice(0, 10);
  assert.deepEqual(days(dates), usual, 'dates without a time');
  for (const hours of [-12, -14, -6]) { // local midnight, an hour off after a clock change, midnight UTC in America
    const shifted = homeAssistant(MORNING);
    for (const entry of shifted.daily) entry.datetime = new Date(Date.parse(entry.datetime) + hours * HOUR * 1000).toISOString();
    assert.deepEqual(days(shifted), usual, `${hours} hours from noon`);
  }

  const raining = homeAssistant(MORNING, { condition: 'rainy' });
  raining.hourly.shift(); // begins at the next hour
  for (const entry of raining.hourly) Object.assign(entry, { condition: 'rainy', precipitation: null });
  raining.hourly.push({ ...raining.hourly.at(-1), datetime: new Date((MORNING + 49 * HOUR) * 1000).toISOString() });
  assert.equal(screen(t, { weather: raining, extra }).last, 'Rain for the next 24 hours');

  const offline = screen(t, { now: MORNING + 30 * HOUR, fetched: MORNING, weather: homeAssistant(MORNING), extra });
  assert.ok(offline.says('Saturday'), 'saved data lasts while the Wi-Fi is off');

  const arctic = screen(t, { weather: homeAssistant(MORNING), extra: { ...extra, lat: 78.2, lon: 15.6 } });
  assertFits(arctic.all);
});

test('Home Assistant without a feels-like temperature or in Fahrenheit', t => {
  const bare = homeAssistant(MORNING, { feels_like: null });
  const { all } = screen(t, { weather: bare });
  assertFits(all);
  assert.ok(!all.some(item => item.text.startsWith('Feels')));
  const imperial = homeAssistant(MORNING, { temperature_unit: '°F', temperature: 61.5, feels_like: 59 });
  for (const entry of [...imperial.hourly, ...imperial.daily]) {
    entry.temperature = entry.temperature * 9 / 5 + 32;
    if (entry.templow !== undefined) entry.templow = entry.templow * 9 / 5 + 32;
  }
  assert.ok(screen(t, { weather: imperial }).says('Today 19°, tonight 10°'));
});

test('explains missing data and an unknown place', t => {
  const folder = temporary(t);
  const first = () => texts({ folder, now: MORNING })[0].text;
  assert.equal(first(), 'Weather could not be loaded');
  writeState(folder, { now: MORNING - 20 * DAY });
  assert.equal(first(), 'Weather could not be loaded', 'a forecast that has run out');
  fs.writeFileSync(path.join(folder, 'noplace'), 'Nowhere');
  assert.equal(first(), 'Location not found');
});

test('says so when the forecast has holes', t => {
  const folder = temporary(t);
  const change = weather => { weather.current.temperature_2m = null; };
  writeState(folder, { now: MORNING, weather: forecast(MORNING, { change }) });
  const { status, stderr } = main(['render', path.join(folder, 'x.pgm')], { folder, now: MORNING });
  assert.equal(status, 3);
  assert.match(stderr, /\.lua:\d+/);
  assert.equal(texts({ folder, now: MORNING }).at(-2).text, 'Weather could not be loaded');
});

test('draws again right after midnight', t => {
  const { folder, says } = screen(t, { now: EVENING, config: { REFRESH_MINUTES: '180' } });
  assert.equal(Number(fs.readFileSync(path.join(folder, 'midnight'))), at('2027-05-15T00:00', SUMMER) + 10);
  assert.ok(says('Updated 21:40, next at 0:00'));
});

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
        now, change, config: { LANGUAGE, CLOCK: day % 4 ? '24' : '12', UNITS: day % 4 ? 'metric' : 'imperial' },
        extra: { air: day % 6 + 1, ...(day % 2 && { temperature: cold ? -25.4 : 28.8 }) },
      });
      assertFits(all);
    }
  }
});

test('writes a portrait image for the screen, turned over when the panel is', t => {
  const folder = temporary(t);
  writeState(folder, { now: MORNING });
  const draw = ROTATE => {
    const file = path.join(folder, `${ROTATE}.pgm`);
    const { status, stderr } = main(['render', file], { folder, now: MORNING, config: { ROTATE } });
    assert.equal(status, 0, stderr);
    const image = fs.readFileSync(file);
    const header = 'P5\n1072 1448\n255\n';
    assert.equal(image.subarray(0, header.length).toString(), header);
    return image.subarray(header.length);
  };
  const right = draw('right');
  assert.equal(right.length, 1072 * 1448);
  assert.ok(draw('left').reverse().equals(right));
});

test('the footer can be turned off', t => {
  const folder = temporary(t);
  writeState(folder, { now: MORNING });
  const corner = FOOTER => { // the bottom right corner of the panel is the end of the first bytes in the last rows
    main(['render', path.join(folder, 'x.pgm')], { folder, now: MORNING, config: { FOOTER } });
    const image = fs.readFileSync(path.join(folder, 'x.pgm')).subarray(17);
    let ink = 0;
    for (let row = 1000; row < 1388; row++) for (let i = 18; i < 58; i++) if (image[row * 1072 + i] < 200) ink++;
    return ink;
  };
  assert.ok(corner('on') > 500);
  assert.equal(corner('off'), 0);
});

const WIND = { kind: 'wind', level: 1, from: at('2027-05-14T19:00', SUMMER), to: at('2027-05-15T13:00', SUMMER) - 1 };
const PRAGUE = { WARNINGS: 'czechia, Praha' };

test('an official warning takes the place of the sentence about rain', t => {
  const last = (warnings, options) => screen(t, { warnings, config: { ...PRAGUE, ...options?.config }, ...options }).all.slice(-2).map(item => item.text);
  assert.deepEqual(last([WIND]), ['Strong wind', 'today 19:00 – tomorrow 13:00']);
  assert.deepEqual(last([WIND], { config: { ...PRAGUE, LANGUAGE: 'cs' } }), ['Silný vítr', 'dnes od 19:00, zítra do 13:00']);
  assert.deepEqual(last([WIND], { config: { ...PRAGUE, CLOCK: '12' } }), ['Strong wind', 'today 7 PM – tomorrow 1 PM']);
  assert.deepEqual(last([WIND], { now: EVENING }), ['Strong wind', 'until tomorrow 13:00']);
  assert.deepEqual(last([WIND], { now: at('2027-05-15T08:00', SUMMER) }), ['Strong wind', 'until 13:00']);
  assert.deepEqual(last([{ ...WIND, to: at('2027-05-14T23:00', SUMMER) }]), ['Strong wind', 'today 19:00–23:00']);
  const red = { ...WIND, kind: 'storm', level: 3, from: MORNING - HOUR, to: MORNING + 2 * HOUR };
  assert.deepEqual(last([WIND, red]), ['Storms', 'until 12:12, extreme risk, 1 more']);
  assert.match(last([WIND], { battery: 9 })[1], /Battery 9%$/);

  const nothing = (warnings, options) => assert.match(last(warnings, options)[1], /No rain/);
  nothing([{ ...WIND, to: MORNING - 60 }]); // over
  nothing([{ ...WIND, from: MORNING + 30 * HOUR, to: MORNING + 40 * HOUR }]); // too far
  nothing([WIND], { config: { ...PRAGUE, SHOW_WARNINGS: 'off' } });
  nothing([WIND], { config: { WARNINGS: '' } });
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

test('the screen with details', t => {
  const pollen = { current: { birch_pollen: 120, grass_pollen: 3, olive_pollen: 0 } };
  const metric = screen(t, { page: 'details', details: details(MORNING), pollen, config: { LANGUAGE: 'cs' } });
  for (const text of ['Podrobné počasí', 'Srážky, celkem 3,5 mm', 'Sobota', '5, střední', '60 %', '1010 hPa, klesá', 'bříza, hodně', '72', 'Open-Meteo']) {
    assert.ok(metric.says(text), `${text} in ${metric.all.map(item => item.text)}`);
  }
  const imperial = screen(t, { page: 'details', details: details(MORNING), config: { UNITS: 'imperial', CLOCK: '12' } });
  for (const text of ['Precipitation: 0.14 in', 'Wind gusts in mph, black from 40', '45', '29.83 inHg, falling', '1 PM']) {
    assert.ok(imperial.says(text), `${text} in ${imperial.all.map(item => item.text)}`);
  }
  assert.ok(!imperial.says('Pollen'), 'no column without data');
  assert.ok(screen(t, { page: 'details' }).says('No weather details yet'));
});

test('this day in history', t => {
  const { all } = screen(t, { page: 'history' });
  assert.equal(all[0].text, 'May 14');
  const years = all.filter(item => item.style === 'title').slice(1).map(item => Number(item.text));
  assert.ok(years.length >= 5, String(years));
  assert.deepEqual(years, years.toSorted((a, b) => a - b));
  // Without a forecast it still knows the date, from the last one
  const folder = temporary(t);
  for (const [name, text] of [['screen', 'history'], ['offset', '7200']]) fs.writeFileSync(path.join(folder, name), text);
  assert.equal(texts({ folder, now: MORNING })[0].text, 'May 14');
});

test('details and history fit on every day of the year', t => {
  const folder = temporary(t);
  for (const LANGUAGE of ['en', 'cs']) for (let day = 0; day < 366; day++) {
    const now = at('2028-01-01T00:30', HOUR) + day * DAY + (day % 24) * HOUR;
    writeState(folder, { now });
    fs.writeFileSync(path.join(folder, 'screen'), 'history');
    const all = texts({ folder, now, config: { LANGUAGE } });
    assertFits(all);
    const events = all.filter(item => item.style === 'body');
    assert.ok(all.filter(item => item.style === 'title').length > 4, `few events on day ${day}`);
    assert.ok(Math.max(...events.map(item => item.y)) < 965);
    if (day % 12) continue;
    fs.writeFileSync(path.join(folder, 'screen'), 'details');
    fs.writeFileSync(path.join(folder, 'details.json'), JSON.stringify(details(now, { swing: day % 30, low: day % 50 - 30 })));
    fs.writeFileSync(path.join(folder, 'pollen.json'), JSON.stringify({ current: { mugwort_pollen: day } }));
    const imperial = day % 24 ? { UNITS: 'imperial', CLOCK: '12' } : {};
    assertFits(texts({ folder, now, config: { LANGUAGE, ...imperial } }));
  }
});

test('everybody chooses the screens', t => {
  const folder = temporary(t);
  const now = MORNING;
  writeState(folder, { now });
  const first = SCREENS => texts({ folder, now, config: { SCREENS } })[0].text;
  const turn = (direction, SCREENS) => main(['turn', direction], { folder, now, config: { SCREENS } }).status;
  assert.equal(first('weather, history'), 'Friday');
  assert.equal(turn('next', 'weather, history'), 0);
  assert.equal(first('weather, history'), 'May 14');
  assert.equal(first('weather'), 'Friday', 'a screen that is off is not drawn');
  assert.equal(turn('next', 'weather, history'), 0);
  assert.equal(first('weather, history'), 'Friday', 'around to the first one');
  assert.equal(turn('previous', 'weather, details, history'), 0);
  assert.equal(first('weather, details, history'), 'May 14');
  assert.equal(turn('next', 'weather'), 1);
  assert.equal(first('History, nonsense'), 'May 14');
  assert.equal(first('nonsense'), 'Friday');
});

test('the panel is drawn again when a warning ends', t => {
  const { folder } = screen(t, { warnings: [{ ...WIND, from: MORNING - HOUR, to: MORNING + HOUR }], config: PRAGUE });
  assert.equal(Number(fs.readFileSync(path.join(folder, 'midnight'))), MORNING + HOUR + 10);
});

test('details live with holes and say when they are old', t => {
  const data = details(MORNING);
  data.hourly.temperature_2m[12] = data.hourly.temperature_2m[13] = data.hourly.temperature_2m[20] = null;
  const { folder, says } = screen(t, { page: 'details', details: data });
  assert.ok(says('Next 36 hours'));
  fs.writeFileSync(path.join(folder, 'details_fetched'), String(MORNING - 2 * DAY));
  assert.ok(!texts({ folder, now: MORNING }).some(item => item.text === 'Next 36 hours'));
  data.hourly.temperature_2m.fill(null);
  assert.ok(screen(t, { page: 'details', details: data }).says('No weather details yet'));
});
