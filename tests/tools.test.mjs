// The tools for the computer.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';
import { PANEL, temporary } from './lib/panel.mjs';

const PRIVATE = temporary(null, 'panel-private-');
process.env.PANEL_PRIVATE = PRIVATE;
test.after(() => fs.rmSync(PRIVATE, { recursive: true, force: true }));
const { keepBattery, parseBattery } = await import('../tools/lib/battery.mjs');
const { continueFrom, nextBuild, panelFiles } = await import('../tools/lib/package.mjs');

const LOG = `version=3
2027-05-14 08:00:00 start release=1.0.0 version=3 power=awake refresh=60 battery=94
2027-05-14 08:00:09 update=ok light=6/6 battery=94 charging=0 fetch=3s draw=2s
2027-05-14 08:10:00 tap refresh 500 500
2027-05-14 08:10:08 update=nowifi light=auto+4/12 lux=40 battery=93 charging=1 fetch=30s draw=2s
`;

test('collects battery readings from the log, each of them once', () => {
  const rows = ['2027-05-14 08:00:09,94,0,6/6,3', '2027-05-14 08:10:08,93,1,auto+4/12,3'];
  assert.deepEqual(parseBattery(LOG), rows);
  keepBattery(LOG);
  assert.deepEqual(keepBattery(LOG), rows);
});

test('ignores a battery reading with something else hidden inside', () => {
  assert.deepEqual(parseBattery('2027-05-14 08:00:09 update=ok light=\x1b[31m6/6 battery=94 charging=0'), []);
});

test('a package never takes along files of one Kindle', () => {
  const files = panelFiles();
  assert.ok(files.includes('main.lua') && files.includes('release') && files.includes('assets/sprites.bin'));
  for (const name of ['config.txt', 'settings.txt', 'log.txt', 'version', 'update.pem']) assert.ok(!files.includes(name), name);
});

test('the build number grows only with a change', () => {
  const files = panelFiles();
  assert.equal(nextBuild(files, 'A=1'), 1);
  assert.equal(nextBuild(files, 'A=1'), 1);
  assert.equal(nextBuild(files, 'A=2'), 2);
  continueFrom(9); // the Kindle is ahead, for example after last-build.json was lost
  assert.equal(nextBuild(files, 'A=2'), 10);
});

test('an existing key is never replaced', () => {
  const tool = fileURLToPath(new URL('../tools/make-key.mjs', import.meta.url));
  const run = () => spawnSync(process.execPath, [tool], { env: process.env }).status;
  assert.equal(run(), 0);
  const key = path.join(PRIVATE, 'update-private.pem'), before = fs.readFileSync(key, 'utf8');
  assert.equal(fs.statSync(key).mode & 0o777, 0o600);
  assert.equal(run(), 1);
  assert.equal(fs.readFileSync(key, 'utf8'), before);
});

test('all places agree on the version', () => {
  const read = file => fs.readFileSync(new URL('../' + file, import.meta.url), 'utf8');
  const release = read('kindle/weatherpanel/release').trim();
  assert.equal(JSON.parse(read('package.json')).version, release);
  assert.ok(read('CHANGELOG.md').includes(`## ${release}\n`), `CHANGELOG.md has no entry for ${release}`);
});

test('every letter and icon unpacks to its size', () => {
  const index = fs.readFileSync(path.join(PANEL, 'assets/sprites.idx'), 'utf8');
  const packed = fs.readFileSync(path.join(PANEL, 'assets/sprites.bin'));
  let at = 0;
  for (const [, name, width, height, length] of index.matchAll(/^[gi] (\S+) (\d+) (\d+) (\d+)/gm)) {
    const end = at + Number(length);
    let pixels = 0;
    while (at < end) {
      const run = [0, 68, 255].includes(packed[at]); // black, the gray of small text, white
      pixels += run ? packed[at + 1] : 1;
      at += run ? 2 : 1;
    }
    assert.equal(at, end, name);
    assert.equal(pixels, width * height, name);
  }
  assert.equal(at, packed.length);
});
