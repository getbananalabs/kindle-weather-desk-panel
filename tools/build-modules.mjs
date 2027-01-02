// Packs the modules and books for the release "modules" and writes their list with fingerprints into
// kindle/weatherpanel/catalog.lua. Run after changing anything in modules or books: npm run modules
// The archives go into private/release. Their names contain the fingerprint, so older panels keep finding theirs:
// upload the new ones, never delete the old ones.
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { archive, CATALOG, items, readCatalog, sourceSum } from './lib/modules.mjs';
import { PRIVATE } from './lib/project.mjs';

const output = path.join(PRIVATE, 'release');
fs.mkdirSync(output, { recursive: true });
const known = new Map(readCatalog().map(item => [`${item.path} ${item.lang}`, item]));
const quote = text => JSON.stringify(text); // the same in Lua for these texts
let lines = '';
for (const item of items()) {
  const source = sourceSum(item);
  let { file, sum, size, source: before } = known.get(`${item.path} ${item.lang}`) ?? {};
  if (before !== source || !fs.existsSync(path.join(output, file))) {
    const packed = archive(item);
    sum = crypto.createHash('sha256').update(packed).digest('hex');
    size = packed.length;
    file = `${item.id}${item.lang === '*' || item.book ? '' : '-' + item.lang}-${sum.slice(0, 12)}.tgz`;
    fs.writeFileSync(path.join(output, file), packed);
    console.log(`${file}  ${(size / 1000).toFixed(1)} kB`);
  }
  const name = item.book ? quote(item.name) : `{ ${Object.entries(item.name).map(([language, text]) => `${language} = ${quote(text)}`).join(', ')} }`;
  lines += `  { id = ${quote(item.id)}, ${item.book ? 'book = true, ' : ''}lang = ${quote(item.lang)}, path = ${quote(item.path)}, name = ${name},\n` +
    `    file = ${quote(file)}, size = ${size},\n    sum = ${quote(sum)}, source = ${quote(source)} },\n`;
}
fs.writeFileSync(CATALOG, `-- What the panel can download. Made by tools/build-modules.mjs, do not edit.\nreturn {\n${lines}}\n`);
