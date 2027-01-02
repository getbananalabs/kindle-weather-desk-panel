// Do details and history fit on every day of the year.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import { assertFits } from './lib/fits.mjs';
import { temporary, texts } from './lib/panel.mjs';
import { at, DAY, details, HOUR, writeState } from './lib/sample.mjs';

for (const LANGUAGE of ['en', 'cs']) test(`details and history fit on every day of the year, ${LANGUAGE}`, t => {
  const folder = temporary(t);
  for (let day = 0; day < 366; day++) {
    const now = at('2028-01-01T00:30', HOUR) + day * DAY + (day % 24) * HOUR;
    writeState(folder, { now });
    fs.writeFileSync(path.join(folder, 'screen'), 'history');
    const all = texts({ folder, now, config: { LANGUAGE, BAR: day % 2 ? 'on' : 'off' } });
    assertFits(all);
    const events = all.filter(item => item.style === 'body');
    assert.ok(all.filter(item => item.style === 'title').length > 4, `few events on day ${day}`);
    assert.ok(Math.max(...events.map(item => item.y)) < 965 - 64 * (day % 2));
    if (day % 12) continue;
    fs.writeFileSync(path.join(folder, 'screen'), 'details');
    fs.writeFileSync(path.join(folder, 'details.json'), JSON.stringify(details(now, { swing: day % 30, low: day % 50 - 30 })));
    fs.writeFileSync(path.join(folder, 'pollen.json'), JSON.stringify({ current: { mugwort_pollen: day } }));
    const imperial = day % 24 ? { UNITS: 'imperial', CLOCK: '12' } : {};
    assertFits(texts({ folder, now, config: { LANGUAGE, BAR: day % 24 ? 'on' : 'off', ...imperial } }));
  }
});
