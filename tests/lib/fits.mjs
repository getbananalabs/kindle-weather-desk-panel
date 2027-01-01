import assert from 'node:assert/strict';

// Texts on the same line must not touch and all of them must stay on the screen
export function assertFits(all) {
  for (const a of all) {
    assert.ok(a.left >= 40 && a.right <= 1408, `off the screen: ${a.text} (${a.left} to ${a.right})`);
    for (const b of all) {
      if (a !== b && a.y === b.y && a.left <= b.left) assert.ok(a.right + 4 <= b.left, `"${a.text}" touches "${b.text}"`);
    }
  }
}
