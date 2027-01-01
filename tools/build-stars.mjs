// Prepares the stars and the figures of constellations for the screen with the sky: kindle/weatherpanel/assets/stars.txt
// node tools/build-stars.mjs <file>   the file = Bright Star Catalogue from HEASARC, columns hr|alt_name|ra|dec|vmag:
// https://heasarc.gsfc.nasa.gov/xamin/vo/tap/sync?REQUEST=doQuery&LANG=ADQL&FORMAT=text&QUERY=SELECT hr,alt_name,ra,dec,vmag FROM bsc5p WHERE vmag<5
import fs from 'node:fs';
import path from 'node:path';
import { PANEL } from './lib/project.mjs';

const FAINTEST = 3.6; // of the stars outside the figures

// Lines between stars with their Greek letters
const FIGURES = {
  orion: ['Ori', 'Alp Gam Del Eps Zet Alp', 'Gam Bet', 'Del Bet', 'Zet Kap Bet'],
  bear: ['UMa', 'Eta Zet Eps Del Gam Bet Alp Del'],
  little_bear: ['UMi', 'Alp Del Eps Zet Bet Gam Eta Zet'],
  cassiopeia: ['Cas', 'Eps Del Gam Alp Bet'],
  leo: ['Leo', 'Eps Mu Zet Gam Eta Alp', 'Gam Del Bet The Alp', 'Del The'],
  gemini: ['Gem', 'Alp Eps Mu', 'Alp Bet Del Zet Gam'],
  taurus: ['Tau', 'Bet Eps Gam Alp Zet', 'Gam Lam'],
  auriga: ['Aur', 'Alp Bet The Iot Alp'],
  great_dog: ['CMa', 'Alp Bet', 'Alp Omi2 Del Eta', 'Del Eps'],
  bootes: ['Boo', 'Alp Eps Del Bet Gam Rho Alp Eta'],
  virgo: ['Vir', 'Alp Gam Eta Bet', 'Gam Del Eps'],
  scorpius: ['Sco', 'Bet Del Pi', 'Del Sig Alp Tau Eps', 'Eps Zet2 Eta The Iot1 Kap Lam'],
  sagittarius: ['Sgr', 'Gam2 Del Eps Gam2', 'Del Lam Phi Del', 'Phi Sig Tau Zet Phi', 'Zet Eps'],
  lyra: ['Lyr', 'Alp Zet1 Bet Gam Del2 Zet1'],
  cygnus: ['Cyg', 'Alp Gam Eta Bet1', 'Del Gam Eps Zet'],
  aquila: ['Aql', 'Gam Alp Bet', 'Alp Del Lam', 'Del Zet'],
  pegasus: ['Peg', 'Alp Bet', 'Alp Gam', 'Alp Zet The Eps'],
  andromeda: ['And', 'Alp Del Bet Gam1'],
  perseus: ['Per', 'Gam Alp Del Eps Zet', 'Alp Bet'],
  aries: ['Ari', 'Alp Bet Gam'],
  hercules: ['Her', 'Eta Zet Eps Pi Eta', 'Zet Bet', 'Eps Del'],
  corona: ['CrB', 'The Bet Alp Gam Del Eps'],
  corvus: ['Crv', 'Gam Del Bet Eps Gam'],
  cross: ['Cru', 'Alp1 Gam', 'Bet Del'],
  centaurus: ['Cen', 'Alp1 Bet Eps Zet'],
};

const stars = fs.readFileSync(process.argv[2], 'utf8').split('\n').slice(1).filter(line => line.split('|').length >= 5).map(line => {
  const [hr, name, ra, dec, magnitude] = line.split('|').map(text => text.trim());
  return { hr, name: name.replace(/^\d+\s*/, '').replace(/\s+/g, ' '), ra: Number(ra), dec: Number(dec), magnitude: Number(magnitude) };
});
// Pegasus and Andromeda share a star; "Alp1Cen" and "Alp Cen" are the same
const find = (letter, constellation) => {
  const spelled = [`${letter} ${constellation}`, `${letter}${constellation}`, `${letter}1${constellation}`, `${letter}2${constellation}`];
  const star = spelled.map(name => stars.find(s => s.name === name)).find(Boolean);
  if (!star) throw new Error(`No star ${letter} ${constellation}`);
  return star;
};

const figures = Object.entries(FIGURES).map(([name, [constellation, ...paths]]) => [name,
  paths.map(text => text.split(' ').map(letter => find(letter, constellation)))]);
const square = figures.find(([name]) => name === 'pegasus')[1];
square.push([find('Gam', 'Peg'), find('Alp', 'And'), find('Bet', 'Peg')]);

const used = new Set(figures.flatMap(([, paths]) => paths.flat()));
const kept = stars.filter(star => used.has(star) || star.magnitude < FAINTEST).sort((a, b) => a.magnitude - b.magnitude);
const number = new Map(kept.map((star, i) => [star, i + 1]));
const lines = [
  ...kept.map(star => `s ${star.ra.toFixed(2)} ${star.dec.toFixed(2)} ${star.magnitude}`),
  ...figures.flatMap(([name, paths]) => paths.map(stars => `f ${name} ${stars.map(star => number.get(star)).join(' ')}`)),
];
fs.writeFileSync(path.join(PANEL, 'assets/stars.txt'), lines.join('\n') + '\n');
console.log(`${kept.length} stars, ${figures.length} figures`);
