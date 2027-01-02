// "This day in history" for modules/history/events-<language>.txt, lines: month and day, year, text.
//
// node tools/build-history.mjs collect [language ...]   candidates from Wikipedia into private/history/candidates
// node tools/build-history.mjs check [language ...]     what an editor chose, private/history/edited, into the module
//
// Somebody has to choose: a program picks a northern light on the day of a revolution.
import fs from 'node:fs';
import path from 'node:path';
import { LETTERS, STYLES } from './assets/styles.mjs';
import { MODULES, PRIVATE } from './lib/project.mjs';

const CACHE = path.join(PRIVATE, 'history');
const FEWEST = 5, MOST = 7, LONGEST = 125; // events in a day, characters in an event, which is two lines
const AGENT = { 'User-Agent': 'kindle-weather-desk-panel (github.com/getbananalabs/kindle-weather-desk-panel)' };
const MONTHS = {
  cs: ['leden', 'únor', 'březen', 'duben', 'květen', 'červen', 'červenec', 'srpen', 'září', 'říjen', 'listopad', 'prosinec'],
  en: ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'],
};
// Which part of the article to read, where the editors keep their own choice for the day,
// and the heading of the events at home, which go first
const ARTICLE = {
  cs: { title: (day, month) => `${day}. ${month}`, selected: 'Wikipedie:Vybraná výročí dne/', events: 'Události', home: 'Česko' },
  en: { title: (day, month) => `${month} ${day}`, selected: 'Wikipedia:On this day/', events: 'Events' },
};
const wait = ms => new Promise(resolve => setTimeout(resolve, ms));

// The source of many pages at once: { title: wikitext }
async function download(language, titles) {
  const pages = {};
  for (let i = 0; i < titles.length; i += 50) {
    const part = titles.slice(i, i + 50);
    const file = path.join(CACHE, `${language}-${part[0].replace(/[^\p{L}\d]+/gu, '-')}.json`);
    if (!fs.existsSync(file)) {
      const body = new URLSearchParams({
        action: 'query', prop: 'revisions', rvprop: 'content', rvslots: 'main', format: 'json', formatversion: '2', maxlag: '5', titles: part.join('|'),
      });
      for (let attempt = 1; ; attempt++) {
        const answer = await fetch(`https://${language}.wikipedia.org/w/api.php`, { method: 'POST', headers: AGENT, body });
        const text = await answer.text();
        if (answer.ok && JSON.parse(text).query) {
          fs.writeFileSync(file, text);
          break;
        }
        if (attempt === 5) throw new Error(`${answer.status} ${text.slice(0, 200)}`);
        await wait(Number(answer.headers.get('retry-after') ?? 5) * 1000);
      }
      await wait(1500);
    }
    for (const page of JSON.parse(fs.readFileSync(file, 'utf8')).query.pages) pages[page.title] = page.revisions?.[0].slots.main.content ?? '';
  }
  return pages;
}

// Wikitext to plain text
function plain(text) {
  text = text.replace(/<!--.*?-->/gs, '').replace(/<ref[^>]*\/>/g, '').replace(/<ref.*?<\/ref>/gs, '').replace(/&nbsp;|&#160;/g, ' ').replace(/&ndash;/g, '–');
  text = text.replace(/\{\{\s*(?:nowrap|nobr|lang\|\w+|USS|HMS|SS|MS)\s*\|([^{}|]*)\}\}/gi, '$1').replace(/\{\{\s*(?:snd|ndash|spaced ndash)\s*\}\}/gi, ' – ');
  for (let before; before !== text;) { before = text; text = text.replace(/\{\{[^{}]*\}\}/g, '\u0000'); } // a hole in the sentence
  return text.replace(/\[\[(?:Soubor|File|Image):[^\]]*\]\]/gi, '').replace(/\[\[(?:[^\]|]*\|)?([^\]]*)\]\]/g, '$1')
    .replace(/\[https?:\S+ ?([^\]]*)\]/g, '$1').replace(/'{2,}/g, '').replace(/<[^>]+>/g, '');
}

const known = new Set(LETTERS + (STYLES.body.extra ?? ''));
function tidy(text) {
  return text.replace(/\s+/g, ' ').replace(/\[\d+\]/g, '').replace(/[’‘]/g, "'").replace(/—/g, '–').replace(/…/g, '...')
    .replace(/ \((?:na obrázku|na snímku|pictured|[^)]*\bpictured|obrázek)\)/gi, '').trim();
}

// Bullet lists in the wikitext: [year, text, is it at home]. all = not only the chapter with events
function events(language, wikitext, all) {
  const { events: heading, home } = ARTICLE[language], list = [];
  let inside = all, section = '', year;
  for (const line of wikitext.replace(/<!--.*?-->/gs, '').split('\n')) {
    const title = line.match(/^(=+)\s*(.*?)\s*=+\s*$/);
    if (title) {
      if (title[1].length === 2) inside = all || title[2] === heading;
      section = title[2];
      year = undefined;
      continue;
    }
    const bullet = line.match(/^(\*+)\s*(.*)$/);
    if (!inside || !bullet) continue;
    const row = tidy(plain(bullet[2]));
    const found = row.match(/^(?:AD )?(\d{3,4})(?:\s*(?:[–:-]|–)\s*(.*))?$/);
    if (bullet[1].length === 1) year = found?.[1];
    const text = found ? found[2] ?? '' : bullet[1].length > 1 ? row : '';
    if (year && text && !text.includes('\u0000')) list.push([Number(year), text.replace(/^./, c => c.toUpperCase()), section === home]);
  }
  return list;
}

function daysOf(language) {
  const days = [];
  for (let month = 1; month <= 12; month++) for (let day = 1; day <= new Date(Date.UTC(2028, month, 0)).getUTCDate(); day++) {
    days.push({ month, id: `${String(month).padStart(2, '0')}${String(day).padStart(2, '0')}`, title: ARTICLE[language].title(day, MONTHS[language][month - 1]) });
  }
  return days;
}

// Lines: day, year, where it comes from (selected by Wikipedia, home, world), text
async function collect(language) {
  const days = daysOf(language), months = {};
  const pages = await download(language, days.flatMap(({ title }) => [title, ARTICLE[language].selected + title]));
  for (const { id, title, month } of days) {
    const rows = [
      ...events(language, pages[ARTICLE[language].selected + title] ?? '', true).map(([year, text]) => [year, 'selected', text]),
      ...events(language, pages[title] ?? '', false).map(([year, text, home]) => [year, home ? 'home' : 'world', text]),
    ].filter(([, , text]) => text.length >= 20 && text.length <= 300);
    // Articles name many events of small interest. An even sample of them is enough beside the better lists
    const world = rows.filter(row => row[1] === 'world'), step = Math.max(1, world.length / 14);
    const sample = new Set(Array.from({ length: 14 }, (_, i) => world[Math.floor(i * step)]));
    (months[month] ??= []).push(...rows.filter(row => row[1] !== 'world' || sample.has(row)).map(row => [id, ...row].join('\t')));
  }
  fs.mkdirSync(path.join(CACHE, 'candidates'), { recursive: true });
  for (const [month, lines] of Object.entries(months)) {
    fs.writeFileSync(path.join(CACHE, 'candidates', `${language}-${month.padStart(2, '0')}.txt`), lines.join('\n') + '\n');
  }
  console.log(`${language}: ${Object.values(months).flat().length} candidates`);
}

function check(language) {
  const read = (folder, month) => {
    const file = path.join(CACHE, folder, `${language}-${String(month).padStart(2, '0')}.txt`);
    return fs.existsSync(file) ? fs.readFileSync(file, 'utf8').split('\n').filter(Boolean).map(line => line.split('\t')) : [];
  };
  const chosen = [], known_years = new Set(), problems = [];
  for (let month = 1; month <= 12; month++) {
    for (const [id, year] of read('candidates', month)) known_years.add(`${id} ${year}`);
    chosen.push(...read('edited', month));
  }
  for (const row of chosen) {
    const [id, year, text] = row, where = `${id} ${year}`;
    if (row.length !== 3 || !/^\d{4}$/.test(id) || !/^\d{3,4}$/.test(year) || !text) problems.push(`${where}: not a line of three parts`);
    else if (!known_years.has(where)) problems.push(`${where}: not among the candidates`);
    else if (text.length > LONGEST) problems.push(`${where}: ${text.length} characters`);
    else if ([...text].some(char => !known.has(char))) problems.push(`${where}: letters that the panel does not have: ${[...text].filter(char => !known.has(char)).join('')}`);
    else if (!/[.!?“”"]$/.test(text)) problems.push(`${where}: no full stop`);
  }
  for (const { id } of daysOf(language)) {
    const count = chosen.filter(row => row[0] === id).length;
    if (count < FEWEST || count > MOST) problems.push(`${id}: ${count} events`);
  }
  if (problems.length) {
    console.error(`${language}: ${problems.length} problems\n${problems.join('\n')}`);
    process.exitCode = 1;
    return;
  }
  chosen.sort((a, b) => a[0].localeCompare(b[0]) || a[1] - b[1]);
  fs.writeFileSync(path.join(MODULES, 'history', `events-${language}.txt`), chosen.map(row => row.join('\t')).join('\n') + '\n');
  console.log(`${language}: ${chosen.length} events`);
}

const [command, ...languages] = process.argv.slice(2);
if (command !== 'collect' && command !== 'check') throw new Error('Say collect or check');
for (const language of languages.length ? languages : Object.keys(ARTICLE)) {
  if (command === 'collect') await collect(language);
  else check(language);
}
