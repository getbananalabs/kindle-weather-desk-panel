// Turns the portrait image for the Kindle into a landscape PNG, the way it stands on the desk (ROTATE=right).
import zlib from 'node:zlib';

function chunk(type, data) {
  const body = Buffer.concat([Buffer.from(type), data]);
  const result = Buffer.alloc(body.length + 8);
  result.writeUInt32BE(data.length, 0);
  body.copy(result, 4);
  result.writeUInt32BE(zlib.crc32(body), body.length + 4);
  return result;
}

export function landscapePng(pgm) {
  const [header, w, h] = pgm.subarray(0, 40).toString('latin1').match(/^P5\n(\d+) (\d+)\n255\n/);
  const short = Number(w), long = Number(h);
  const rows = Buffer.alloc((long + 1) * short); // each row starts with a zero: no filter
  for (let y = 0; y < short; y++) for (let x = 0; x < long; x++) {
    rows[y * (long + 1) + 1 + x] = pgm[header.length + x * short + short - 1 - y];
  }
  const size = Buffer.alloc(13);
  size.writeUInt32BE(long, 0);
  size.writeUInt32BE(short, 4);
  size[8] = 8; // bits, gray
  return Buffer.concat([
    Buffer.from('\x89PNG\r\n\x1a\n', 'latin1'),
    chunk('IHDR', size), chunk('IDAT', zlib.deflateSync(rows, { level: 9 })), chunk('IEND', Buffer.alloc(0)),
  ]);
}
