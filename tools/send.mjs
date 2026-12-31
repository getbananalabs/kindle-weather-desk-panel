// Offers the current panel to the Kindle over Wi-Fi and receives its log.
// Usage: npm run send [-- <minutes to wait>]. Then tap the panel, or wait for its next update.
import crypto from 'node:crypto';
import fs from 'node:fs';
import { keepBattery } from './lib/battery.mjs';
import { buildPackage, continueFrom } from './lib/package.mjs';
import { PRIVATE_KEY } from './lib/project.mjs';
import { serve } from './lib/server.mjs';

if (!fs.existsSync(PRIVATE_KEY)) {
  console.error('There is no key yet. Run "npm run key" first, see "Updates over Wi-Fi" in the README.');
  process.exit(2);
}
const { build, archive, hasConfig } = buildPackage();
const signature = crypto.sign('sha256', archive, fs.readFileSync(PRIVATE_KEY));

serve({
  files: { '/version': `${build}\n`, '/panel.tgz': archive, '/panel.sig': signature },
  minutes: Number(process.argv[2] || 90),
  greeting: `Build ${build}${hasConfig ? ' with your config.txt' : ''} is ready`,
  onLog(current, log) {
    keepBattery(log);
    if (current === build) return { message: `Done, the Kindle runs build ${build}`, code: 0 };
    if (current < build) return null;
    continueFrom(current);
    return { message: `Not sent: the Kindle already has build ${current}. Run the command again to send a higher one.`, code: 1 };
  },
});
