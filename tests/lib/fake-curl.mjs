// A curl for the tests: never touches the internet. Answers come from the folder in FAKE_WEB, where a file
// called forecast, details, normal_days, archive, air, pollen, picture, places, thingspeak, own or warnings holds the answer. No file = no connection.
// Addresses on this computer go to the real curl.
import { appendFileSync, copyFileSync, existsSync } from 'node:fs';
import { spawnSync } from 'node:child_process';

const args = process.argv.slice(2);
const url = args.find(arg => arg.startsWith('http'));
if (url.startsWith('http://127.0.0.1')) {
  process.exit(spawnSync('/usr/bin/curl', args, { stdio: 'inherit' }).status);
}
const web = process.env.FAKE_WEB;
appendFileSync(`${web}/requests`, url + '\n');
const name = url.includes('/releases/download/modules/') ? url.split('/').pop() : [
  ['wind_gusts', 'details'], ['past_days=14', 'normal_days'], ['//archive-api', 'archive'], ['birch_pollen', 'pollen'], ['//feeds.meteoalarm', 'warnings'],
  ['/releases/download/pictures/', 'picture'],
  ['//api.open-meteo', 'forecast'], ['//air-quality-api', 'air'], ['//geocoding-api', 'places'],
  ['//api.thingspeak', 'thingspeak'], ['//own.test', 'own'],
].find(([part]) => url.includes(part))?.[1];
if (!name || !existsSync(`${web}/${name}`)) process.exit(6);
copyFileSync(`${web}/${name}`, args[args.indexOf('-o') + 1]);
