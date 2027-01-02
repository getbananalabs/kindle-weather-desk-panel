// The whole panel in a pretend Kindle: real run.sh, update.sh and Lua, with pipes instead of the touch screen
// and small scripts instead of the programs of the Kindle.
import assert from 'node:assert/strict';
import { execFileSync, spawn } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { describe, test } from 'node:test';
import { setTimeout as sleep } from 'node:timers/promises';
import { fileURLToPath } from 'node:url';
import { fakeWeb, program } from './lib/bin.mjs';
import { assemble, configText, PANEL, temporary } from './lib/panel.mjs';
import { forecast, HOUR } from './lib/sample.mjs';

const TOOLS = fileURLToPath(new URL('../tools', import.meta.url));
const SHELL = ['/bin/dash', '/usr/bin/dash'].find(file => fs.existsSync(file)) ?? '/bin/sh'; // close to the shell of the Kindle
const UPPER = 104, LOWER = 109; // page sensors
const GEAR = [1363, 75], MIDDLE = [700, 500];

const read = file => fs.existsSync(file) ? fs.readFileSync(file, 'utf8') : '';
async function until(what, condition, seconds = 20) {
  for (let i = 0; i < seconds * 20; i++) {
    if (condition()) return;
    await sleep(50);
  }
  assert.fail(`${what} did not happen in ${seconds} s`);
}

class Kindle {
  constructor(t, config = {}) {
    this.root = temporary(null, 'panel-kindle-');
    this.home = path.join(this.root, 'us/weatherpanel');
    this.run = path.join(this.root, 'tmp');
    this.rotate = config.ROTATE ?? 'right';
    this.time = 100;
    assemble(this.home);
    fs.writeFileSync(path.join(this.home, 'config.txt'), configText({ LOCATION: 'Prague, CZ', BRIGHTNESS: '10', ...config }));

    const now = Math.floor(Date.now() / 1000);
    const web = fakeWeb(this.root, {
      forecast: forecast(now, { offset: HOUR }), air: { current: { european_aqi: 10 } },
      places: { results: [{ latitude: 50.08, longitude: 14.44, country_code: 'CZ' }] },
    });
    const bin = path.join(this.root, 'bin');
    program(bin, 'lipc-get-prop', `case "$2" in cmState) echo CONNECTED;; battLevel) echo 87;; flIntensity) cat '${this.root}/level';; alsLux) cat '${this.root}/lux';; *) echo 0;; esac`);
    fs.writeFileSync(path.join(this.root, 'level'), '7');
    fs.writeFileSync(path.join(this.root, 'lux'), '13');
    program(bin, 'lipc-set-prop', `echo "lipc-set-prop $*" >> '${this.root}/calls'
[ "$2" != flIntensity ] || echo "$3" > '${this.root}/level'`);
    for (const name of ['start', 'stop']) program(bin, name, `echo "${name} $*" >> '${this.root}/calls'`);
    program(bin, 'lipc-probe', 'exit 0');
    program(path.join(this.root, 'fbink'), 'fbink', `echo "$*" >> '${this.root}/shown'`);
    fs.symlinkSync(SHELL, path.join(bin, 'sh'));

    const input = path.join(this.root, 'input');
    fs.mkdirSync(input);
    this.pipes = {};
    for (const name of ['event1', 'event2', 'window']) {
      execFileSync('mkfifo', [path.join(input, name)]);
      this.pipes[name] = fs.openSync(path.join(input, name), fs.constants.O_RDWR);
    }
    this.env = {
      ...process.env, ...web.env, PANEL_HOME: this.home, PANEL_RUN: this.run, PANEL_INPUT: input,
      PANEL_WINDOW_TOUCHES: path.join(input, 'window'), PANEL_FBINK: path.join(this.root, 'fbink/fbink'),
    };
    t.after(async () => {
      if (this.running()) this.process.kill('SIGTERM');
      await this.ended?.catch(() => {});
      Object.values(this.pipes).forEach(pipe => fs.closeSync(pipe));
      fs.rmSync(this.root, { recursive: true, force: true }); // only after the panel has ended
    });
  }

  launch(env = {}) {
    this.process = spawn(SHELL, [path.join(this.home, 'run.sh')], { env: { ...this.env, ...env }, stdio: 'ignore' });
    this.ended = new Promise(resolve => this.process.once('exit', resolve));
  }
  async start(env) {
    const drawn = this.drawn();
    this.launch(env);
    await until('the first picture', () => this.drawn() > drawn);
    await sleep(300);
  }
  async stop() {
    this.process.kill('SIGTERM');
    await this.ended;
  }
  running() { return this.process && this.process.exitCode === null && this.process.signalCode === null; }

  log() { return read(path.join(this.home, 'log.txt')); }
  drawn() { return this.log().split(' update=').length - 1; }
  shown() { return read(path.join(this.root, 'shown')).trim().split('\n'); }
  calls() { return read(path.join(this.root, 'calls')); }
  settings() { return read(path.join(this.home, 'settings.txt')); }
  brightness() { return read(path.join(this.run, 'brightness')).trim(); }

  event(type, code, value) {
    const event = Buffer.alloc(16);
    event.writeUInt32LE(this.time, 0);
    event.writeUInt16LE(type, 8);
    event.writeUInt16LE(code, 10);
    event.writeInt32LE(value, 12);
    return event;
  }
  // x and y in landscape, to = where the finger goes. inWindow: the settings window is open and reads the touches
  touch([x, y], { hold = 0, inWindow = false, to } = {}) {
    const portrait = ([x, y]) => this.rotate === 'left' ? [y, 1447 - x] : [1071 - y, x];
    const [px, py] = portrait([x, y]);
    this.time += 5;
    const down = [this.event(3, 57, 1), this.event(3, 53, px), this.event(3, 54, py), this.event(0, 0, 0)];
    if (to) {
      const [qx, qy] = portrait(to);
      down.push(this.event(3, 53, qx), this.event(3, 54, qy), this.event(0, 0, 0));
    }
    this.time += hold;
    const bytes = Buffer.concat([...down, this.event(3, 57, -1)]);
    fs.writeSync(this.pipes.event1, bytes);
    if (inWindow) fs.writeSync(this.pipes.window, bytes);
  }
  async sensor(code, level) {
    fs.writeSync(this.pipes.event2, Buffer.concat([this.event(1, code, 1), this.event(1, code, 0)]));
    await until(`brightness ${level}`, () => this.brightness() === String(level));
  }
  async openSettings() {
    const before = this.shown().length;
    this.touch(GEAR);
    await until('the settings window', () => this.shown().slice(before).some(line => line.includes('modal.pgm')));
    await sleep(200);
  }
  async press(point) { // a button in the settings window
    const before = this.shown().length;
    this.touch(point, { inWindow: true });
    await until('the window to react', () => this.shown().length > before);
    await sleep(100);
  }
}

// A computer with its own copy of the panel and its own key
class Computer {
  constructor(kindle, port) {
    this.root = path.join(kindle.root, `computer-${port}`);
    this.source = path.join(this.root, 'weatherpanel');
    this.port = port;
    fs.cpSync(PANEL, this.source, { recursive: true });
    this.env = { ...process.env, PANEL_SOURCE: this.source, PANEL_PRIVATE: path.join(this.root, 'private'), PORT: port, HOST: '127.0.0.1' };
    execFileSync(process.execPath, [path.join(TOOLS, 'make-key.mjs')], { env: this.env });
  }
  change(file, text) { fs.appendFileSync(path.join(this.source, file), text); }
  giveKeyTo(kindle) { fs.copyFileSync(path.join(this.root, 'private/update.pem'), path.join(kindle.home, 'update.pem')); }
  async offer(t) {
    this.output = '';
    const sending = spawn(process.execPath, [path.join(TOOLS, 'send.mjs'), '1'], { env: this.env });
    sending.stdout.on('data', data => { this.output += data; });
    this.done = new Promise(resolve => sending.once('exit', resolve));
    t.after(() => sending.kill());
    this.stop = () => { sending.kill(); return this.done; };
    await until('the server', () => this.output.includes('waiting'));
  }
}
const build = kindle => read(path.join(kindle.home, 'version')).trim();

// Each test has its own Kindle, so they run at the same time
describe('a pretend Kindle', { concurrency: true }, () => {
  for (const ROTATE of ['right', 'left']) {
    test(`touch, page sensors and settings, turned to the ${ROTATE}`, async t => {
      const kindle = new Kindle(t, { ROTATE });
      await kindle.start();
      assert.match(kindle.calls(), /stop lab126_gui/);
      assert.equal(kindle.drawn(), 1);

      kindle.touch([700, 3]); // the hand on the page sensors
      const [brighter, dimmer] = ROTATE === 'left' ? [UPPER, LOWER] : [LOWER, UPPER];
      await kindle.sensor(brighter, 15);
      await kindle.sensor(brighter, 20);
      await kindle.sensor(dimmer, 15);
      assert.equal(kindle.drawn(), 1, 'the edge of the screen must not refresh the panel');

      await kindle.openSettings();
      await kindle.press([1180, 334]); // +
      assert.equal(kindle.brightness(), '20');
      await kindle.press([1050, 462]); // every 3 hours
      await kindle.press([700, 664]); // Čeština
      kindle.touch([1180, 94], { inWindow: true }); // close
      await until('the settings to be saved', () => kindle.settings().includes('LANGUAGE=cs'));
      assert.equal(kindle.settings(), 'BRIGHTNESS=20\nLANGUAGE=cs\nREFRESH_MINUTES=180\n');
      await until('the window to close', () => !fs.existsSync(path.join(kindle.run, 'modal')));
      await sleep(500);

      kindle.touch(MIDDLE);
      await until('a refresh', () => kindle.drawn() === 2);
      await sleep(300);
      await kindle.openSettings();
      kindle.touch([900, 775], { inWindow: true }); // exit
      await until('the end', () => !kindle.running());
      assert.match(kindle.calls(), /start lab126_gui\n$/);
      assert.doesNotMatch(kindle.log(), /failed/);
    });
  }

  for (const ROTATE of ['right', 'left']) {
    test(`a finger that moves sideways turns the screens, turned to the ${ROTATE}`, async t => {
      const kindle = new Kindle(t, { ROTATE, SCREENS: 'weather, history' });
      const current = () => read(path.join(kindle.run, 'state/screen'));
      const swipe = async (from, to, expected) => {
        const before = kindle.shown().length;
        kindle.touch(from, { to });
        await until(`the screen ${expected}`, () => current() === expected && kindle.shown().slice(before).some(line => line.includes('/panel.pgm')));
        await sleep(200);
      };
      await kindle.start();
      await swipe([1000, 500], [500, 540], 'history');
      await swipe([1000, 500], [500, 460], 'weather');
      await swipe([500, 500], [1000, 500], 'history');
      const before = kindle.shown().length; // the second one comes while the first is being drawn
      kindle.touch([1000, 500], { to: [500, 500] });
      await until('the first turn', () => kindle.shown().length > before);
      kindle.touch([1000, 500], { to: [500, 500] });
      await until('both turns', () => kindle.log().split('tap next').length === 5 && current() === 'history');
      await sleep(500);
      assert.equal(kindle.drawn(), 1, 'nothing is downloaded');

      await kindle.openSettings();
      await kindle.press([650, 564]); // choose the screens
      await kindle.press([1152, 604]); // history off
      await kindle.press([1152, 204]); // weather off is refused, it is the last one
      const closing = kindle.shown().length;
      kindle.touch([1180, 94], { inWindow: true });
      await until('the choice to be saved', () => kindle.settings().includes('SCREENS='));
      assert.match(kindle.settings(), /^SCREENS=weather$/m);
      await until('the window to close', () => !fs.existsSync(path.join(kindle.run, 'modal')));
      await until('the panel after the window', () => kindle.shown().slice(closing).some(line => line.includes('/panel.pgm')));
      await sleep(500);
      const shown = kindle.shown().length;
      kindle.touch([1000, 500], { to: [500, 500] });
      await until('the log', () => kindle.log().split('tap next').length === 6);
      await sleep(500);
      assert.equal(kindle.shown().length, shown, 'there is nowhere to go');
      assert.doesNotMatch(kindle.log(), /failed/);
    });
  }

  test('the bar and the menu take you to another screen', async t => {
    const kindle = new Kindle(t, { SCREENS: 'weather, picture, history, book' });
    const current = () => read(path.join(kindle.run, 'state/screen'));
    const tap = async (point, image, screen) => {
      const before = kindle.shown().length;
      kindle.touch(point);
      await until(`${image} after a tap`, () => kindle.shown().slice(before).some(line => line.includes(`/${image}.pgm`)));
      if (screen) await until(`the screen ${screen}`, () => current() === screen && kindle.shown().slice(before).some(line => line.includes('/panel.pgm')));
      await sleep(200);
    };
    await kindle.start({ PANEL_MENU_SECONDS: '2' });
    const pages = (...names) => until(`pages ahead: ${names}`, () => names.every(name => fs.existsSync(path.join(kindle.run, `ready/${name}.gz`))));
    await pages('weather', 'picture', 'history', 'book');
    const settings = kindle.settings();
    await tap([900, 1020], 'panel', 'history');
    await tap([500, 1020], 'panel', 'picture');
    assert.match(kindle.log(), /page history ready in [\d.]+s\n[^]*page picture ready in /);
    assert.equal(kindle.settings(), settings, 'a book that was only drawn ahead does not go on');
    await tap([700, 950], 'menu');
    await tap([700, 300], 'panel'); // next to the menu closes it
    await tap([700, 950], 'menu');
    const open = kindle.shown().length;
    await until('the menu to close by itself', () => kindle.shown().slice(open).some(line => line.includes('/panel.pgm')));
    await tap([700, 950], 'menu');
    await tap([1300, 960], 'panel', 'book');
    const place = () => kindle.settings().match(/short:(\d+)/)?.[1];
    await until('the place in the book', () => place());
    const page = place();
    await pages('ahead');
    await tap([1000, 500], 'panel', 'book');
    await until('the next page', () => place() !== page);
    assert.match(kindle.log(), /page book ready in [\d.]+s\n$/);
    const second = place();
    await tap([300, 500], 'busy', 'book'); // back, that one is drawn now
    await until('the page before', () => place() === page);
    await pages('ahead');
    await tap([1000, 500], 'panel', 'book');
    await until('the next page again', () => place() === second);
    await pages('ahead', 'book');
    assert.equal(kindle.drawn(), 1, 'nothing is downloaded');

    await tap([100, 1020], 'panel', 'weather');
    await tap([1300, 1020], 'panel', 'book');
    assert.equal(place(), second, 'the page that was left');
    await tap([100, 1020], 'panel', 'weather');
    await kindle.sensor(UPPER, 6);
    await tap([900, 1020], 'panel', 'history');
    await until('the brightness to stay', () => /BRIGHTNESS=6/.test(kindle.settings()) && /BOOK_PLACES=short/.test(kindle.settings()));
    await tap([100, 1020], 'panel', 'weather');
    await tap([700, 400], 'busy'); // a tap while the data is loading
    kindle.touch([900, 1020]);
    await until('the screen after loading', () => current() === 'history');
    assert.equal(kindle.drawn(), 2, 'not downloaded again');
    assert.doesNotMatch(kindle.log(), /failed/);
  });

  test('a tap waits for the page that is just being drawn', async t => {
    const kindle = new Kindle(t, { SCREENS: 'book' });
    const real = execFileSync(SHELL, ['-c', 'command -v lua'], { env: kindle.env, encoding: 'utf8' }).trim();
    program(path.join(kindle.root, 'bin'), 'lua', `case "$*" in *ready/page.pgm*) sleep 2;; esac\nexec '${real}' "$@"`);
    await kindle.start();
    const working = () => read(path.join(kindle.run, 'ready/working')).trim();
    for (let page = 1; page <= 2; page++) {
      await until('the next page being drawn', () => working() === 'ahead');
      kindle.touch([1000, 500]);
      await until('the next page', () => kindle.log().split('page book ready in').length - 1 === page);
    }
    assert.doesNotMatch(kindle.log(), /page book drawn|failed/);
  });

  test('the settings window closes by itself and a long touch ends the panel', async t => {
    const kindle = new Kindle(t);
    await kindle.start({ PANEL_WINDOW_TIMEOUT: '1' });
    await kindle.openSettings();
    await until('the window to close', () => !fs.existsSync(path.join(kindle.run, 'modal')), 8);
    await sleep(300);
    kindle.touch(MIDDLE, { hold: 3 });
    await until('the end', () => !kindle.running());
  });

  test('ends at once even with the settings window open', async t => {
    const kindle = new Kindle(t);
    await kindle.start();
    await kindle.openSettings();
    await Promise.race([kindle.stop(), sleep(8000)]);
    assert.ok(!kindle.running());
    assert.match(kindle.calls(), /start lab126_gui\n$/);
  });

  test('automatic brightness follows the light in the room', async t => {
    const kindle = new Kindle(t, { BRIGHTNESS: 'auto' });
    const level = () => read(path.join(kindle.root, 'level')).trim();
    const room = async (lux, expected) => {
      fs.writeFileSync(path.join(kindle.root, 'lux'), String(lux));
      await until(`level ${expected} at ${lux} lux`, () => level() === String(expected));
    };
    await kindle.start({ PANEL_LONGEST_NAP: '1' });
    assert.equal(level(), '9');
    await room(600, 18);
    await room(0, 2);
    for (const lux of [1, 2, 1, 0, 3, 2, 3]) { // no flicker in a dark room
      fs.writeFileSync(path.join(kindle.root, 'lux'), String(lux));
      await sleep(1100);
    }
    assert.ok(kindle.log().split('light ').length - 1 <= 6, kindle.log());
    await room(9, 9);
    fs.writeFileSync(path.join(kindle.root, 'lux'), '7'); // just below the limit
    await sleep(2500);
    assert.equal(level(), '9', 'no flicker around a limit');

    await kindle.sensor(LOWER, 'auto+1'); // 9 > 10
    await kindle.sensor(LOWER, 'auto+6'); // 10 > 15
    await until('the brighter light', () => level() === '15');
    await room(600, 24);
    await room(0, 8);
    await kindle.sensor(UPPER, 'auto+4'); // 8 > 6
    await room(9, 13);
    await kindle.stop();
    assert.equal(level(), '7', 'the light from before the panel');
    assert.equal(kindle.settings(), 'BRIGHTNESS=auto+4\n');

    await kindle.start({ PANEL_LONGEST_NAP: '1' });
    await until('the same light after a restart', () => level() === '13');
    await kindle.openSettings();
    await kindle.press([1180, 334]); // +
    assert.equal(kindle.brightness(), 'auto+6');
    await kindle.press([1050, 230]); // manual
    assert.equal(kindle.brightness(), '15');
    fs.rmSync(path.join(kindle.root, 'lux'));
    await kindle.press([800, 230]); // automatic, on a Kindle without the light sensor
    assert.equal(kindle.brightness(), 'auto');
    await kindle.press([1180, 334]);
    assert.match(kindle.brightness(), /^\d+$/);
  });

  test('the light goes off at night and a touch brings it back for a while', async t => {
    // Local time in the made-up weather is an hour ahead of UTC
    const clock = hours => new Date(Date.now() + (1 + hours) * HOUR * 1000).toISOString().slice(11, 16);
    const quick = { PANEL_LONGEST_NAP: '1', PANEL_LIT_SECONDS: '3' };
    for (const [BRIGHTNESS, lit] of [['10', '10'], ['auto', '9']]) {
      const kindle = new Kindle(t, { BRIGHTNESS, LIGHT_OFF_HOURS: `${clock(-1)}-${clock(1)}` });
      const level = () => read(path.join(kindle.root, 'level')).trim();
      await kindle.start(quick);
      await until('the light to go off', () => level() === '0');
      kindle.touch(MIDDLE);
      await until('the light to come back', () => level() === lit);
      await until('the light to go off again', () => level() === '0');
      await sleep(50);
      await kindle.sensor(LOWER, BRIGHTNESS === '10' ? 15 : 'auto+1');
      await until('the light to go off after the page sensors', () => level() === '0');
      assert.equal(kindle.brightness(), BRIGHTNESS === '10' ? '15' : 'auto+1', 'the chosen brightness stays');
      await kindle.stop();
      assert.equal(level(), '7', 'the light from before the panel');
    }

    const day = new Kindle(t, { LIGHT_OFF_HOURS: `${clock(1)}-${clock(-1)}` });
    await day.start({ ...quick, PANEL_LIT_SECONDS: '0' });
    await sleep(2500);
    assert.equal(read(path.join(day.root, 'level')).trim(), '10');
  });

  test('brightness from the page sensors survives a restart', async t => {
    const kindle = new Kindle(t, { WEATHER_SOURCE: 'home-assistant' });
    await kindle.start();
    assert.match(kindle.log(), /instead of Home Assistant: LOCAL_DATA_URL is empty\n/);
    await kindle.sensor(UPPER, 6);
    await kindle.stop();
    assert.equal(kindle.settings(), 'BRIGHTNESS=6\n');
    await kindle.start();
    assert.equal(kindle.brightness(), '6');
  });

  test('gives the Kindle back when the panel breaks or the touch screen goes away', async t => {
    const broken = new Kindle(t);
    // An error that ends the shell itself
    const script = path.join(broken.home, 'run.sh');
    fs.writeFileSync(script, read(script).replace('# --- Main loop', ': $((1 - ))'));
    broken.launch();
    await until('the end', () => !broken.running());
    assert.match(broken.calls(), /start lab126_gui\n$/);

    const deaf = new Kindle(t);
    const reader = path.join(deaf.home, 'touch.lua');
    fs.writeFileSync(reader, read(reader).replace('local next_event, down', 'error("lost") local next_event, down'));
    deaf.launch();
    await until('the end', () => !deaf.running());
    assert.match(deaf.log(), /touch screen failed: .*lost/);
    assert.match(deaf.calls(), /start lab126_gui\n$/);
  });

  test('does not touch a Kindle it cannot drive', async t => {
    const refused = async (reason, spoil) => {
      const kindle = new Kindle(t);
      spoil(kindle);
      kindle.launch();
      assert.equal(await kindle.ended, 1);
      assert.match(kindle.log(), new RegExp(`cannot start: ${reason}`));
      assert.doesNotMatch(kindle.calls(), /stop/);
    };
    await refused('fbink', kindle => fs.rmSync(path.join(kindle.root, 'fbink/fbink')));
    await refused('no touch', kindle => fs.rmSync(path.join(kindle.root, 'input/event1')));
  });

  test('installs a signed update over Wi-Fi and keeps settings, key and brightness', async t => {
    const kindle = new Kindle(t, { UPDATE_URL: 'http://127.0.0.1:8391' });
    const computer = new Computer(kindle, 8391);
    computer.giveKeyTo(kindle);
    fs.mkdirSync(path.join(kindle.home, 'modules/old'));
    fs.writeFileSync(path.join(kindle.home, 'modules/old/module.lua'), 'return { draw = function(p) p.gone() end }');
    fs.writeFileSync(path.join(kindle.home, 'modules/old/texts.lua'), 'return { en = { name = "Old" } }');
    fs.writeFileSync(path.join(kindle.home, 'sums'), `modules/old ${'1'.repeat(64)}\n`);
    await kindle.start();
    await kindle.sensor(UPPER, 6);

    computer.change('draw.lua', '-- a new version\n');
    await computer.offer(t);
    kindle.touch(MIDDLE);
    assert.equal(await computer.done, 0, computer.output);
    await until('the new version to draw', () => /start release=\S+ version=1 [^]*update=ok/.test(kindle.log()));
    assert.equal(build(kindle), '1');
    assert.match(read(path.join(kindle.home, 'draw.lua')), /a new version\n$/);
    assert.match(read(path.join(kindle.home, 'config.txt')), /UPDATE_URL/);
    assert.ok(fs.existsSync(path.join(kindle.home, 'update.pem')));
    assert.match(kindle.log(), /the screen old does not work in 1\n/);
    for (const name of ['modules/old/module.lua', 'modules/sky/module.lua', 'books/short.txt']) assert.ok(fs.existsSync(path.join(kindle.home, name)), name);
    assert.match(read(path.join(kindle.home, 'sums')), /^modules\/old 1+\n$/);
    assert.equal(kindle.brightness(), '6');
    assert.ok(kindle.running(), 'the same process goes on with the new version');
    await kindle.stop();
    assert.match(kindle.calls(), /flIntensity 7\n(.*\n)*.*start lab126_gui\n$/, 'the light from before the panel');
  });

  test('refuses updates with a foreign signature or a mistake inside', async t => {
    const kindle = new Kindle(t);
    assemble(kindle.run);
    fs.mkdirSync(path.join(kindle.run, 'state'));
    const update = computer => new Promise(resolve => {
      spawn(SHELL, [path.join(kindle.home, 'update.sh'), `http://127.0.0.1:${computer.port}`, kindle.home, kindle.run],
        { env: kindle.env, stdio: 'ignore' }).once('exit', resolve);
    });
    const refused = async (computer, reason) => {
      await computer.offer(t);
      assert.equal(await update(computer), 1);
      await computer.stop();
      assert.match(kindle.log().trim().split('\n').at(-1), new RegExp(`refused: ${reason}$`));
      assert.equal(build(kindle), '');
    };

    const mine = new Computer(kindle, 8392), foreign = new Computer(kindle, 8393);
    mine.giveKeyTo(kindle);
    await refused(foreign, 'signature');
    mine.change('screen.lua', 'end end\n');
    await refused(mine, 'screen.lua');
    fs.copyFileSync(path.join(PANEL, 'screen.lua'), path.join(mine.source, 'screen.lua'));
    mine.change('config.lua', '\n'); // correct Lua that fails when it draws
    fs.writeFileSync(path.join(mine.source, 'screen.lua'), 'return { render = function() error("broken") end }\n');
    await refused(mine, 'test of weather');
    fs.rmSync(path.join(kindle.home, 'update.pem'));
    assert.equal(await update(mine), 1, 'no key means no updates');
  });
});
