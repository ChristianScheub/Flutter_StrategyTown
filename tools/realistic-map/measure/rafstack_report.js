#!/usr/bin/env node
// Prints the callers of requestAnimationFrame recorded with `measure.js --rafstack 1`, most frequent first.
//   node rafstack_report.js <label-phase.rafstack.json> <sourcemap main.dart.js.map> [frames per stack = 12] [stacks = 8]
const fs = require('fs');
const [, , file, mapFile, framesArg, stacksArg] = process.argv;
const nFrames = +framesArg || 12, nStacks = +stacksArg || 8;
const list = JSON.parse(fs.readFileSync(file, 'utf8')).sort((a, b) => b.count - a.count);
const map = JSON.parse(fs.readFileSync(mapFile, 'utf8'));
const B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
const table = [];
let src = 0, sl = 0, sc = 0, nm = 0;
for (const line of map.mappings.split(';')) {
  let col = 0; const segs = [];
  for (const seg of line.split(',')) {
    if (!seg) continue;
    const v = []; let shift = 0, val = 0;
    for (const ch of seg) {
      const d = B64.indexOf(ch); val += (d & 31) << shift;
      if (d & 32) shift += 5; else { v.push(val & 1 ? -(val >> 1) : val >> 1); val = 0; shift = 0; }
    }
    col += v[0];
    if (v.length > 1) { src += v[1]; sl += v[2]; sc += v[3]; if (v.length > 4) nm += v[4]; segs.push([col, src, sl, sc, v.length > 4 ? nm : -1]); }
  }
  table.push(segs);
}
const resolve = (line, col) => {
  let best = null;
  for (const s of table[line - 1] || []) if (s[0] <= col - 1) best = s; else break;
  return best ? `${map.sources[best[1]].replace(/^.*\/(lib|packages)\//, '$1/')}:${best[2] + 1}${best[4] >= 0 ? ' ' + map.names[best[4]] : ''}` : '?';
};
const total = list.reduce((a, b) => a + b.count, 0);
console.log(`${total} requests, ${list.length} different stacks`);
for (const e of list.slice(0, nStacks)) {
  console.log(`\n${e.count} x`);
  for (const l of e.stack.split('\n').slice(0, nFrames)) {
    const m = /(main\.dart\.js):(\d+):(\d+)/.exec(l);
    console.log('   ' + (m ? resolve(+m[2], +m[3]) : l.trim().slice(0, 100)));
  }
}
