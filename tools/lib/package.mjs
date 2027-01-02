// Builds the package that the Kindle downloads: weatherpanel/ with a build number and, if there is one,
// the config.txt for this Kindle.
import { execFileSync } from 'node:child_process';
import crypto from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { items, readCatalog, sourceSum } from './modules.mjs';
import { KINDLE_CONFIG, KINDLE_MODULES, LAST_BUILD, PANEL } from './project.mjs';

// Files that belong to one Kindle or to the system of the computer
const SKIP = /(^|\/)(\._.*|\.DS_Store)$|^(version|config\.txt|settings\.txt|log\.txt|update\.pem|sums)$|^(modules|books|keep)\//;

// Pairs: the name in the panel and the file on this computer
export function panelFiles() {
  return fs.readdirSync(PANEL, { recursive: true }).map(file => [file.replaceAll('\\', '/'), path.join(PANEL, file)])
    .filter(([name, file]) => !SKIP.test(name) && fs.statSync(file).isFile())
    .sort(([a], [b]) => a < b ? -1 : 1);
}

// Modules and books listed in private/modules.txt. The ones that are already on the Kindle stay there without that
function chosenItems() {
  if (!fs.existsSync(KINDLE_MODULES)) return [];
  const all = items();
  return fs.readFileSync(KINDLE_MODULES, 'utf8').split('\n').map(line => line.trim()).filter(Boolean).map(line => {
    const [id, lang] = line.split(/\s+/);
    return all.find(item => item.id === id && (!lang || item.lang === lang)) ?? (() => { throw new Error(`There is no module "${line}"`); })();
  });
}

// A new number and date whenever something changed. The Kindle only accepts a higher one than it has.
export function nextBuild(files, config) {
  const hash = crypto.createHash('sha256');
  for (const [name, file] of files) hash.update(name + '\0').update(fs.readFileSync(file));
  if (config) hash.update(config);
  const sum = hash.digest('hex');
  const last = fs.existsSync(LAST_BUILD) ? JSON.parse(fs.readFileSync(LAST_BUILD, 'utf8')) : { build: 0 };
  if (last.sum === sum && last.date) return last;
  const now = new Date(), two = number => String(number).padStart(2, '0');
  const next = { sum, build: last.build + 1, date: `${now.getFullYear()}-${two(now.getMonth() + 1)}-${two(now.getDate())}` };
  fs.writeFileSync(LAST_BUILD, JSON.stringify(next) + '\n');
  return next;
}

// The Kindle has a higher number than this computer remembers, so the next one has to be above it
export function continueFrom(build) {
  fs.writeFileSync(LAST_BUILD, JSON.stringify({ build }) + '\n');
}

export function buildPackage() {
  const chosen = chosenItems(), files = [...panelFiles(), ...chosen.flatMap(item => item.files)];
  const config = fs.existsSync(KINDLE_CONFIG) ? fs.readFileSync(KINDLE_CONFIG) : null;
  const { build, date } = nextBuild(files, config);
  // The same as released: the Kindle may update it from GitHub later
  const released = readCatalog();
  const sums = chosen.map(item => released.find(one => one.path === item.path && one.lang === item.lang && one.source === sourceSum(item)))
    .filter(Boolean).map(item => `${item.path} ${item.sum}\n`).join('');
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'panel-package-'));
  try {
    const copy = path.join(folder, 'weatherpanel');
    for (const [name, file] of files) {
      fs.mkdirSync(path.dirname(path.join(copy, name)), { recursive: true });
      fs.copyFileSync(file, path.join(copy, name));
    }
    fs.writeFileSync(path.join(copy, 'version'), build + '\n');
    const release = path.join(copy, 'release'); // the version and its date, here the day of the build
    fs.writeFileSync(release, `${fs.readFileSync(release, 'utf8').split(/\s/)[0]} ${date}\n`);
    if (sums) fs.writeFileSync(path.join(copy, 'sums'), sums);
    if (config) fs.writeFileSync(path.join(copy, 'config.txt'), config);
    const archive = path.join(folder, 'panel.tgz');
    execFileSync('tar', ['--format', 'ustar', '-czf', archive, '-C', folder, 'weatherpanel'],
      { env: { ...process.env, COPYFILE_DISABLE: '1' } }); // no ._ files from macOS
    return { build, archive: fs.readFileSync(archive), hasConfig: Boolean(config) };
  } finally {
    fs.rmSync(folder, { recursive: true, force: true });
  }
}
