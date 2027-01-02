// Runs inside headless Chrome. Draws every glyph and icon and collects the pixels.
// window.INPUT comes from build-assets.mjs. The result is written into <pre id="result">.
(async () => {
  const { STYLES, ICONS, TABS, LETTERS, DIGITS, HOUSE, BANANA } = window.INPUT;
  const canvas = document.createElement('canvas');
  const c = canvas.getContext('2d', { willReadFrequently: true });
  const index = [], parts = [];

  function clear(width, height) { // also resets the canvas
    canvas.width = width;
    canvas.height = height;
    c.fillStyle = '#fff';
    c.fillRect(0, 0, width, height);
    c.textBaseline = 'alphabetic';
  }
  const loadImage = src => new Promise((resolve, reject) => {
    const image = new Image();
    image.onload = () => resolve(image);
    image.onerror = () => reject(new Error('An image did not load'));
    image.src = src;
  });

  // Returns a function that reads the gray value of a pixel
  function grab(width, height) {
    const data = c.getImageData(0, 0, width, height).data;
    return (x, y) => {
      const i = (y * width + x) * 4;
      return Math.round(.299 * data[i] + .587 * data[i + 1] + .114 * data[i + 2]);
    };
  }

  // The screen shows 16 grays. One byte is a gray and how many pixels in a row have it, 1 to 16, see draw.lua
  function pack(bytes) {
    const packed = [], grays = bytes.map(byte => Math.round(byte / 17));
    for (let i = 0; i < grays.length;) {
      let count = 1;
      while (count < 16 && grays[i + count] === grays[i]) count++;
      packed.push(grays[i] * 16 + count - 1);
      i += count;
    }
    return Uint8Array.from(packed);
  }

  // Column by column, from the bottom up, which is how the Kindle draws it
  function sprite(pixel, x0, y0, width, height) {
    const bytes = new Uint8Array(width * height);
    let k = 0;
    for (let x = 0; x < width; x++) for (let y = height - 1; y >= 0; y--) bytes[k++] = pixel(x0 + x, y0 + y);
    return pack(bytes);
  }
  function store(name, pixel, x0, y0, width, height, extra = []) {
    const packed = sprite(pixel, x0, y0, width, height);
    parts.push(packed);
    index.push([name, width, height, packed.length, ...extra].join(' '));
  }

  // Box around everything that is not white: [x, y, width, height]
  function inkBox(pixel, width, height) {
    let left = width, top = height, right = -1, bottom = -1;
    for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) {
      if (pixel(x, y) >= 250) continue;
      left = Math.min(left, x); right = Math.max(right, x);
      top = Math.min(top, y); bottom = Math.max(bottom, y);
    }
    return right < 0 ? null : [left, top, right - left + 1, bottom - top + 1];
  }

  // In large numbers the decimal comma is more upright and a little smaller than the one of the font
  function drawGlyph(char, x, y, digits) {
    if (!digits || char !== ',') return c.fillText(char, x, y);
    c.save();
    c.translate(x, y);
    c.transform(.88, 0, .27, .88, 0, 0);
    c.fillText(char, 0, 0);
    c.restore();
  }

  function glyphs(name, { size, weight, gray = 0, digits = false, extra = '' }) {
    const width = Math.ceil(size * 1.6), height = Math.ceil(size * 1.7);
    const x = Math.ceil(size * .3), baseline = Math.ceil(size * 1.2);
    index.push(`s ${name} ${size} ${weight}`);
    for (const char of digits ? DIGITS : new Set(LETTERS + extra)) {
      clear(width, height);
      c.fillStyle = `rgb(${gray},${gray},${gray})`;
      c.font = `${weight} ${size}px Jost`;
      drawGlyph(char, x, baseline, digits);
      const advance = c.measureText(char).width.toFixed(2);
      const pixel = grab(width, height), box = inkBox(pixel, width, height);
      const id = `g ${char.codePointAt(0)}`;
      if (box) store(id, pixel, ...box, [box[0] - x, box[1] - baseline, advance]);
      else index.push(`${id} 0 0 0 0 0 ${advance}`);
    }
  }

  // Kerning in thousandths of the font size
  const LARGE_NUMBERS = 600; // the weight used only for the large temperature
  const kerning = new Map(); // weight and character: what comes after it
  function addKerning(weight, a, b, value) {
    const key = `k ${weight} ${a.codePointAt(0)}`;
    kerning.set(key, `${kerning.get(key) ?? key} ${b.codePointAt(0)} ${value}`);
  }

  function kerningOfFont(weight) {
    c.font = `${weight} 1000px Jost`;
    const chars = weight === LARGE_NUMBERS ? DIGITS : LETTERS;
    const width = Object.fromEntries([...chars].map(char => [char, c.measureText(char).width]));
    for (const a of chars) for (const b of chars) {
      if (weight === LARGE_NUMBERS && /[,.]/.test(a + b)) continue;
      const value = Math.round(c.measureText(a + b).width - width[a] - width[b]);
      if (Math.abs(value) >= 8) addKerning(weight, a, b, value);
    }
  }

  // Around the decimal mark of the large temperature the gap follows the real shapes, so "2,9" holds together
  function kerningOfDecimalMark() {
    const size = 500, width = 800, height = 850, x0 = 200, baseline = 600;
    const GAP = .06 * size, TUCK = .03 * size; // the gap to keep, and how far shapes may reach over each other
    function outline(char) {
      clear(width, height);
      c.fillStyle = '#000';
      c.font = `${LARGE_NUMBERS} ${size}px Jost`;
      drawGlyph(char, x0, baseline, true);
      const pixel = grab(width, height), left = [], right = [];
      for (let y = 0; y < height; y++) {
        left[y] = Infinity;
        right[y] = -Infinity;
        for (let x = 0; x < width; x++) if (pixel(x, y) < 128) {
          left[y] = Math.min(left[y], x - x0);
          right[y] = x - x0;
        }
      }
      return { left, right, start: Math.min(...left), end: Math.max(...right), advance: c.measureText(char).width };
    }
    function closest(a, b) { // the smallest distance between two shapes, also slightly up and down
      let distance = Infinity;
      for (let y = 0; y < height; y++) for (let d = -20; d <= 20; d += 4) {
        const left = b.left[y + d] ?? Infinity;
        if (a.right[y] > -Infinity && left < Infinity) distance = Math.min(distance, left - a.right[y]);
      }
      return distance;
    }
    const outlines = Object.fromEntries([...',.0123456789'].map(char => [char, outline(char)]));
    for (const mark of ',.') for (const digit of '0123456789') for (const [a, b] of [[digit, mark], [mark, digit]]) {
      const first = outlines[a], second = outlines[b];
      const advance = Math.max(GAP - closest(first, second), first.end - second.start - TUCK);
      addKerning(LARGE_NUMBERS, a, b, Math.round((advance - first.advance) * 1000 / size));
    }
  }

  async function drawIcon([width, height, svg]) {
    const image = await loadImage('data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg));
    clear(width, height);
    c.drawImage(image, 0, 0, width, height);
    return [grab(width, height), 0, 0, width, height];
  }

  async function footer() {
    const width = 520, height = 40, baseline = 26, houseHeight = 27, bananaSize = 30;
    const house = await loadImage(HOUSE), banana = await loadImage(BANANA);
    clear(width, height);
    let x = 0;
    const write = (text, gap = 0) => {
      c.fillText(text, x, baseline);
      x += c.measureText(text).width + gap;
    };
    const houseWidth = houseHeight * house.width / house.height;
    c.globalAlpha = .8;
    c.drawImage(house, x, 4, houseWidth, houseHeight);
    c.globalAlpha = 1;
    x += houseWidth + 9;
    c.fillStyle = '#444';
    c.font = '600 22px Jost';
    write('BananaHouseHold.', 6);
    write('by', 6);
    c.filter = 'grayscale(1) brightness(.5) contrast(1.6)'; // yellow would be too pale on the screen
    c.drawImage(banana, x, 2, bananaSize, bananaSize);
    c.filter = 'none';
    x += bananaSize + 5;
    write('Banana Labs.');
    store('i footer', grab(width, height), 0, 0, Math.ceil(x) + 1, height);
  }

  function base64(bytes) {
    let text = '';
    for (let i = 0; i < bytes.length; i += 30000) text += String.fromCharCode(...bytes.subarray(i, i + 30000));
    return btoa(text);
  }

  const weights = [...new Set(Object.values(STYLES).map(style => style.weight))].sort();
  for (const weight of weights) await document.fonts.load(`${weight} 40px Jost`, 'Aěř°');
  for (const [name, style] of Object.entries(STYLES)) glyphs(name, style);
  for (const weight of weights) kerningOfFont(weight);
  kerningOfDecimalMark();
  for (const [name, data] of Object.entries(ICONS)) store('i ' + name, ...await drawIcon(data));
  await footer();
  index.push(...kerning.values());

  const pixels = new Uint8Array(parts.reduce((sum, bytes) => sum + bytes.length, 0));
  let position = 0;
  for (const bytes of parts) {
    pixels.set(bytes, position);
    position += bytes.length;
  }
  const tabs = {}; // icons that are files of the modules
  for (const [name, data] of Object.entries(TABS)) tabs[name] = base64(sprite(...await drawIcon(data)));
  return JSON.stringify({ index, pixels: base64(pixels), tabs });
})().catch(error => JSON.stringify({ error: String(error) }))
  .then(text => { document.getElementById('result').textContent = text; });
