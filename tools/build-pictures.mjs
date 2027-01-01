// Prepares the picture of the day: 366 works for the screen of the Kindle, as files for the release "pictures".
// node tools/build-pictures.mjs <folder> [part/parts]
// The folder holds pictures.tsv with the columns day, file, left, top, right, bottom (parts of the picture to cut off,
// from 0 to 1) and the images themselves. The result goes to <folder>/ready. Needs Google Chrome, see build-assets.mjs
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { chrome, dataUrl } from './lib/chrome.mjs';

const WIDTH = 1448, HEIGHT = 1072;
const PICTURE = 930; // the height of the picture, its name and a few words about it are under it
const LOSS = .95; // how much of it has to stay when it can fill the whole width

const page = input => `<!doctype html><meta charset="utf-8"><img id="picture" style="display:none" src="${input.image}"><pre id="result"></pre><script>
onload = () => {
  const cut = ${JSON.stringify(input.cut)}, picture = document.getElementById('picture');
  let x = picture.naturalWidth * cut[0], y = picture.naturalHeight * cut[1];
  let w = picture.naturalWidth * (1 - cut[0] - cut[2]), h = picture.naturalHeight * (1 - cut[1] - cut[3]);
  // A little less of the picture is better than thin white stripes
  const wide = ${WIDTH / PICTURE}, ratio = w / h;
  if (ratio > wide && ratio < wide / ${LOSS}) { x += (w - h * wide) / 2; w = h * wide; }
  if (ratio < wide && ratio > wide * ${LOSS}) { y += (h - w / wide) / 2; h = w / wide; }
  const scale = Math.min(${WIDTH} / w, ${PICTURE} / h);
  const canvas = Object.assign(document.createElement('canvas'), { width: ${WIDTH}, height: ${HEIGHT} });
  const context = canvas.getContext('2d');
  context.fillStyle = '#fff';
  context.fillRect(0, 0, ${WIDTH}, ${HEIGHT});
  context.imageSmoothingQuality = 'high';
  const width = Math.round(w * scale), height = Math.round(h * scale);
  const left = Math.round((${WIDTH} - width) / 2), top = Math.round((${PICTURE} - height) / 2);
  context.drawImage(picture, x, y, w, h, left, top, width, height);
  const { data } = context.getImageData(0, 0, ${WIDTH}, ${HEIGHT});
  let text = '';
  for (let i = 0; i < data.length; i += 4) text += String.fromCharCode(Math.round(data[i] * .2126 + data[i + 1] * .7152 + data[i + 2] * .0722));
  document.getElementById('result').textContent = JSON.stringify({ left, top, width, height, gray: btoa(text) });
};
</script>`;

// Full contrast, without the gray of old paper: the lightest and darkest percent become white and black
function stretch({ left, top, width, height, gray }) {
  const pixels = Float32Array.from(Buffer.from(gray, 'base64'));
  const counts = new Array(256).fill(0);
  for (let y = top; y < top + height; y++) for (let x = left; x < left + width; x++) counts[pixels[y * WIDTH + x]]++;
  const level = share => {
    let seen = 0;
    return counts.findIndex(count => (seen += count) >= share * width * height);
  };
  const dark = Math.min(level(.005), 70), light = Math.max(level(.97), 150);
  for (let y = top; y < top + height; y++) for (let x = left; x < left + width; x++) {
    const i = y * WIDTH + x;
    pixels[i] = 255 * Math.max(0, Math.min(1, (pixels[i] - dark) / (light - dark)));
  }
  return pixels;
}

// The screen has 16 grays. Floyd and Steinberg spread the difference to the neighbors
function dither(pixels) {
  const result = Buffer.alloc(WIDTH * HEIGHT);
  for (let y = 0; y < HEIGHT; y++) for (let x = 0; x < WIDTH; x++) {
    const i = y * WIDTH + x;
    const value = Math.max(0, Math.min(15, Math.round(pixels[i] / 17))) * 17;
    const rest = pixels[i] - value;
    result[i] = value;
    if (x + 1 < WIDTH) pixels[i + 1] += rest * 7 / 16;
    if (y + 1 < HEIGHT) {
      if (x > 0) pixels[i + WIDTH - 1] += rest * 3 / 16;
      pixels[i + WIDTH] += rest * 5 / 16;
      if (x + 1 < WIDTH) pixels[i + WIDTH + 1] += rest / 16;
    }
  }
  return result;
}

// One landscape column is one row of the portrait image, from the bottom up
function portrait(pixels) {
  const result = Buffer.alloc(WIDTH * HEIGHT);
  for (let x = 0; x < WIDTH; x++) for (let y = 0; y < HEIGHT; y++) result[x * HEIGHT + HEIGHT - 1 - y] = pixels[y * WIDTH + x];
  return Buffer.concat([Buffer.from(`P5\n${HEIGHT} ${WIDTH}\n255\n`), result]);
}

const [folder, share = '1/1'] = process.argv.slice(2);
const [part, parts] = share.split('/').map(Number);
const ready = path.join(folder, 'ready');
fs.mkdirSync(ready, { recursive: true });
const rows = fs.readFileSync(path.join(folder, 'pictures.tsv'), 'utf8').trim().split('\n').map(line => line.split('\t'));
for (const [i, [day, file, ...cut]] of rows.entries()) {
  const target = path.join(ready, `${day}.pgm.gz`);
  if (i % parts !== part - 1 || fs.existsSync(target)) continue;
  const html = page({ image: dataUrl('image/jpeg', path.join(folder, file)), cut: [0, 1, 2, 3].map(k => Number(cut[k] ?? 0)) });
  const result = JSON.parse(chrome(html, ['--virtual-time-budget=60000', '--dump-dom']).match(/<pre id="result">(\{.*?\})<\/pre>/s)?.[1] ?? '{"error":"Chrome returned no result"}');
  if (result.error) throw new Error(`${file}: ${result.error}`);
  const packed = zlib.gzipSync(portrait(dither(stretch(result))), { level: 9 });
  fs.writeFileSync(target + '.new', packed);
  fs.renameSync(target + '.new', target);
  console.log(`${day} ${file} ${Math.round(packed.length / 1000)} kB`);
}
