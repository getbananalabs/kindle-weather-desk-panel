// Collects battery readings from the log of the Kindle into one table.
import fs from 'node:fs';
import path from 'node:path';
import { RECEIVED } from './project.mjs';

const HEADER = 'time_utc,battery,charging,light,version';
const START = / start (?:release=\S* )?version=(\d+)/;
const READING = /^(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d) update=\S+ (?:light=([\w/+-]+) )?(?:lux=\d* )?battery=(\d+) charging=(\d)/;

export function parseBattery(log) {
  const rows = [];
  let build = '';
  for (const line of log.split('\n')) {
    build = line.match(START)?.[1] ?? build;
    const reading = line.match(READING);
    if (reading) rows.push([reading[1], reading[3], reading[4], reading[2] ?? '', build].join(','));
  }
  return rows;
}

// Adds new readings to received/battery.csv and returns all of them
export function keepBattery(log) {
  const file = path.join(RECEIVED, 'battery.csv');
  const known = fs.existsSync(file) ? fs.readFileSync(file, 'utf8').trim().split('\n').slice(1) : [];
  const time = row => row.slice(0, row.indexOf(','));
  const rows = new Map([...parseBattery(log), ...known].map(row => [time(row), row]));
  const sorted = [...rows.keys()].sort().map(key => rows.get(key));
  fs.mkdirSync(RECEIVED, { recursive: true });
  fs.writeFileSync(file, [HEADER, ...sorted].join('\n') + '\n');
  return sorted;
}
