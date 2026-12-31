// Where the data comes from and what happens when some of it is missing.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import { fakeWeb } from './lib/bin.mjs';
import { main, temporary } from './lib/panel.mjs';
import { at, forecast, HOUR } from './lib/sample.mjs';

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
  const { status, stderr } = main(['fetch'], { folder, now: NOW, config, env: web.env });
  const extra = path.join(folder, 'extra.json');
  return {
    folder, status, stderr, requests: web.requests(),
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
