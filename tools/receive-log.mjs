// Only receives the log of the Kindle, never sends a new version. Keeps every battery reading in
// private/received/battery.csv.
// Usage: npm run log [-- <minutes to wait>], or "node tools/receive-log.mjs import" to read the last log again.
import fs from 'node:fs';
import path from 'node:path';
import { keepBattery } from './lib/battery.mjs';
import { RECEIVED } from './lib/project.mjs';
import { serve } from './lib/server.mjs';

if (process.argv[2] === 'import') {
  const rows = keepBattery(fs.readFileSync(path.join(RECEIVED, 'log.txt'), 'utf8'));
  console.log(`${rows.length} readings`);
} else {
  serve({
    files: { '/version': '0\n' }, // nothing new, so the Kindle only hands over its log
    minutes: Number(process.argv[2] || 200),
    greeting: 'Ready for the log',
    onLog: (build, log) => ({ message: `Log received, last reading: ${keepBattery(log).at(-1) ?? 'none'}`, code: 0 }),
  });
}
