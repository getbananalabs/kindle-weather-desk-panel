// Draws the panel on this computer with made-up weather, without a Kindle: npm run preview
// Pictures go into the folder preview, or into the folder given as the first argument.
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { at, DAY, details, forecast, HOUR, rainIn, writeState } from '../tests/lib/sample.mjs';
import { chrome, dataUrl } from './lib/chrome.mjs';
import { landscapePng } from './lib/png.mjs';
import { BOOKS, MODULES, PANEL, ROOT } from './lib/project.mjs';

const output = path.resolve(process.argv[2] || path.join(ROOT, 'preview'));
const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'panel-preview-'));
const [RELEASE, DATE] = fs.readFileSync(path.join(PANEL, 'release'), 'utf8').trim().split(' ');
let now = at('2027-05-14T10:12', 2 * HOUR);

function lua(args, settings) {
  const config = path.join(folder, 'config.txt');
  fs.writeFileSync(config, settings);
  const { status, stderr } = spawnSync(process.env.LUA || 'lua', [path.join(folder, 'panel/main.lua'), ...args], {
    encoding: 'utf8',
    env: { ...process.env, PANEL_STATE: folder, PANEL_CONFIG: config, PANEL_SETTINGS: path.join(folder, 'none'), PANEL_NOW: String(now), PANEL_MODULES: MODULES, PANEL_BOOKS: BOOKS },
  });
  if (status !== 0) throw new Error(stderr || 'Lua was not found. Install it or set LUA to its path.');
}

function device(screen, file) {
  const html = fs.readFileSync(fileURLToPath(new URL('assets/device.html', import.meta.url)), 'utf8');
  chrome(html.replace('SCREEN', dataUrl('image/png', screen)),
    [`--screenshot=${file}`, '--window-size=1960,1420', '--default-background-color=00000000']);
}

try {
  fs.mkdirSync(output, { recursive: true });
  fs.cpSync(PANEL, path.join(folder, 'panel'), { recursive: true }); // the settings window writes next to itself
  fs.writeFileSync(path.join(folder, 'panel/brightness'), '10');
  writeState(folder, {
    now, weather: forecast(now, { change: rainIn([9, 10]) }), extra: { lat: 50.08, lon: 14.44, air: 2, temperature: 16.4 },
  });
  for (const [name, settings] of [['english', 'LANGUAGE=en\n'], ['czech', 'LANGUAGE=cs\n']]) {
    const image = path.join(folder, 'panel.pgm'), screen = path.join(output, `${name}.png`);
    lua(['render', image], settings);
    fs.writeFileSync(screen, landscapePng(fs.readFileSync(image)));
    device(screen, path.join(output, `kindle-${name}.png`));
  }
  const extra = { 'details.json': details(now), 'pollen.json': { current: { birch_pollen: 42, grass_pollen: 3 } },
    'warnings.json': [{ kind: 'wind', level: 2, from: now + 7 * HOUR, to: now + 20 * HOUR }] };
  for (const [name, content] of Object.entries(extra)) fs.writeFileSync(path.join(folder, name), JSON.stringify(content));
  for (const [name, page, settings] of [['details', 'details', ''], ['history', 'history', ''], ['warning', 'weather', 'WARNINGS=czechia, Praha\n']]) {
    const image = path.join(folder, 'panel.pgm');
    fs.writeFileSync(path.join(folder, 'screen'), page);
    lua(['render', image], `LANGUAGE=en\n${settings}`);
    fs.writeFileSync(path.join(output, `${name}.png`), landscapePng(fs.readFileSync(image)));
  }
  // Two weeks of a cool May against the usual range
  const time = Array.from({ length: 21 }, (_, i) => new Date((now + 2 * HOUR + (i - 14) * DAY) * 1000).toISOString().slice(0, 10));
  const high = time.map((_, i) => 17 + 5 * Math.sin(i / 3) + 2 * Math.cos(i * 2));
  fs.writeFileSync(path.join(folder, 'normal_days.json'), JSON.stringify({ daily: {
    time, temperature_2m_max: high, temperature_2m_min: high.map((degrees, i) => degrees - 9 - 2 * Math.cos(i)),
  } }));
  const usual = (day, middle, half) => (middle - half * Math.cos((day - 15) / 366 * 2 * Math.PI)).toFixed(2);
  fs.writeFileSync(path.join(folder, 'normals.txt'), '50.08 14.44 2026\n' + Array.from({ length: 366 }, (_, i) =>
    `${i + 1} ${usual(i, 13.5, 11)} ${usual(i, 5, 8)} 28.4 2012 -1.2 1995\n`).join(''));
  for (const [name, page, settings] of [['normal', 'normal', ''], ['book', 'book', 'BOOK=sherlock-holmes\n']]) {
    const image = path.join(folder, 'panel.pgm');
    fs.writeFileSync(path.join(folder, 'screen'), page);
    lua(['render', image], `LANGUAGE=en\n${settings}`);
    fs.writeFileSync(path.join(output, `${name}.png`), landscapePng(fs.readFileSync(image)));
  }
  // A winter evening with frozen rain
  now = at('2027-01-14T20:10', HOUR);
  const sun = ['07:55', '16:25'];
  writeState(folder, { now, extra: { lat: 50.08, lon: 14.44, air: 2 }, weather: forecast(now, { offset: HOUR, sun, change(weather, next) {
    weather.hourly.temperature_2m = weather.hourly.temperature_2m.map(degrees => degrees - 13);
    weather.hourly.weather_code[next + 9] = weather.hourly.weather_code[next + 10] = 66;
    weather.hourly.precipitation[next + 9] = weather.hourly.precipitation[next + 10] = .6;
    Object.assign(weather.current, { temperature_2m: -1, apparent_temperature: -4, weather_code: 3, is_day: 0 });
  } }) });
  for (const [name, page] of [['morning', 'weather'], ['sky', 'sky']]) {
    const image = path.join(folder, 'panel.pgm');
    fs.writeFileSync(path.join(folder, 'screen'), page);
    lua(['render', image], 'LANGUAGE=en\n');
    fs.writeFileSync(path.join(output, `${name}.png`), landscapePng(fs.readFileSync(image)));
  }
  lua(['settings', '/dev/null', '1363', '75', RELEASE, '94', '0', DATE], 'LANGUAGE=en\n');
  // The window is saved on its own, so put it over the panel
  const panel = fs.readFileSync(path.join(output, 'english.png')).toString('base64');
  fs.writeFileSync(path.join(folder, 'window.png'), landscapePng(fs.readFileSync(path.join(folder, 'modal.pgm'))));
  chrome(`<style>body{margin:0}img{position:absolute;left:0;top:0}img+img{left:244px;top:18px}</style>
    <img src="data:image/png;base64,${panel}"><img src="${dataUrl('image/png', path.join(folder, 'window.png'))}">`,
  [`--screenshot=${path.join(output, 'settings.png')}`, '--window-size=1448,1072']);
  console.log(`Pictures are in ${output}`);
} finally {
  fs.rmSync(folder, { recursive: true, force: true });
}
