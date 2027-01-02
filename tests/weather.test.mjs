// Where the data comes from and what happens when some of it is missing.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import test from 'node:test';
import { fakeWeb } from './lib/bin.mjs';
import { main, temporary } from './lib/panel.mjs';
import { at, details, forecast, homeAssistant, HOUR } from './lib/sample.mjs';

const NOW = at('2027-05-14T10:12', 2 * HOUR);
const PLACES = {
  results: [
    { latitude: 1, longitude: 2, country_code: 'US' },
    { latitude: 50.08, longitude: 14.44, country_code: 'CZ' },
  ],
};
const WEB = { forecast: forecast(NOW), air: { current: { european_aqi: 45 } }, places: PLACES };

function fetchData(t, answers = WEB, config = {}, folder = temporary(t)) {
  const web = fakeWeb(folder, answers);
  const { status, stderr, stdout } = main(['fetch'], { folder, now: NOW, config, env: web.env });
  const extra = path.join(folder, 'extra.json');
  return {
    folder, status, stderr, stdout, requests: web.requests(),
    extra: fs.existsSync(extra) ? JSON.parse(fs.readFileSync(extra, 'utf8')) : null,
    exists: name => fs.existsSync(path.join(folder, name)),
  };
}

test('finds the town in the right country and remembers it', t => {
  const first = fetchData(t, WEB, { LOCATION: 'Prague, CZ' });
  assert.equal(first.status, 0, first.stderr);
  assert.deepEqual(first.extra, { lat: 50.08, lon: 14.44, air: 3 });
  assert.match(first.requests[0], /geocoding.*name=Prague$/);
  const second = fetchData(t, WEB, { LOCATION: 'Prague, CZ' }, first.folder);
  assert.equal(second.requests.filter(url => url.includes('geocoding')).length, 1);
});

test('a town with spaces, accents and quotes is safe in the address', t => {
  const { requests, status } = fetchData(t, WEB, { LOCATION: `Ústí "x" '; touch y, CZ` });
  assert.equal(status, 0);
  assert.match(requests[0], /name=%C3%9Ast%C3%AD%20%22x%22%20%27%3B%20touch%20y$/);
});

test('coordinates win over the town', t => {
  const { requests, extra } = fetchData(t, WEB, { LATITUDE: '48.2', LONGITUDE: '16.37' });
  assert.ok(!requests.some(url => url.includes('geocoding')));
  assert.equal(extra.lat, 48.2);
});

test('coordinates may have a decimal comma, and a mistake in them is not hidden', t => {
  assert.equal(fetchData(t, WEB, { LATITUDE: '48,2', LONGITUDE: '16,37' }).extra.lat, 48.2);
  for (const wrong of [{ LATITUDE: '48.2N', LONGITUDE: '16.37' }, { LATITUDE: '48.2' }, { LATITUDE: '120', LONGITUDE: '16' }]) {
    const { status, exists } = fetchData(t, WEB, wrong);
    assert.equal(status, 1);
    assert.ok(exists('noplace'));
  }
});

test('tells an unknown town from a lost connection', t => {
  const unknown = fetchData(t, { ...WEB, places: {} });
  assert.equal(unknown.status, 1);
  assert.ok(unknown.exists('noplace'));
  const offline = fetchData(t, {});
  assert.equal(offline.status, 1);
  assert.ok(!offline.exists('noplace'));
});

test('keeps the last forecast when a new one does not come', t => {
  const { folder } = fetchData(t);
  fs.rmSync(path.join(folder, 'web/forecast'));
  const { status, exists } = fetchData(t, {}, {}, folder);
  assert.equal(status, 1);
  assert.ok(exists('weather.json'));
});

test('air quality: own reading, then ThingSpeak, then the forecast', t => {
  const web = { ...WEB, thingspeak: { field3: '4', created_at: '2027-05-14T07:00:00Z' }, own: { eaqi: 2 } };
  const config = { THINGSPEAK_CHANNEL: '123', LOCAL_DATA_URL: 'http://own.test/panel.json' };
  assert.equal(fetchData(t, web, config).extra.air, 2);
  assert.equal(fetchData(t, { ...web, own: {} }, config).extra.air, 4);
  assert.equal(fetchData(t, { ...web, own: {}, thingspeak: {} }, config).extra.air, 3);
  const silent = { field3: '4', created_at: '2027-05-14T05:00:00Z' }; // more than three hours ago
  assert.equal(fetchData(t, { ...web, own: {}, thingspeak: silent }, config).extra.air, 3);
  assert.equal(fetchData(t, { forecast: WEB.forecast, places: PLACES }).extra.air, undefined);
});

test('own temperature is used only while it is fresh', t => {
  const config = { LOCAL_DATA_URL: 'http://own.test/panel.json' };
  const own = reading => fetchData(t, { ...WEB, own: reading }, config).extra;
  assert.equal(own({ temperature: 2.9, feels_like: '1.5', time: NOW - HOUR }).temperature, 2.9);
  assert.equal(own({ temperature: 2.9, feels_like: '1.5' }).feels, 1.5);
  assert.equal(own({ temperature: 2.9, time: NOW - 4 * HOUR }).temperature, undefined);
  assert.equal(own(2.9).temperature, undefined, 'a bare number is not an answer');
});

test('the whole forecast can come from Home Assistant', t => {
  const config = { LOCAL_DATA_URL: 'http://own.test/weather.json', WEATHER_SOURCE: 'home-assistant', LATITUDE: '50.08', LONGITUDE: '14.44', SCREENS: 'weather, sky, history' };
  const asked = own => {
    const result = fetchData(t, { ...WEB, own }, config);
    assert.equal(result.status, 0, result.stderr);
    return { ...result, openMeteo: result.requests.some(url => url.includes('//api.open-meteo')) };
  };
  const good = asked({ ...homeAssistant(NOW), eaqi: 1 });
  assert.ok(!good.openMeteo);
  assert.equal(good.stdout, '');
  assert.deepEqual(good.extra, { lat: 50.08, lon: 14.44, air: 1, temperature: 16.4, feels: 15.2 });
  assert.equal(good.requests.length, 1, 'nothing goes to the internet');

  for (const [own, reason] of [
    [homeAssistant(NOW, { time: NOW - 4 * HOUR }), 'the data is old'],
    [homeAssistant(NOW, { hours: 12 }), 'the hourly forecast has no'],
    [homeAssistant(NOW, { condition: 'unavailable' }), 'no current condition'],
    [{ temperature: 2.9 }, 'no hourly or daily forecast'],
    [undefined, 'nothing came'],
  ]) {
    const result = asked(own);
    assert.ok(result.openMeteo, 'Open-Meteo steps in');
    assert.match(result.stdout, new RegExp(`instead of Home Assistant: ${reason}`));
  }
});

test('downloads one picture a day and keeps the last one until then', t => {
  const picture = Buffer.concat([Buffer.from('P5\n1072 1448\n255\n'), Buffer.alloc(1072 * 1448, 7)]);
  const web = { ...WEB, picture: zlib.gzipSync(picture) };
  const pictures = result => result.requests.filter(url => url.includes('/pictures/'));
  const only = { SCREENS: 'weather, picture' };
  const first = fetchData(t, web, only);
  const day = () => fs.readFileSync(path.join(first.folder, 'picture_day'), 'utf8');
  assert.match(pictures(first)[0], /^https:.*\/0514\.pgm\.gz$/);
  assert.ok(fs.readFileSync(path.join(first.folder, 'picture.pgm')).equals(picture));
  assert.equal(pictures(fetchData(t, web, only, first.folder)).length, 1, 'not again on the same day');
  fs.writeFileSync(path.join(first.folder, 'picture_day'), '0513');
  for (const wrong of [undefined, web.picture.subarray(0, 900), zlib.gzipSync('an error page')]) {
    const { status, stdout } = fetchData(t, { ...WEB, picture: wrong }, only, first.folder);
    assert.equal(status, 0);
    assert.match(stdout, /picture for 0514/);
    assert.equal(day(), '0513');
  }
  assert.equal(pictures(fetchData(t, web, { SCREENS: 'weather, history' })).length, 0);
});

test('without the internet, it does not wait for every server', t => {
  const { status, requests } = fetchData(t, { own: homeAssistant(NOW) }, {
    LOCAL_DATA_URL: 'http://own.test/x.json', WEATHER_SOURCE: 'home-assistant', LATITUDE: '50.08', LONGITUDE: '14.44', WARNINGS: 'czechia, Praha',
  });
  assert.equal(status, 0, 'the weather from Home Assistant is enough');
  assert.ok(requests.length <= 4, requests.join('\n'));
});

test('reads times with a zone', t => {
  const folder = temporary(t);
  const own = homeAssistant(NOW);
  for (const entry of own.hourly) entry.datetime = new Date(Date.parse(entry.datetime) + 2 * HOUR * 1000).toISOString().replace('.000Z', '.123456+02:00');
  const config = { LOCAL_DATA_URL: 'http://own.test/weather.json', WEATHER_SOURCE: 'home-assistant', SCREENS: 'weather' };
  assert.equal(fetchData(t, { ...WEB, own }, config, folder).stdout, '');
});

test('reads the hours without light', t => {
  const hours = value => main(['get', 'LIGHT_OFF_HOURS'], { folder: temporary(t), config: { LIGHT_OFF_HOURS: value } }).stdout.trim();
  assert.equal(hours('01:00-06:00'), '60 360');
  assert.equal(hours('23:30 - 6:05'), '1410 365');
  for (const wrong of ['', '1-6', '06:00-06:00', '25:00-06:00', '01:75-06:00', 'night']) assert.equal(hours(wrong), '', wrong);
});

test('strange data from Home Assistant leads to Open-Meteo, never to an error', t => {
  const config = { LOCAL_DATA_URL: 'http://own.test/weather.json', WEATHER_SOURCE: 'home-assistant' };
  for (const strange of [
    { hourly: [1] }, { daily: [true] }, { daily: [] }, { utc_offset: 1e300 }, { utc_offset: 0.5 }, { hourly: 'x' },
    { condition: {} }, { daily: [{ datetime: {}, condition: [], temperature: {} }] },
  ]) {
    const { status, stdout, requests } = fetchData(t, { ...WEB, own: homeAssistant(NOW, strange) }, config);
    assert.equal(status, 0, JSON.stringify(strange));
    assert.match(stdout, /instead of Home Assistant: /);
    assert.ok(requests.some(url => url.includes('//api.open-meteo')));
  }
});

const entry = ({ title = 'Orange Wind Warning', area = 'Hlavní město Praha', from = '2027-05-14T17:00:00+00:00', to = '2027-05-15T10:59:59+00:00', status = 'Actual' }) => `<entry>
  <cap:areaDesc>${area}</cap:areaDesc><cap:expires>${to}</cap:expires><cap:onset>${from}</cap:onset><cap:message_type>Alert</cap:message_type>
  <cap:status>${status}</cap:status><author><name>meteoalarm.org</name></author><title>${title} issued for Czechia - ${area}</title></entry>`;
const feed = (...entries) => `<?xml version="1.0"?><feed>${entries.map(entry).join('')}</feed>`;

test('reads official warnings for one area', t => {
  const config = { WARNINGS: 'Czechia, Praha', LATITUDE: '50', LONGITUDE: '14' };
  const result = fetchData(t, { ...WEB, warnings: feed(
    {}, {}, { title: 'Yellow Snow-ice Warning' }, { title: 'Red Thunderstorm Warning', area: 'Středočeský kraj (Praha-východ, Kladno)' },
    { title: 'Red Fog Warning', status: 'Test' }, { title: 'Yellow High-temperature Warning', from: 'nonsense' },
    { title: 'Yellow Rain-flood Warning', area: 'Kraj (Kladno, Praha, Brno)' },
  ) }, config);
  const file = path.join(result.folder, 'warnings.json');
  const times = { from: at('2027-05-14T17:00', 0), to: at('2027-05-15T11:00', 0) - 1 };
  const expected = [{ kind: 'wind', level: 2, ...times }, { kind: 'snow', level: 1, ...times }, { kind: 'flood', level: 1, ...times }];
  assert.deepEqual(JSON.parse(fs.readFileSync(file, 'utf8')), expected);
  assert.ok(result.requests.includes('https://feeds.meteoalarm.org/feeds/meteoalarm-legacy-atom-czechia'));

  const lost = fetchData(t, { ...WEB, warnings: 'Service unavailable' }, config, result.folder);
  assert.equal(lost.status, 0, 'the weather does not need them');
  assert.match(lost.stdout, /no weather warnings/);
  assert.equal(JSON.parse(fs.readFileSync(file, 'utf8')).length, 3, 'the last ones stay');
  const cut = fetchData(t, { ...WEB, warnings: feed({}).slice(0, -7) }, config, result.folder);
  assert.match(cut.stdout, /not complete/);
  assert.equal(JSON.parse(fs.readFileSync(file, 'utf8')).length, 3, 'half of a feed changes nothing');
  const count = (area, WARNINGS) => {
    fetchData(t, { ...WEB, warnings: feed({ area }) }, { ...config, WARNINGS }, result.folder);
    return JSON.parse(fs.readFileSync(file, 'utf8')).length;
  };
  assert.equal(count('Kraj (Nový Jičín, Opava)', 'czechia, Jičín'), 0);
  assert.equal(count('Kraj (Opava, Jičín)', 'czechia, Jičín'), 1);
  fetchData(t, { ...WEB, warnings: feed() }, config, result.folder);
  assert.equal(fs.readFileSync(file, 'utf8'), '[]');

  const off = fetchData(t, WEB, { ...config, WARNINGS: '' });
  assert.ok(!off.requests.some(url => url.includes('meteoalarm')));
});

test('downloads details only for the screen that shows them', t => {
  const web = { ...WEB, details: details(NOW), pollen: { current: { birch_pollen: 3 } } };
  const on = fetchData(t, web);
  assert.ok(on.exists('details.json') && on.exists('pollen.json'));
  const off = fetchData(t, web, { SCREENS: 'weather, history' });
  assert.ok(!off.exists('details.json') && !off.requests.some(url => url.includes('wind_gusts')));
});
