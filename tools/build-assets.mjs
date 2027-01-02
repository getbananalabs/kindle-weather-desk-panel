// Turns the typeface, icons and footer into kindle/weatherpanel/assets/sprites.{idx,bin},
// and the icons of the modules into modules/<name>/icon.
// Run after changing anything in tools/assets: npm run build
// Needs Google Chrome or Chromium. Set CHROME to its path if it is not found.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { ICONS, TABS } from './assets/icons.mjs';
import { DIGITS, LETTERS, STYLES } from './assets/styles.mjs';
import { chrome, dataUrl } from './lib/chrome.mjs';

const assets = fileURLToPath(new URL('assets', import.meta.url));
const output = fileURLToPath(new URL('../kindle/weatherpanel/assets', import.meta.url));
const asset = (type, file) => dataUrl(type, path.join(assets, file));

const page = `<!doctype html><meta charset="utf-8">
<style>
  @font-face { font-family: Jost; font-weight: 100 900; src: url(${asset('font/woff2', 'Jost-latin.woff2')}) }
  @font-face { font-family: Jost; font-weight: 100 900; src: url(${asset('font/woff2', 'Jost-latin-ext.woff2')}); unicode-range: U+100-2FF }
</style>
<pre id="result"></pre>
<script>window.INPUT = ${JSON.stringify({
  STYLES, ICONS, TABS, LETTERS, DIGITS,
  HOUSE: asset('image/png', 'house.png'),
  BANANA: asset('image/svg+xml', 'banana.svg'),
}).replaceAll('<', '\\u003c')}</script>
<script>${fs.readFileSync(path.join(assets, 'page.js'), 'utf8')}</script>`;

const dom = chrome(page, ['--virtual-time-budget=20000', '--dump-dom']);
const result = JSON.parse(dom.match(/<pre id="result">(\{.*?\})<\/pre>/s)?.[1] ?? '{"error":"Chrome returned no result"}');
if (result.error) throw new Error(result.error);

const pixels = Buffer.from(result.pixels, 'base64');
fs.writeFileSync(path.join(output, 'sprites.idx'), result.index.join('\n') + '\n');
fs.writeFileSync(path.join(output, 'sprites.bin'), pixels);
for (const [name, icon] of Object.entries(result.tabs)) {
  fs.writeFileSync(fileURLToPath(new URL(`../modules/${name}/icon`, import.meta.url)), Buffer.from(icon, 'base64'));
}
console.log(`${result.index.length} entries, ${Math.round(pixels.length / 1000)} kB of pixels`);
