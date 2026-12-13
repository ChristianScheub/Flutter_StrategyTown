// Minimal source map reader: maps a generated (line, column) to the original file:line.
const fs = require('fs');
const B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
const IDX = {}; for (let i = 0; i < 64; i++) IDX[B64[i]] = i;
function decodeVlq(str) {
  const out = []; let shift = 0, value = 0;
  for (const ch of str) {
    const d = IDX[ch]; value += (d & 31) << shift;
    if (d & 32) shift += 5; else { out.push(value & 1 ? -(value >> 1) : value >> 1); value = 0; shift = 0; }
  }
  return out;
}
class SourceMap {
  constructor(file) {
    const m = JSON.parse(fs.readFileSync(file, 'utf8'));
    this.sources = m.sources; this.names = m.names || [];
    this.lines = [];
    let src = 0, sl = 0, sc = 0, nm = 0;
    for (const line of m.mappings.split(';')) {
      const segs = []; let col = 0;
      if (line) for (const seg of line.split(',')) {
        const v = decodeVlq(seg); col += v[0];
        if (v.length >= 4) { src += v[1]; sl += v[2]; sc += v[3]; if (v.length >= 5) nm += v[4]; segs.push([col, src, sl, sc, v.length >= 5 ? nm : -1]); }
      }
      this.lines.push(segs);
    }
  }
  lookup(line, col) {
    const segs = this.lines[line]; if (!segs || !segs.length) return null;
    let lo = 0, hi = segs.length - 1, best = -1;
    while (lo <= hi) { const mid = (lo + hi) >> 1; if (segs[mid][0] <= col) { best = mid; lo = mid + 1; } else hi = mid - 1; }
    if (best < 0) best = 0;
    const s = segs[best];
    return { file: this.sources[s[1]].replace(/^.*\/(packages|lib)\//, '$1/'), line: s[2] + 1, name: s[4] >= 0 ? this.names[s[4]] : '' };
  }
}
module.exports = { SourceMap };
