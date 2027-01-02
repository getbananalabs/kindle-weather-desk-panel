// The sky, the picture of the day and the morning line.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import { LUA, MODULES, PANEL, temporary, texts } from './lib/panel.mjs';
import { assertFits } from './lib/fits.mjs';
import { at, DAY, details, forecast, homeAssistant, HOUR, writeState } from './lib/sample.mjs';

const EVENING = at('2027-01-14T20:10', HOUR);

function screen(t, { now = EVENING, page, config, battery, ...state }) {
  const folder = temporary(t);
  writeState(folder, { now, weather: forecast(now, { offset: HOUR, sun: ['07:55', '16:25'] }), ...state });
  if (page) fs.writeFileSync(path.join(folder, 'screen'), page);
  const all = texts({ folder, now, config, battery });
  return { folder, all, says: text => all.some(item => item.text === text) };
}

const lua = code => {
  const { status, stdout, stderr } = spawnSync(LUA, ['-e', `package.path = ${JSON.stringify(`${PANEL}/?.lua;${MODULES}/sky/?.lua;`)} .. package.path ${code}`], { encoding: 'utf8' });
  assert.equal(status, 0, stderr);
  return stdout.trim();
};

// --- The morning line

// A night with one temperature and one kind of weather, seen at 8 PM
function night(degrees, code, change = () => {}) {
  const weather = forecast(EVENING, { offset: HOUR, sun: ['07:55', '16:25'] });
  const from = weather.hourly.time.indexOf('2027-01-14T18:00');
  for (let i = from; i < from + 18; i++) {
    weather.hourly.temperature_2m[i] = degrees;
    weather.hourly.weather_code[i] = code;
  }
  change(weather.hourly, from);
  return weather;
}
const line = (t, weather, options) => screen(t, { ...(weather && { weather }), ...options }).all.find(item => item.y === 165).text;

test('the evening says what to expect in the morning', t => {
  assert.equal(line(t, night(6, 3)), 'Tomorrow morning 6°, cloudy');
  assert.equal(line(t, night(-4, 0)), 'Tomorrow morning −4°, clear, frost on cars');
  assert.equal(line(t, night(-4, 3)), 'Tomorrow morning −4°, cloudy', 'no frost under clouds');
  assert.equal(line(t, night(-1, 66)), 'Tomorrow morning −1°, rain, ice, frost on cars');
  assert.equal(line(t, night(-2, 3, (hourly, from) => { hourly.precipitation[from + 3] = 1; })),
    'Tomorrow morning −2°, cloudy, ice, frost on cars', 'rain freezes');
  assert.equal(line(t, night(1, 73, hourly => hourly.snowfall.fill(1))), 'Tomorrow morning 1°, snow, frost on cars');
  assert.equal(line(t, night(6, 3, (hourly, from) => { hourly.weather_code[from + 14] = 61; })), 'Tomorrow morning 6°, rain');
  assert.equal(line(t, night(-4, 0), { config: { LANGUAGE: 'cs' } }), 'Zítra ráno −4°, jasno, škrábání auta');
});

test('the morning line is there only from the evening to dawn, and can be turned off', t => {
  const usual = 'Next hours';
  assert.equal(line(t, night(6, 3), { config: { SHOW_MORNING: 'off' } }), usual);
  assert.equal(line(t, undefined, { now: EVENING - 3 * HOUR }), usual);
  assert.match(line(t, undefined, { now: EVENING + 6 * HOUR }), /^This morning /);
  assert.equal(line(t, undefined, { now: EVENING + 10 * HOUR }), usual);
  const short = homeAssistant(EVENING, { offset: HOUR, hours: 27 });
  assert.match(line(t, short), /^Tomorrow morning /);
});

// --- The sky

test('planets, the sun and the moon are where NASA has them', () => {
  // JPL Horizons, apparent azimuth and altitude without refraction for 14.44 E, 50.08 N, at midnight UTC
  const SKY = JSON.parse(fs.readFileSync(new URL('lib/horizons.json', import.meta.url)));
  const answers = lua(`local P = require("planets") ${SKY.map(([name, time]) =>
    `print(P.where("${name}", ${time}, 50.08, 14.44))`).join(' ')}`).split('\n');
  SKY.forEach(([name, time, azimuth, altitude], i) => {
    const [a, h] = answers[i].split(/\s+/).map(Number);
    const sideways = Math.abs((a - azimuth + 540) % 360 - 180) * Math.cos(altitude * Math.PI / 180);
    assert.ok(Math.hypot(sideways, h - altitude) < .1, `${name} ${new Date(time * 1000).toISOString()}: ${a} ${h}`);
  });
});

test('knows full moons and eclipses', () => {
  const ask = code => lua(`local P = require("planets") ${code}`);
  const close = (time, iso, minutes) => assert.ok(Math.abs(time - Date.parse(iso) / 1000) < minutes * 60, `${new Date(time * 1000).toISOString()} is not ${iso}`);
  close(Number(ask('print(P.next_phase(1798761600, 180))')), '2027-01-22T12:17Z', 5);
  const eclipse = (from, lat, lon) => {
    const [kind, time, covered] = ask(`print(P.next_eclipse(${Date.parse(from) / 1000}, ${lat}, ${lon}, 40))`).split(/\s+/);
    return { kind, time: Number(time), covered: Number(covered) };
  };
  const prague = eclipse('2027-01-01', 50.08, 14.44);
  assert.equal(prague.kind, 'sun');
  assert.ok(prague.covered > .4 && prague.covered < .7);
  close(prague.time, '2027-08-02T09:17Z', 15);
  assert.ok(eclipse('2027-07-01', 25.7, 32.6).covered >= 1, 'total in Luxor');
  const total = eclipse('2028-12-01', 50.08, 14.44);
  assert.equal(total.kind, 'moon');
  assert.ok(total.covered > 1.1 && total.covered < 1.35);
  close(total.time, '2028-12-31T16:52Z', 10);
});

test('the sky says when planets can be seen and what comes next', t => {
  const { says, all } = screen(t, { page: 'sky' });
  for (const text of ["Tonight's sky", 'Jupiter', 'Full moon', 'January 22', 'Partial solar eclipse', 'August 2', 'Lyrid meteor shower', 'April 23']) {
    assert.ok(says(text), `${text} in ${all.map(item => item.text).join(', ')}`);
  }
  assert.ok(screen(t, { page: 'sky', config: { LANGUAGE: 'cs' } }).says('Částečné zatmění Slunce'));
});

test('an event stays in the list while it lasts', () => {
  const eclipse = (time, lat, lon) => lua(`print(require("planets").next_eclipse(${Date.parse(time) / 1000}, ${lat}, ${lon}, 30))`).split(/\s+/);
  const day = answer => new Date(Number(answer[1]) * 1000).toISOString().slice(0, 10);
  assert.equal(day(eclipse('2028-07-22T03:40Z', -33.9, 151.2)), '2028-07-22');
  assert.equal(day(eclipse('2028-12-31T17:20Z', 50.08, 14.44)), '2028-12-31');
  assert.equal(eclipse('2028-01-20T00:00Z', 37.4, -6)[0], 'annular', 'Seville');
});

test('the full moon is still there on its evening', t => {
  assert.ok(screen(t, { page: 'sky', now: at('2027-01-22T20:00', HOUR) }).says('January 22'));
});

test('the sky needs no forecast', t => {
  const folder = temporary(t);
  fs.writeFileSync(path.join(folder, 'extra.json'), '{"lat":50.08,"lon":14.44}');
  fs.writeFileSync(path.join(folder, 'offset'), String(HOUR));
  fs.writeFileSync(path.join(folder, 'screen'), 'sky');
  assert.ok(texts({ folder, now: EVENING }).some(item => item.text === 'Full moon'));
});

test('the sky fits all year and all over the world', t => {
  const folder = temporary(t);
  fs.writeFileSync(path.join(folder, 'screen'), 'sky');
  [[50.08, 14.44], [69.6, 18.9], [-33.9, 151.2], [1.3, 103.8], [-77.8, 166.7], [40.7, -74]].forEach(([lat, lon], place) => {
    for (let week = 0; week < 52; week += 4) {
      const now = at('2027-01-03T00:30', HOUR) + week * 7 * DAY + (week % 24) * HOUR;
      writeState(folder, { now, extra: { lat, lon } });
      const all = texts({ folder, now, config: week % 8 ? { LANGUAGE: 'cs' } : { CLOCK: '12' } });
      assertFits(all);
      assert.ok(all.some(item => ['Full moon', 'Úplněk'].includes(item.text)), `${place} ${week}`);
    }
  });
});

// --- The picture of the day

const PICTURE = Buffer.concat([Buffer.from('P5\n1072 1448\n255\n'), Buffer.alloc(1072 * 1448, 200)]);

test('the picture fills the screen and has its name under it', t => {
  const folder = temporary(t);
  writeState(folder, { now: EVENING });
  fs.writeFileSync(path.join(folder, 'screen'), 'picture');
  const draw = (config = {}) => texts({ folder, now: EVENING, config });
  assert.equal(draw()[0].text, "Today's picture is not here yet");
  fs.writeFileSync(path.join(folder, 'picture_day'), '0114');
  fs.writeFileSync(path.join(folder, 'picture.pgm'), PICTURE.subarray(0, 5000));
  assert.equal(draw()[0].text, "Today's picture is not here yet", 'a damaged file');
  fs.writeFileSync(path.join(folder, 'picture.pgm'), PICTURE);
  const all = draw();
  assert.ok(all.length === 3 || all.length === 4, 'title, author and one or two lines about it');
  assertFits(all);
  assert.equal(fs.readFileSync(path.join(folder, 'panel.pgm'))[20000], 200);
  assert.notEqual(draw({ LANGUAGE: 'cs' })[0].text, all[0].text);
});

test('warnings are only on the weather screen, low battery also over the picture', t => {
  const folder = temporary(t);
  writeState(folder, { now: EVENING });
  const files = { screen: 'picture', picture_day: '0114', 'picture.pgm': Buffer.concat([PICTURE.subarray(0, 17), Buffer.alloc(1072 * 1448, 20)]) };
  for (const [name, content] of Object.entries(files)) fs.writeFileSync(path.join(folder, name), content);
  const middle = () => { // the row through the middle of the box
    const pgm = fs.readFileSync(path.join(folder, 'panel.pgm'));
    return Array.from({ length: 200 }, (_, x) => pgm[17 + (80 + x) * 1072 + 1072 - 1 - 873]);
  };
  texts({ folder, now: EVENING, battery: 12 });
  assert.ok(Math.min(...middle()) < 20 && Math.max(...middle()) > 200, 'battery');
  fs.writeFileSync(path.join(folder, 'warnings.json'), JSON.stringify([{ kind: 'wind', level: 2, from: EVENING, to: EVENING + 9 * HOUR }]));
  const config = { WARNINGS: 'czechia, Praha' };
  const warned = texts({ folder, now: EVENING, config });
  assert.ok(middle().every(gray => gray === 20), 'the picture is not covered');
  assert.deepEqual(warned, texts({ folder, now: EVENING }));
  texts({ folder, now: EVENING, battery: 12, config });
  assert.ok(Math.min(...middle()) < 20 && Math.max(...middle()) > 200, 'battery during a warning');
  fs.writeFileSync(path.join(folder, 'details.json'), JSON.stringify(details(EVENING)));
  for (const page of ['weather', 'details', 'normal', 'sky', 'history', 'book']) {
    fs.writeFileSync(path.join(folder, 'screen'), page);
    assert.equal(texts({ folder, now: EVENING, config }).some(item => item.text === 'Strong wind'), page === 'weather', page);
  }
});

test('every day has a picture whose name fits, in both languages', () => {
  const days = Array.from({ length: 366 }, (_, i) => new Date(Date.UTC(2028, 0, 1 + i)).toISOString().slice(5, 10).replace('-', ''));
  for (const language of ['en', 'cs']) {
    const rows = fs.readFileSync(path.join(MODULES, `picture/captions-${language}.txt`), 'utf8').trim().split('\n');
    for (const row of rows) assert.match(row, /^\d{4}\t[^\t]+\t[^\t]*\t[^\t]+\t[^\t]+$/);
    assert.deepEqual(rows.map(row => row.slice(0, 4)), days);
    const index = fs.readFileSync(path.join(PANEL, 'assets/sprites.idx'), 'utf8').split('\ns label ')[1].split('\ns ')[0];
    const known = new Set([...index.matchAll(/^g (\d+) /gm)].map(match => Number(match[1])));
    for (const row of rows) for (const letter of row.replaceAll('\t', '')) assert.ok(known.has(letter.codePointAt(0)), `no "${letter}" for ${row}`);
    const wide = lua(`local canvas = require("draw") canvas.load("${PANEL}/assets")
      for line in io.lines("${MODULES}/picture/captions-${language}.txt") do
        local title, author, year, words = line:match("^%d+\\t([^\\t]*)\\t([^\\t]*)\\t([^\\t]*)\\t([^\\t]*)$")
        if canvas.width("label", title) + canvas.width("label", author .. ", " .. year) > 1288 or #canvas.wrap("label", words, 1328) > 2 then print(line) end
      end`);
    assert.equal(wide, '');
  }
});
