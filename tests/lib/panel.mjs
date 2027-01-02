// Runs the Lua part of the panel on this computer.
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const PANEL = fileURLToPath(new URL('../../kindle/weatherpanel', import.meta.url));
export const MODULES = fileURLToPath(new URL('../../modules', import.meta.url));
export const BOOKS = fileURLToPath(new URL('books', import.meta.url));
export const LUA = process.env.LUA || 'lua';
const TEXTS = fileURLToPath(new URL('texts.lua', import.meta.url));

// A panel with all modules and a book, as it is on a Kindle
export function assemble(folder) {
  fs.cpSync(PANEL, folder, { recursive: true });
  fs.cpSync(MODULES, path.join(folder, 'modules'), { recursive: true });
  fs.cpSync(BOOKS, path.join(folder, 'books'), { recursive: true });
}

export function temporary(t, name = 'panel-test-') {
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), name));
  t?.after(() => fs.rmSync(folder, { recursive: true, force: true }));
  return folder;
}

export const configText = values => Object.entries(values).map(([key, value]) => `${key}=${value}\n`).join('');

function run(script, args, { folder, now, config = {}, env = {} }) {
  const file = path.join(folder, 'config.txt');
  fs.writeFileSync(file, configText(config));
  return spawnSync(LUA, [script, ...args], {
    encoding: 'utf8',
    env: {
      ...process.env, PANEL_STATE: folder, PANEL_CONFIG: file, PANEL_NOW: now ? String(now) : '',
      PANEL_SETTINGS: path.join(folder, 'settings.txt'), PANEL_MODULES: MODULES, PANEL_BOOKS: BOOKS, ...env,
    },
  });
}

export const main = (args, options) => run(path.join(options.panel ?? PANEL, 'main.lua'), args, options);

// Every text on the screen: { style, left, right, y, text }. buttons = the names in the bar or in the menu instead
const BUTTONS = [1034, 1000];
export function texts(options) {
  const { status, stdout, stderr } = run(TEXTS, [PANEL, path.join(options.folder, 'panel.pgm'), options.battery ?? ''], options);
  if (status !== 0) throw new Error(stderr);
  return stdout.trim().split('\n').map(line => {
    const [style, left, right, y, text] = line.split('\t');
    return { style, left: Number(left), right: Number(right), y: Number(y), text };
  }).filter(item => BUTTONS.includes(item.y) === Boolean(options.buttons));
}
