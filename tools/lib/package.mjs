// Builds the package that the Kindle downloads: weatherpanel/ with a build number and, if there is one,
// the config.txt for this Kindle.
import { execFileSync } from 'node:child_process';
import crypto from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { KINDLE_CONFIG, LAST_BUILD, PANEL } from './project.mjs';

// Files that belong to one Kindle or to the system of the computer
const SKIP = /(^|\/)(\._.*|\.DS_Store)$|^(version|config\.txt|settings\.txt|log\.txt|update\.pem)$/;

export function panelFiles() {
  return fs.readdirSync(PANEL, { recursive: true })
    .filter(file => !SKIP.test(file) && fs.statSync(path.join(PANEL, file)).isFile())
    .sort();
}

// A new number whenever something changed. The Kindle only accepts a higher one than it has.
export function nextBuild(files, config) {
  const hash = crypto.createHash('sha256');
  for (const file of files) hash.update(file + '\0').update(fs.readFileSync(path.join(PANEL, file)));
  if (config) hash.update(config);
  const sum = hash.digest('hex');
  const last = fs.existsSync(LAST_BUILD) ? JSON.parse(fs.readFileSync(LAST_BUILD, 'utf8')) : { build: 0 };
  if (last.sum === sum) return last.build;
  const build = last.build + 1;
  fs.writeFileSync(LAST_BUILD, JSON.stringify({ sum, build }) + '\n');
  return build;
}

// The Kindle has a higher number than this computer remembers, so the next one has to be above it
export function continueFrom(build) {
  fs.writeFileSync(LAST_BUILD, JSON.stringify({ build }) + '\n');
}

export function buildPackage() {
  const files = panelFiles();
  const config = fs.existsSync(KINDLE_CONFIG) ? fs.readFileSync(KINDLE_CONFIG) : null;
  const build = nextBuild(files, config);
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'panel-package-'));
  try {
    const copy = path.join(folder, 'weatherpanel');
    for (const file of files) {
      fs.mkdirSync(path.dirname(path.join(copy, file)), { recursive: true });
      fs.copyFileSync(path.join(PANEL, file), path.join(copy, file));
    }
    fs.writeFileSync(path.join(copy, 'version'), build + '\n');
    if (config) fs.writeFileSync(path.join(copy, 'config.txt'), config);
    const archive = path.join(folder, 'panel.tgz');
    execFileSync('tar', ['--format', 'ustar', '-czf', archive, '-C', folder, 'weatherpanel'],
      { env: { ...process.env, COPYFILE_DISABLE: '1' } }); // no ._ files from macOS
    return { build, archive: fs.readFileSync(archive), hasConfig: Boolean(config) };
  } finally {
    fs.rmSync(folder, { recursive: true, force: true });
  }
}
