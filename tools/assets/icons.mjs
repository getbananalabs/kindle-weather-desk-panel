// All icons as SVG. ICONS maps a name to [width, height, svg].
const range = n => Array.from({ length: n }, (_, i) => i);
const svg = (w, h, content, attributes = '') =>
  `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}"${attributes}>${content}</svg>`;

// --- Weather, drawn on a 100 x 100 grid

const cloud = (x, y, scale = 1) =>
  `<path transform="translate(${x} ${y}) scale(${scale})" d="M27 74a17 17 0 0 1-1-34 24 24 0 0 1 46-6 20 20 0 0 1 3 40z" fill="#fff"/>`;

const sun = (x, y, radius) => {
  const point = (angle, r) => `${(x + Math.cos(angle) * r).toFixed(1)} ${(y + Math.sin(angle) * r).toFixed(1)}`;
  const rays = range(8).map(i => i * Math.PI / 4)
    .map(angle => `<path d="M${point(angle, radius * 1.5)}L${point(angle, radius * 1.95)}"/>`);
  return `<circle cx="${x}" cy="${y}" r="${radius}"/>${rays.join('')}`;
};

const crescent = (x, y, scale) =>
  `<path transform="translate(${x} ${y}) scale(${scale})" d="M12-22a24 24 0 1 0 12 32 20 20 0 0 1-12-32z"/>`;

const drops = count =>
  range(count).map(i => `<path d="M${50 + (i - (count - 1) / 2) * 17 + 3} 76l-5 12"/>`).join('');

const flakes = [[33, 85], [50, 94], [67, 85]]
  .map(([x, y]) => `<circle cx="${x}" cy="${y}" r="2.6" fill="#000"/>`).join('');

const WEATHER = {
  sun: sun(50, 50, 18),
  moon: crescent(50, 50, 1.25),
  partly: sun(68, 34, 13) + cloud(-2, 8, .9),
  partlynight: crescent(70, 32, .8) + cloud(-2, 8, .9),
  cloud: cloud(0, -4),
  fog: cloud(0, -14) + '<path d="M20 76h60M30 90h40"/>',
  drizzle: cloud(0, -12) + drops(2),
  rain: cloud(0, -12) + drops(3),
  snow: cloud(0, -12) + flakes,
  storm: cloud(0, -12) + '<path d="M54 66l-10 16h13l-8 15"/>',
};
const SIZES = [{ size: 88, line: 5 }, { size: 110, line: 4.5 }, { size: 120, line: 4.5 }];

// --- Buttons

const arrow = color =>
  `<path d="M31.5 17.5A11 11 0 1 0 31.8 27" fill="none" stroke="${color}" stroke-width="3.2" stroke-linecap="round"/>` +
  `<path d="M33.6 9.6v9.2h-9.2z" fill="${color}" stroke="${color}" stroke-width="1.6" stroke-linejoin="round"/>`;

const gear = color => {
  const tooth = i => `<rect x="22.4" y="4" width="7.2" height="10" rx="1.6" transform="rotate(${i * 45} 26 26)"/>`;
  return `<g fill="${color}">${range(8).map(tooth).join('')}</g>` +
    `<circle cx="26" cy="26" r="11.5" fill="none" stroke="${color}" stroke-width="7"/>`;
};

// White on a black disc: shown for a moment after a tap
const pressed = (content, offset, scale) =>
  `<circle cx="26" cy="26" r="25.5" fill="#000"/><g transform="translate(${offset} ${offset}) scale(${scale})">${content}</g>`;

const pill = fill =>
  svg(30, 18, `<rect x="1.5" y="1.5" width="27" height="15" rx="7.5" fill="${fill}" stroke="#000" stroke-width="2.5"/>`);

export const ICONS = {
  pill0: [30, 18, pill('#fff')],
  pill1: [30, 18, pill('#000')],
  gear: [52, 52, svg(52, 52, gear('#444'))],
  gearbusy: [52, 52, svg(52, 52, pressed(gear('#fff'), 6.5, .75))],
  busy: [52, 52, svg(52, 52, pressed(arrow('#fff'), 7.5, .84))],
  dot0: [14, 14, svg(14, 14, '<circle cx="7" cy="7" r="5.2" fill="#fff" stroke="#444" stroke-width="2.4"/>')],
  dot1: [14, 14, svg(14, 14, '<circle cx="7" cy="7" r="6.4" fill="#444"/>')],
  warning: [54, 48, svg(54, 48, '<path d="M27 5L50 43H4z" fill="#fff" stroke="#000" stroke-width="4.5" stroke-linejoin="round"/><path d="M27 18v12M27 36.5v.5" stroke="#000" stroke-width="4.5" stroke-linecap="round"/>')],
  close: [44, 44, svg(44, 44, '<path d="M9 9l26 26M35 9l-26 26" stroke="#000" stroke-width="4.5" stroke-linecap="round"/>')],
};
for (const [name, content] of Object.entries(WEATHER)) {
  for (const { size, line } of SIZES) {
    ICONS[name + size] = [size, size, svg(size, size, content,
      ` viewBox="0 0 100 100" fill="none" stroke="#000" stroke-width="${line}" stroke-linecap="round" stroke-linejoin="round"`)];
  }
}

// --- Buttons for the screens, 48 x 48. The weather is in the panel itself, the others are files of the modules

const tab = content => [48, 48, svg(48, 48, content,
  ' fill="none" stroke="#000" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round"')];
ICONS.weather = tab('<circle cx="31" cy="16" r="7"/><path d="M31 3v3M43 16h-3M40 7l-2 2M22 7l2 2"/>' +
  '<path d="M14 40h21a8 8 0 0 0 1-16 12 12 0 0 0-23-1 8.5 8.5 0 0 0 1 17z" fill="#fff"/>');
export const TABS = {
  details: tab('<path d="M5 41h38"/><path d="M6 27l10-10 9 8 16-17"/><path d="M12 41v-6M22 41v-9M32 41v-5"/>'),
  sky: tab('<path d="M30 6a17 17 0 1 0 12 26A15 15 0 0 1 30 6z"/><path d="M40 8v8M36 12h8"/>'),
  picture: tab('<rect x="5" y="8" width="38" height="32" rx="3"/><path d="M6 35l11-12 8 8 6-6 11 10"/><circle cx="32" cy="17" r="3"/>'),
  history: tab('<path d="M8 24a17 17 0 1 0 5-12"/><path d="M12 4v9h9"/><path d="M25 15v10l7 4"/>'),
  normal: tab('<path d="M19 28V9a5 5 0 0 1 10 0v19a9 9 0 1 1-10 0z"/><path d="M24 20v14"/><path d="M35 10h7M35 18h5M35 26h7"/>'),
  book: tab('<path d="M24 12c-5-4-12-4-19-3v29c7-1 14-1 19 3 5-4 12-4 19-3V9c-7-1-14-1-19 3zM24 12v29"/>'),
};
