// Modules and books: what there is, and how they are packed for the Kindle.
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { BOOKS, MODULES, PANEL } from './project.mjs';

export const CATALOG = path.join(PANEL, 'catalog.lua');
const LANGUAGE_FILE = /-([a-z]{2})\.txt$/;

// A module with files for languages is packed once for each of them
export function items() {
  const list = [];
  for (const id of fs.readdirSync(MODULES).filter(name => /^[a-z]+$/.test(name)).sort()) {
    const folder = path.join(MODULES, id);
    const files = fs.readdirSync(folder).filter(file => !file.startsWith('.')).sort();
    const texts = fs.readFileSync(path.join(folder, 'texts.lua'), 'utf8');
    const name = Object.fromEntries([...texts.matchAll(/^ {2}([a-z]{2}) = \{\n\s+name = "([^"]+)"/gm)].map(match => match.slice(1, 3)));
    const languages = [...new Set(files.map(file => file.match(LANGUAGE_FILE)?.[1]).filter(Boolean))];
    for (const lang of languages.length ? languages : ['*']) {
      list.push({
        id, lang, name, path: `modules/${id}`,
        files: files.filter(file => (file.match(LANGUAGE_FILE)?.[1] ?? lang) === lang)
          .map(file => [`modules/${id}/${file}`, path.join(folder, file)]),
      });
    }
  }
  // short = the name for the list in the settings, when the whole title does not fit there
  const shelf = JSON.parse(fs.readFileSync(path.join(BOOKS, 'books.json'), 'utf8'));
  for (const { id, lang, short } of shelf) {
    const file = path.join(BOOKS, `${id}.txt`);
    list.push({ id, lang, book: true, name: short ?? fs.readFileSync(file, 'utf8').split('\n')[0], path: `books/${id}.txt`, files: [[`books/${id}.txt`, file]] });
  }
  return list;
}

export function sourceSum(item) {
  const hash = crypto.createHash('sha256');
  for (const [name, file] of item.files) hash.update(name + '\0').update(fs.readFileSync(file)).update('\0');
  return hash.digest('hex').slice(0, 16);
}

// A plain tar without dates and owners, so the same files always make the same archive
export function archive(item) {
  const blocks = [];
  for (const [name, file] of item.files) {
    const content = fs.readFileSync(file), header = Buffer.alloc(512);
    const write = (text, at) => header.write(text, at, 'latin1');
    write(name, 0);
    write('0000644\0' + '0000000\0' + '0000000\0', 100);
    write(content.length.toString(8).padStart(11, '0') + '\0' + '00000000000\0' + '        ' + '0', 124);
    write('ustar\x0000', 257);
    write(header.reduce((sum, byte) => sum + byte, 0).toString(8).padStart(6, '0') + '\0 ', 148);
    blocks.push(header, content, Buffer.alloc((512 - content.length % 512) % 512));
  }
  return zlib.gzipSync(Buffer.concat([...blocks, Buffer.alloc(1024)]), { level: 9 });
}

export function readCatalog() {
  if (!fs.existsSync(CATALOG)) return [];
  return [...fs.readFileSync(CATALOG, 'utf8').matchAll(/\{ id = [^]*?source = "\w+" \}/g)].map(([entry]) => {
    const value = key => entry.match(new RegExp(`\\b${key} = "?([^",]+)`))?.[1];
    return { ...Object.fromEntries(['id', 'lang', 'path', 'file', 'sum', 'source'].map(key => [key, value(key)])), size: Number(value('size')), book: entry.includes('book = true') };
  });
}
