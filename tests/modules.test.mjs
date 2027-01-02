// Modules: finding them, downloading, removing, the bar with buttons, and the screens normal and book.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import { archive, items, readCatalog, sourceSum } from '../tools/lib/modules.mjs';
import { fakeWeb } from './lib/bin.mjs';
import { assertFits } from './lib/fits.mjs';
import { assemble, BOOKS, LUA, main, MODULES, PANEL, temporary, texts } from './lib/panel.mjs';
import { at, DAY, forecast, HOUR, writeState } from './lib/sample.mjs';

const NOW = at('2027-01-14T14:10', HOUR);
const read = file => fs.existsSync(file) ? fs.readFileSync(file, 'utf8') : '';
const sha256 = data => crypto.createHash('sha256').update(data).digest('hex');

// --- What is released

test('the catalog agrees with the modules and books', () => {
  const catalog = readCatalog();
  const key = item => `${item.path} ${item.lang}`;
  assert.deepEqual(catalog.map(key), items().map(key));
  for (const item of items()) {
    const entry = catalog.find(one => key(one) === key(item));
    assert.equal(entry.source, sourceSum(item), `${key(item)} has changed: run npm run modules`);
    assert.match(entry.sum, /^[0-9a-f]{64}$/);
    assert.ok(entry.file.endsWith(`-${entry.sum.slice(0, 12)}.tgz`) && entry.size > 0);
  }
});

test('names of books fit in the settings next to the button that removes them', () => {
  const script = `package.path = '${PANEL}/?.lua;' .. package.path
    local canvas = require('draw')
    canvas.load('${PANEL}/assets')
    for _, item in ipairs(require('catalog')) do
      if item.book and canvas.fit(440, item.name, 'body', 'label') ~= 'body' then print(item.name) end end`;
  const { stdout, stderr } = spawnSync(LUA, ['-e', script], { encoding: 'utf8' });
  assert.equal(stdout + stderr, '');
});

test('every module has its texts in all languages and an icon', () => {
  for (const id of fs.readdirSync(MODULES).filter(name => !name.startsWith('.'))) {
    const code = `local t = assert(loadfile("${MODULES}/${id}/texts.lua"))()
      local function same(a, b, at) for k, v in pairs(a) do
        if b[k] == nil then print(at .. k) elseif type(v) == "table" then same(v, b[k], at .. k .. ".") end end end
      same(t.en, t.cs, "cs ") same(t.cs, t.en, "en ")`;
    assert.equal(spawnSync(LUA, ['-e', code], { encoding: 'utf8' }).stdout, '', id);
    let pixels = 0;
    for (const byte of fs.readFileSync(path.join(MODULES, id, 'icon'))) pixels += byte % 16 + 1;
    assert.equal(pixels, 48 * 48, `${id}/icon`);
  }
});

// --- A Kindle with the disk and the copy in memory

function kindle(t, { modules = [], catalog = [], web = {} } = {}) {
  const root = temporary(t), home = path.join(root, 'home'), run = path.join(root, 'run'), state = path.join(root, 'state');
  fs.mkdirSync(state);
  const entries = catalog.map(({ content, ...item }) => {
    const packed = Buffer.isBuffer(content) ? content : archive(item);
    fs.writeFileSync(path.join(root, item.file), packed);
    web[item.file] = packed;
    return { size: packed.length, sum: sha256(packed), ...item };
  });
  const net = fakeWeb(root, web);
  for (const folder of [home, run]) {
    fs.cpSync(PANEL, folder, { recursive: true });
    for (const id of modules) fs.cpSync(path.join(MODULES, id), path.join(folder, 'modules', id), { recursive: true });
    fs.writeFileSync(path.join(folder, 'catalog.lua'), `return {${entries.map(({ id, lang, path, file, size, sum, book }) =>
      `{ id = "${id}", lang = "${lang}", path = "${path}", file = "${file}", size = ${size}, sum = "${sum}", ${book ? 'book = true, name = "A Book"' : 'name = { en = "A Module" }'} }`).join(', ')}}`);
  }
  const env = { ...process.env, ...net.env, PANEL_HOME: home, PANEL_STATE: state, PANEL_CONFIG: path.join(root, 'config.txt'),
    PANEL_SETTINGS: path.join(root, 'settings.txt'), PANEL_NOW: String(NOW) };
  delete env.PANEL_MODULES;
  return {
    root, home, run, state, env, requests: net.requests, sums: () => read(path.join(home, 'sums')), log: () => read(path.join(home, 'log.txt')),
    settings: () => read(path.join(root, 'settings.txt')),
    has: name => [home, run].map(folder => fs.existsSync(path.join(folder, name))),
    lua: (...args) => spawnSync(LUA, [path.join(run, 'main.lua'), ...args], { env, encoding: 'utf8' }),
    shell: (...args) => spawnSync('sh', [path.join(run, 'module.sh'), ...args], { env, encoding: 'utf8' }).status,
    // Opens the settings and taps on places of the landscape screen
    tap(...points) {
      const event = (type, code, value) => {
        const b = Buffer.alloc(16);
        b.writeUInt16LE(type, 8); b.writeUInt16LE(code, 10); b.writeInt32LE(value, 12);
        return b;
      };
      fs.writeFileSync(path.join(root, 'touches'), Buffer.concat(points.flatMap(([x, y]) =>
        [event(3, 57, 1), event(3, 53, 1071 - y), event(3, 54, x), event(0, 0, 0), event(3, 57, -1)])));
      const result = spawnSync(LUA, [path.join(run, 'main.lua'), 'settings', path.join(root, 'touches'), '1363', '75', '2.0.0'], { env, encoding: 'utf8' });
      assert.equal(result.stderr, '');
      return read(path.join(run, 'result')).trim();
    },
  };
}
const DETAILS = { ...items().find(item => item.id === 'details'), file: 'details.tgz' };
const HISTORY = items().filter(item => item.id === 'history').map(item => ({ ...item, file: `history-${item.lang}.tgz` }));
const BOOK = { id: 'short', book: true, lang: 'en', path: 'books/short.txt', file: 'short.tgz', files: [['books/short.txt', path.join(BOOKS, 'short.txt')]] };
const SCREENS = [650, 564], OPTIONS = [950, 564], row = (i, x = 1000) => [x, 204 + (i - 1) * 80];

test('a module is downloaded in the settings, turned on and removed', t => {
  const panel = kindle(t, { catalog: [DETAILS] });
  assert.equal(panel.lua('list').stdout.trim(), 'weather');
  assert.equal(panel.tap(SCREENS, row(2)), 'refresh', 'it needs data of its own');
  assert.deepEqual(panel.has('modules/details/module.lua'), [true, true]);
  assert.match(panel.sums(), /^modules\/details [0-9a-f]{64}\n$/);
  assert.equal(panel.lua('list').stdout.trim(), 'weather details');
  assert.match(panel.requests()[0], /^https:\/\/github\.com\/getbananalabs\/.*\/modules\/details\.tgz$/);

  assert.equal(panel.tap(SCREENS, row(2, 1072)), 'redraw'); // off
  assert.equal(panel.settings(), 'SCREENS=weather\n');
  panel.tap(SCREENS, row(2, 794)); // remove
  assert.deepEqual(panel.has('modules/details'), [false, false]);
  assert.equal(panel.sums(), '');
  panel.tap(SCREENS, row(2)); // and again
  assert.equal(panel.settings(), 'SCREENS=weather, details\n');
});

test('a book is downloaded and chosen', t => {
  const panel = kindle(t, { modules: ['book'], catalog: [BOOK] });
  panel.tap(OPTIONS, row(4), row(1));
  assert.deepEqual(panel.has('books/short.txt'), [true, true]);
  assert.equal(panel.settings(), 'BOOK=short\n');
  fs.writeFileSync(path.join(panel.run, 'books/mine.txt'), 'My book\nMe\nIt begins.\n');
  panel.tap(OPTIONS, row(4), row(1)); // mine comes first
  assert.equal(panel.settings(), 'BOOK=mine\n');
});

test('books in every language are offered, those in the language of the panel first', t => {
  const czech = { ...BOOK, id: 'czech', lang: 'cs', path: 'books/czech.txt' }; // has another file inside, so it only fails
  const panel = kindle(t, { modules: ['book'], catalog: [czech, BOOK] });
  panel.tap(OPTIONS, row(4), row(2));
  assert.match(panel.log(), /add books\/czech\.txt failed/, 'the second one is Czech');
  panel.tap(OPTIONS, row(4), row(1));
  assert.deepEqual(panel.has('books/short.txt'), [true, true]);
  fs.writeFileSync(path.join(panel.root, 'config.txt'), 'LANGUAGE=cs\n');
  fs.rmSync(path.join(panel.run, 'books/short.txt'));
  panel.tap(OPTIONS, row(4), row(2)); // now the English one is the second
  assert.equal(panel.has('books/short.txt')[1], true);
});

test('a file with another fingerprint is never unpacked', t => {
  const panel = kindle(t, { catalog: [{ ...DETAILS, sum: 'a'.repeat(64) }] });
  panel.tap(SCREENS, row(2));
  assert.deepEqual(panel.has('modules/details'), [false, false]);
  assert.equal(panel.sums(), '');
  assert.match(panel.log(), /add modules\/details failed: fingerprint\n$/);
  assert.ok(!fs.existsSync(path.join(panel.run, 'module.new')));
});

test('a download that fails keeps what there was', t => {
  const panel = kindle(t, { modules: ['details'], catalog: [DETAILS] });
  assert.equal(panel.shell('add', 'modules/details', 'https://example.com/releases/download/modules/nothing.tgz', 'b'.repeat(64)), 1);
  assert.match(panel.log(), /failed: download\n$/);
  const broken = Buffer.from('not an archive');
  fs.writeFileSync(path.join(panel.root, 'web/broken.tgz'), broken);
  assert.equal(panel.shell('add', 'modules/details', 'https://example.com/releases/download/modules/broken.tgz', sha256(broken)), 1);
  assert.match(panel.log(), /failed: archive\n$/);
  assert.deepEqual(panel.has('modules/details/module.lua'), [true, true]);
});

test('only modules and books can be added or removed', t => {
  const panel = kindle(t, { modules: ['details'] });
  for (const wrong of ['', '/', 'modules', 'modules/', 'books/', 'books/x', 'modules/../assets', 'assets/sprites.bin', 'main.lua', 'modules//details']) {
    assert.equal(panel.shell('remove', wrong), 2, wrong);
  }
  assert.deepEqual(panel.has('modules/details/module.lua'), [true, true]);
  assert.deepEqual(panel.has('assets/sprites.bin'), [true, true]);
  fs.renameSync(panel.home, panel.home + '-away'); // a computer has the disk
  assert.equal(panel.shell('remove', 'modules/details'), 1);
  assert.ok(fs.existsSync(path.join(panel.run, 'modules/details')));
});

test('modules follow a new version of the panel and the chosen language', t => {
  const weather = { forecast: forecast(NOW, { offset: HOUR }), air: { current: { european_aqi: 10 } } };
  const panel = kindle(t, { catalog: HISTORY, web: weather });
  const config = language => fs.writeFileSync(path.join(panel.root, 'config.txt'), `LATITUDE=50\nLONGITUDE=14\nLANGUAGE=${language}\n`);
  config('en');
  panel.tap(SCREENS, row(2));
  assert.deepEqual(panel.has('modules/history/events-en.txt'), [true, true]);
  const fetch = () => { const result = panel.lua('fetch'); assert.equal(result.status, 0, result.stderr); return result.stdout; };
  assert.equal(fetch(), '', 'nothing to update');
  config('cs');
  assert.equal(fetch(), 'updated history\n');
  assert.deepEqual(panel.has('modules/history/events-cs.txt'), [true, true]);
  assert.deepEqual(panel.has('modules/history/events-en.txt'), [false, false]);
  for (const folder of [panel.home, panel.run]) fs.rmSync(path.join(folder, 'sums')); // copied from a computer
  config('en');
  assert.equal(fetch(), '', 'own modules are left alone');
});

test('a broken module spoils only its own screen', t => {
  const panel = kindle(t, { modules: ['sky'], web: { forecast: forecast(NOW, { offset: HOUR }), air: {} } });
  fs.mkdirSync(path.join(panel.run, 'modules/wrong'));
  fs.writeFileSync(path.join(panel.run, 'modules/wrong/module.lua'), 'return { draw = ');
  writeState(panel.state, { now: NOW });
  const draw = page => {
    fs.writeFileSync(path.join(panel.state, 'screen'), page);
    return panel.lua('render', path.join(panel.root, 'x.pgm')).status;
  };
  assert.equal(panel.lua('list').stdout.trim(), 'weather sky wrong');
  assert.deepEqual(['weather', 'sky', 'wrong'].map(draw), [0, 0, 3]);
});

// --- The bar and the menu

test('a tap on the bar goes to a screen', t => {
  for (const ROTATE of ['right', 'left']) {
    const folder = temporary(t), config = { SCREENS: 'weather, details, sky, picture', ROTATE };
    writeState(folder, { now: NOW });
    const current = () => read(path.join(folder, 'screen'));
    const tap = (x, y, ...open) => {
      const [px, py] = ROTATE === 'left' ? [y, 1447 - x] : [1071 - y, x];
      return main(['tap', String(px), String(py), ...open], { folder, now: NOW, config }).stdout.trim();
    };
    assert.equal(tap(700, 400), 'refresh');
    assert.equal(tap(100, 1020), 'refresh', 'the screen that is shown');
    assert.equal(tap(900, 970), 'draw bar3');
    assert.equal(current(), 'sky');
    assert.equal(tap(1440, 1040), 'draw bar4');
    assert.equal(current(), 'picture');
    assert.equal(tap(700, 400), 'refresh');
    assert.equal(tap(700, 1000), 'menu', 'a picture has a menu');
    assert.equal(current(), 'picture');
    assert.equal(tap(700, 300, 'open'), 'close');
    assert.equal(tap(1300, 960, 'open'), 'close');
    assert.equal(tap(100, 960, 'open'), 'draw busy');
    assert.equal(current(), 'weather');
    config.BAR = 'off';
    assert.equal(tap(900, 1020), 'refresh');
  }
});

test('names in the bar fit in every language, with two to seven screens', t => {
  const folder = temporary(t);
  writeState(folder, { now: NOW });
  const all = ['weather', 'details', 'normal', 'sky', 'picture', 'history', 'book'];
  for (const LANGUAGE of ['en', 'cs']) for (let count = 2; count <= 7; count++) {
    const names = texts({ folder, now: NOW, buttons: true, config: { LANGUAGE, SCREENS: all.slice(0, count).join(',') } });
    assert.equal(names.length, count, `${LANGUAGE} ${count}`);
    names.forEach((name, i) => assert.ok(name.left >= i * 1448 / count + 50 && name.right <= (i + 1) * 1448 / count - 4, name.text));
  }
});

// --- Compared with average

function climate(degrees = date => 10 + 10 * Math.cos((date.getUTCMonth() - 6) / 6 * Math.PI)) {
  const daily = { time: [], temperature_2m_max: [], temperature_2m_min: [] };
  for (let time = Date.UTC(1991, 0, 1); time < Date.UTC(2027, 0, 1); time += DAY * 1000) {
    const date = new Date(time), value = degrees(date);
    daily.time.push(date.toISOString().slice(0, 10));
    daily.temperature_2m_max.push(value + 3);
    daily.temperature_2m_min.push(value - 3);
  }
  return daily;
}
function week(today, high = 6, low = -1) {
  const time = Array.from({ length: 21 }, (_, i) => new Date((today + HOUR + (i - 14) * DAY) * 1000).toISOString().slice(0, 10));
  return { daily: { time, temperature_2m_max: time.map(() => high), temperature_2m_min: time.map(() => low) } };
}

test('compares today with the usual range and remembers the past', t => {
  const folder = temporary(t), daily = climate(date => date.getUTCFullYear() === 2023 && date.getUTCMonth() === 0 && date.getUTCDate() === 14 ? 13 : 0);
  const web = fakeWeb(folder, { forecast: forecast(NOW, { offset: HOUR }), air: {}, archive: { daily }, normal_days: week(NOW) });
  const home = path.join(folder, 'home');
  fs.mkdirSync(home);
  const config = { LATITUDE: '50.08', LONGITUDE: '14.44', SCREENS: 'weather, normal' };
  const fetch = () => main(['fetch'], { folder, now: NOW, config, env: { ...web.env, PANEL_HOME: home } });
  assert.equal(fetch().status, 0);
  assert.equal(fetch().stdout, '');
  assert.equal(web.requests().filter(url => url.includes('archive-api')).length, 1, 'the past is downloaded once');
  assert.match(web.requests().find(url => url.includes('archive-api')), /start_date=1991-01-01&end_date=2026-12-31/);
  assert.equal(read(path.join(home, 'keep/normals.txt')), read(path.join(folder, 'normals.txt')));
  fs.writeFileSync(path.join(folder, 'screen'), 'normal');
  const show = more => texts({ folder, now: NOW, config: { ...config, ...more } });
  const all = show();
  assertFits(all);
  for (const text of ['3° warmer than usual today', 'High 6°, usually 3°. Average of 1991–2020', '3° / −3°', '16°', '2023, since 1991', '−3°', 'Today', '1/2']) {
    assert.ok(all.some(item => item.text === text), `${text} in ${all.map(item => item.text)}`);
  }
  assert.ok(show({ UNITS: 'imperial' }).some(item => item.text === '6° warmer than usual today'));
  const length = all.find(item => /^\d+ h \d+ min$/.test(item.text)).text.match(/\d+/g).map(Number);
  assert.ok(Math.abs(length[0] * 60 + length[1] - 509) < 6, 'the length of January 14 in Prague');
  assert.ok(all.some(item => /^\+2[0-9] min since the solstice$/.test(item.text)));
  for (const [high, title] of [[3.2, 'Dnes je teplota obvyklá'], [-4, 'Dnes o 7° chladněji než obvykle']]) {
    fs.writeFileSync(path.join(folder, 'normal_days.json'), JSON.stringify(week(NOW, high, high - 5)));
    assert.equal(show({ LANGUAGE: 'cs' })[0].text, title);
  }
});

test('the comparison fits all year and waits for its data', t => {
  const folder = temporary(t);
  fs.writeFileSync(path.join(folder, 'screen'), 'normal');
  writeState(folder, { now: NOW });
  assert.equal(texts({ folder, now: NOW })[0].text, 'The comparison is not here yet');
  const web = fakeWeb(folder, { forecast: forecast(NOW), air: {}, archive: { daily: climate() }, normal_days: week(NOW) });
  main(['fetch'], { folder, now: NOW, config: { LATITUDE: '69.6', LONGITUDE: '18.9', SCREENS: 'normal' }, env: web.env });
  for (let day = 0; day < 365; day += 9) { // also where the sun does not rise or set
    const now = NOW + day * DAY, LANGUAGE = day % 2 ? 'cs' : 'en';
    const lat = day % 4 ? 69.6 : -77.8;
    writeState(folder, { now, extra: { lat, lon: 18.9 } });
    fs.writeFileSync(path.join(folder, 'normals.txt'), read(path.join(folder, 'normals.txt')).replace(/^\S+/, lat.toFixed(2)));
    const days = week(now, 31 - day % 60, 21 - day % 60);
    if (day % 5 === 0) days.daily.temperature_2m_max[3] = days.daily.temperature_2m_min[19] = null;
    fs.writeFileSync(path.join(folder, 'normal_days.json'), JSON.stringify(days));
    const all = texts({ folder, now, config: { LANGUAGE, BAR: day % 3 ? 'on' : 'off', UNITS: day % 2 ? 'metric' : 'imperial' } });
    assert.ok(all.length > 20, all[0].text);
    assertFits(all);
  }
});

// --- A page a day

const words = all => all.filter(item => item.style === 'body').sort((a, b) => (a.left >= 724) - (b.left >= 724) || a.y - b.y).map(item => item.text).join(' ');
function reader(t, file, content) {
  const folder = temporary(t), books = path.join(folder, 'books');
  fs.mkdirSync(books);
  if (content === undefined) fs.copyFileSync(path.join(BOOKS, file), path.join(books, file));
  else fs.writeFileSync(path.join(books, file), content);
  fs.writeFileSync(path.join(folder, 'screen'), 'book');
  fs.writeFileSync(path.join(folder, 'extra.json'), '{"lat":50,"lon":14}');
  fs.writeFileSync(path.join(folder, 'offset'), String(HOUR));
  const env = { PANEL_BOOKS: books };
  return {
    folder, books, place: () => read(path.join(folder, 'settings.txt')),
    show: (day = 0, config) => texts({ folder, now: NOW + day * DAY, env, config }),
    tap: x => assert.equal(main(['tap', String(1071 - 500), String(x)], { folder, now: NOW, env }).stdout, x >= 724 ? 'next busy\n' : 'redraw busy\n'),
  };
}

test('a book goes on by a page a day, whole and in both directions', t => {
  const { show, tap } = reader(t, 'short.txt');
  const first = show();
  assert.equal(first[0].text, 'Chapter 1');
  assert.equal(first[1].text, 'An Author, The Short Book');
  assert.deepEqual(show(), first, 'the same page all day');
  const pages = [first];
  for (let day = 1; day < 100; day++) {
    const page = show(day);
    assertFits(page);
    if (words(page) === words(pages.at(-1))) break;
    pages.push(page);
  }
  assert.ok(pages.length > 8 && pages.length < 60, String(pages.length));
  assert.equal(pages.at(-1).at(-1).text, 'The end. Choose another book in the settings.');
  const expected = read(path.join(BOOKS, 'short.txt')).split('\n').slice(2).filter(line => line && !/^[#*]/.test(line)).join(' ');
  assert.equal(pages.map(words).join(' ').replaceAll('* * * ', '').replaceAll(' * * *', ''), expected, 'nothing is lost or repeated');
  for (const page of pages) assert.match(words(page), /[.”*]$/, 'a page ends with a sentence');
  assert.ok(new Set(pages.map(page => page[0].text)).size === 4);

  const last = 99; // the same day as the last page
  for (const page of pages.toReversed().slice(1)) { tap(200); assert.equal(words(show(last)), words(page)); }
  tap(200);
  assert.equal(words(show(last)), words(first), 'nothing before the beginning');
  tap(1000);
  assert.equal(words(show(last)), words(pages[1]));
});

test('reads any text file', t => {
  const plenty = 'word '.repeat(3000).trim();
  const lines = 'This is the first line of a paragraph\r\nthat goes on here and\r\nends here.\r\n\r\nAnother one.';
  for (const content of ['', 'Title', 'Title\nAuthor', `Title\nAuthor\n${plenty}`, `\ufeffTitle\r\n\r\n${lines}`, 'T\nA\n' + 'x'.repeat(500), '# Only\n# Chapters\n# Here\n']) {
    const { show, tap } = reader(t, 'own-book_1.txt', content);
    for (let day = 0; day < 4; day++) assertFits(show(day));
    tap(200);
    show(3);
  }
  const long = reader(t, 'long.txt', 'T\nA\nSay something-to-make-it-better-and-nobler-than-it-was-before now.');
  assert.match(words(long.show()), /^Say something-to-make-it-better-and- nobler-than-it-was-before now\.$/);
  const { show } = reader(t, 'own.txt', `\ufeffTitle\r\nSomebody\r\n${lines}`);
  const all = show();
  assert.equal(all[0].text, 'Title');
  assert.equal(words(all), 'This is the first line of a paragraph that goes on here and ends here. Another one.');
});

test('says where to get a book, and remembers places in more of them', t => {
  const book = reader(t, 'a.txt', 'First\nA\n' + 'One sentence of the first book. '.repeat(300));
  fs.writeFileSync(path.join(book.books, 'b.txt'), 'Second\nB\n' + 'One sentence of the second book. '.repeat(300));
  book.show();
  book.tap(1000);
  const a = words(book.show());
  fs.appendFileSync(path.join(book.folder, 'settings.txt'), 'BOOK=b\n');
  assert.match(words(book.show()), /second book/);
  assert.match(book.place(), /^BOOK=b\nBOOK_PLACES=a:\d+:20270114 b:\d+:20270114\n$/);
  fs.writeFileSync(path.join(book.folder, 'settings.txt'), book.place().replace('BOOK=b', 'BOOK=a'));
  assert.equal(words(book.show()), a);
  fs.rmSync(book.books, { recursive: true });
  assert.equal(book.show()[0].text, 'No book yet');
});

// --- What a review found

test('screens named in the settings are downloaded after an update from version 1', t => {
  const weather = { forecast: forecast(NOW, { offset: HOUR }), air: {} };
  const panel = kindle(t, { catalog: [DETAILS, ...HISTORY], web: weather });
  fs.writeFileSync(path.join(panel.root, 'config.txt'), 'LATITUDE=50\nLONGITUDE=14\nLANGUAGE=cs\nSCREENS=weather, history, unknown\n');
  assert.equal(panel.lua('fetch').stdout, 'updated history\n');
  assert.deepEqual(panel.has('modules/history/events-cs.txt'), [true, true]);
  assert.deepEqual(panel.has('modules/details'), [false, false]);
});

test('a module that cannot be downloaded waits until the next day', t => {
  const panel = kindle(t, { catalog: [{ ...DETAILS, sum: 'a'.repeat(64) }, { ...HISTORY[0], sum: 'b'.repeat(64) }],
    web: { forecast: forecast(NOW, { offset: HOUR }), air: {} } });
  fs.writeFileSync(path.join(panel.root, 'config.txt'), 'LATITUDE=50\nLONGITUDE=14\nSCREENS=weather, details, history\n');
  const tries = () => panel.requests().filter(url => url.includes('/modules/')).length;
  assert.equal(panel.lua('fetch').status, 0);
  assert.equal(panel.lua('fetch').status, 0);
  assert.equal(tries(), 1, 'the first failure ends it');
  panel.env.PANEL_NOW = String(NOW + DAY + 60);
  panel.lua('fetch');
  assert.equal(tries(), 2);
});

test('damaged modules do not spoil other screens', t => {
  const panel = kindle(t, { modules: ['details', 'sky'] });
  writeState(panel.state, { now: NOW });
  const render = () => { const result = panel.lua('render', path.join(panel.root, 'x.pgm')); return [result.status, fs.statSync(path.join(panel.root, 'x.pgm')).size]; };
  const good = render();
  fs.writeFileSync(path.join(panel.run, 'modules/sky/icon'), 'xx');
  fs.writeFileSync(path.join(panel.run, 'modules/details/texts.lua'), 'return {}');
  assert.deepEqual(render(), good);
  assert.equal(panel.tap(SCREENS), 'close');
});

test('the settings never delete what cannot be downloaded again', t => {
  const panel = kindle(t, { modules: ['book', 'sky'] });
  fs.mkdirSync(path.join(panel.run, 'books'));
  for (const name of ['first', 'second']) fs.writeFileSync(path.join(panel.run, `books/${name}.txt`), 'T\nA\nText.\n');
  panel.tap(OPTIONS, row(4), row(2, 754));
  panel.tap(SCREENS, row(2, 1072), row(2, 794));
  assert.ok(fs.existsSync(path.join(panel.run, 'books/second.txt')));
  assert.ok(fs.existsSync(path.join(panel.run, 'modules/sky/module.lua')));
});

test('the comparison does not use the past of another place or a damaged file', t => {
  const folder = temporary(t), config = place => ({ LATITUDE: place, LONGITUDE: '14.44', SCREENS: 'normal' });
  const web = { forecast: forecast(NOW), air: {}, archive: { daily: climate() }, normal_days: week(NOW) };
  const fetch = place => main(['fetch'], { folder, now: NOW, config: config(place), env: fakeWeb(folder, web).env });
  const title = place => texts({ folder, now: NOW, config: config(place) })[0].text;
  fetch('50.08');
  assert.match(title('50.08'), /usual/);
  const whole = read(path.join(folder, 'normals.txt'));
  fs.writeFileSync(path.join(folder, 'normals.txt'), whole.slice(0, 5000));
  fetch('50.08');
  assert.equal(read(path.join(folder, 'normals.txt')), whole, 'downloaded again');
  web.archive = {};
  fetch('-33.87');
  assert.equal(title('-33.87'), 'The comparison is not here yet');
});

test('reads texts from elsewhere: wrapped lines, Windows-1250, strange beginnings', t => {
  const paragraphs = ['It was the best of times,\nit was the worst of times, in the year of\nOur Lord one thousand.', 'There were a king with a large jaw and a\nQueen with a plain face, on\nthe throne of England.'];
  const wrapped = reader(t, 'wrapped.txt', `Title\nAuthor\n\n${paragraphs.join('\n\n')}\n`).show();
  assert.equal(words(wrapped), paragraphs.join(' ').replaceAll('\n', ' '));
  assert.equal(wrapped.filter(item => item.style === 'body' && item.left > 90 && item.left < 110).length, 2, 'two paragraphs');

  const old = Buffer.from('50f8edb9e6b92e'.replace('b9e6b9', '9a65ef9e9d').replace('2e', '202e'), 'hex'); // Příšeďžť .
  assert.equal(words(reader(t, 'old.txt', Buffer.concat([Buffer.from('T\nA\n'), old])).show()), 'Příšeďžť .');

  assertFits(reader(t, 'tab.txt', 'T\nA\n\t\n\f\nText.\n').show());
  const started = Date.now();
  assertFits(reader(t, 'long.txt', `${'Long title '.repeat(2000)}\n${'x'.repeat(20000)}\nText.\n`).show());
  assert.ok(Date.now() - started < 2000, 'quickly');
});

test('another file does not change the chosen book, and a shorter one starts again', t => {
  const book = reader(t, 'm.txt', 'Mine\nA\n' + 'One sentence of my book. '.repeat(300));
  book.show();
  book.tap(1000);
  book.show();
  fs.writeFileSync(path.join(book.books, 'a.txt'), 'Another\nA\nAnother text.');
  assert.match(words(book.show()), /my book/);
  fs.writeFileSync(path.join(book.books, 'm.txt'), 'Mine\nA\nShort.');
  assert.equal(words(book.show()), 'Short.');
});
