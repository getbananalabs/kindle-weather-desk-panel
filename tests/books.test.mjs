// The books on offer: their form, their characters and a reading from the first page to the last.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import test from 'node:test';
import { BOOKS } from '../tools/lib/project.mjs';
import { PANEL } from './lib/panel.mjs';

const shelf = JSON.parse(fs.readFileSync(path.join(BOOKS, 'books.json'), 'utf8'));
const letters = {}; // code points of each style
let style;
for (const [kind, first] of fs.readFileSync(path.join(PANEL, 'assets/sprites.idx'), 'utf8').split('\n').map(line => line.split(' '))) {
  if (kind === 's') letters[style = first] = new Set();
  else if (kind === 'g') letters[style].add(Number(first));
}

test('books are complete and in the form the panel reads', () => {
  assert.deepEqual(fs.readdirSync(BOOKS).filter(file => file.endsWith('.txt')).sort(), shelf.map(({ id }) => `${id}.txt`).sort());
  for (const { id, lang } of shelf) {
    const text = fs.readFileSync(path.join(BOOKS, `${id}.txt`), 'utf8'), lines = text.split('\n');
    assert.match(lang, /^(cs|en)$/);
    assert.match(id, /^[a-z0-9-]+$/);
    assert.ok(text.endsWith('\n') && lines[2].startsWith('# '), id);
    for (const line of lines.slice(0, -1)) assert.ok(line && line === line.trim() && !/ {2}|[\t\r{}_<>\\—…]/.test(line), `${id}: ${line.slice(0, 80)}`);
  }
});

test('the typeface has every character of the books', () => {
  for (const { id } of shelf) {
    const lines = fs.readFileSync(path.join(BOOKS, `${id}.txt`), 'utf8').split('\n');
    const missing = (text, style) => [...new Set(text)].filter(char => char !== ' ' && !letters[style].has(char.codePointAt(0))).join('');
    assert.equal(missing(lines.slice(2).filter(line => !line.startsWith('# ')).join(''), 'body'), '', id);
    assert.equal(missing(lines[0] + lines[1] + ', ', 'label'), '', id);
    assert.equal(missing(lines[0] + lines.filter(line => line.startsWith('# ')).map(line => line.slice(2)).join(''), 'title'), '', id);
  }
});
