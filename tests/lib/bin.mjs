// Puts pretend programs into a folder that goes first in PATH.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const FAKE_CURL = fileURLToPath(new URL('fake-curl.mjs', import.meta.url));

export function program(folder, name, script) {
  fs.mkdirSync(folder, { recursive: true });
  fs.writeFileSync(path.join(folder, name), `#!/bin/sh\n${script}\n`, { mode: 0o755 });
}

export function fakeWeb(folder, answers) {
  const bin = path.join(folder, 'bin'), web = path.join(folder, 'web');
  fs.mkdirSync(web, { recursive: true });
  program(bin, 'curl', `exec '${process.execPath}' '${FAKE_CURL}' "$@"`);
  for (const [name, answer] of Object.entries(answers)) {
    if (answer === undefined) fs.rmSync(path.join(web, name), { force: true });
    else fs.writeFileSync(path.join(web, name), typeof answer === 'string' || Buffer.isBuffer(answer) ? answer : JSON.stringify(answer));
  }
  return {
    env: { PATH: `${bin}:${process.env.PATH}`, FAKE_WEB: web },
    requests: () => fs.existsSync(`${web}/requests`) ? fs.readFileSync(`${web}/requests`, 'utf8').trim().split('\n') : [],
  };
}
