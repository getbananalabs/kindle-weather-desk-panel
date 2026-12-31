// Creates the pair of keys for updates over Wi-Fi. Run once: npm run key
import { generateKeyPairSync } from 'node:crypto';
import fs from 'node:fs';
import { PRIVATE, PRIVATE_KEY, PUBLIC_KEY } from './lib/project.mjs';

if (fs.existsSync(PRIVATE_KEY)) {
  console.error(`${PRIVATE_KEY} already exists. The Kindle would stop accepting updates with a new key.`);
  process.exit(1);
}
const { privateKey, publicKey } = generateKeyPairSync('rsa', {
  modulusLength: 2048, // the Kindle checks it with OpenSSL 1.0.2
  privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
  publicKeyEncoding: { type: 'spki', format: 'pem' },
});
fs.mkdirSync(PRIVATE, { recursive: true, mode: 0o700 });
fs.writeFileSync(PRIVATE_KEY, privateKey, { mode: 0o600 });
fs.writeFileSync(PUBLIC_KEY, publicKey);
console.log(`Keep ${PRIVATE_KEY} to yourself.\nCopy ${PUBLIC_KEY} into the folder weatherpanel on the Kindle.`);
