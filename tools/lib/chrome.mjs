// Runs headless Chrome on one HTML page.
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const CHROME = process.env.CHROME || [
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/usr/bin/google-chrome',
  '/usr/bin/chromium',
].find(file => fs.existsSync(file));

export const dataUrl = (type, file) => `data:${type};base64,${fs.readFileSync(file).toString('base64')}`;

// Returns what Chrome prints. args such as --dump-dom or --screenshot=<file>
export function chrome(html, args) {
  if (!CHROME) throw new Error('Google Chrome was not found. Set CHROME to its path.');
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), 'panel-chrome-'));
  try {
    const page = path.join(folder, 'page.html');
    fs.writeFileSync(page, html);
    return execFileSync(CHROME, ['--headless=new', '--hide-scrollbars', `--user-data-dir=${folder}/profile`, ...args, `file://${page}`],
      { maxBuffer: 1 << 28, stdio: ['ignore', 'pipe', 'ignore'], timeout: 90_000, encoding: 'utf8' });
  } finally {
    fs.rmSync(folder, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
  }
}
