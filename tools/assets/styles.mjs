// Text styles. gray: 0 = black. digits: the style is only used for numbers, so it carries no letters.
const NAMES = '„“”ãäöüÄÖÜßôľĺŕłńśćążęàâçèêëîïñòõøåæœÉÀÈØÅŁŚ×½'; // letters of names in history and pictures
const BOOKS = 'à‘’‚£¼¾ÀÆŒÇÊÎÔÛùûÙ§†…«»';

export const STYLES = {
  temp: { size: 270, weight: 600, digits: true },
  temp2: { size: 190, weight: 600, digits: true },
  temp3: { size: 150, weight: 600, digits: true },
  title: { size: 48, weight: 700, extra: 'à' },
  titlel: { size: 48, weight: 500 },
  cond: { size: 52, weight: 700 },
  body: { size: 38, weight: 500, extra: NAMES + BOOKS },
  label: { size: 32, weight: 500, gray: 68, extra: NAMES },
  hour: { size: 36, weight: 700, extra: NAMES },
  num: { size: 44, weight: 500, digits: true },
  value: { size: 41, weight: 700 },
  value2: { size: 38, weight: 700, extra: NAMES },
  day: { size: 40, weight: 700 },
  night: { size: 48, weight: 500, gray: 68, digits: true },
};

export const DIGITS = '0123456789°−,.';

// A new language may need more letters here
const ASCII = Array.from({ length: 95 }, (_, i) => String.fromCharCode(32 + i)).join('');
export const LETTERS = [...new Set(ASCII + 'ÁČĎÉĚÍŇÓŘŠŤÚŮÝŽáčďéěíňóřšťúůýž°–−µ³’“”„×')].join('');
