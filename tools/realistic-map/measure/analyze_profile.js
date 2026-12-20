#!/usr/bin/env node
// Summarises a V8 CPU profile written by measure.js --mode profile.
//   node analyze_profile.js <file.cpuprofile> [sourcemap main.dart.js.map] [top=25]
// Prints the time by script (main.dart.js = Dart code, canvaskit.wasm = the engine submitting draw
// calls, ...), the heaviest functions by self time, and the time inside each Dart function including
// what it calls (the nearest Dart frame above a sample).
const fs = require('fs');
const [, , file, mapFile, topArg] = process.argv;
const top = +topArg || 25;
const prof = JSON.parse(fs.readFileSync(file, 'utf8'));
const nodes = new Map(prof.nodes.map((n) => [n.id, n]));
const parent = new Map();
for (const n of prof.nodes) for (const c of n.children || []) parent.set(c, n.id);
const self = new Map(); // node id -> microseconds
for (let i = 0; i < prof.samples.length; i++) self.set(prof.samples[i], (self.get(prof.samples[i]) || 0) + (prof.timeDeltas[i] || 0));
const total = [...self.values()].reduce((a, b) => a + b, 0);
const ms = (us) => (us / 1000).toFixed(0);
const short = (u) => (u || '').split('/').pop().split('?')[0] || '(native)';

const byScript = new Map(), byFn = new Map(), dartIncl = new Map();
let idle = 0;
for (const [id, us] of self) {
  const n = nodes.get(id), cf = n.callFrame;
  if (cf.functionName === '(idle)') { idle += us; continue; }
  const s = cf.functionName.startsWith('(') ? cf.functionName : short(cf.url);
  byScript.set(s, (byScript.get(s) || 0) + us);
  const k = `${cf.functionName || '(anon)'} ${short(cf.url)}:${cf.lineNumber}:${cf.columnNumber}`;
  byFn.set(k, (byFn.get(k) || 0) + us);
  // Nearest main.dart.js ancestor.
  let cur = id, found = null;
  while (cur !== undefined) {
    const c = nodes.get(cur).callFrame;
    if (/main\.dart\.js/.test(c.url) && c.functionName) { found = `${c.functionName}:${c.lineNumber}:${c.columnNumber}`; break; }
    cur = parent.get(cur);
  }
  if (found) dartIncl.set(found, (dartIncl.get(found) || 0) + us);
}
const busy = total - idle;
console.log(`profile ${file}: ${ms(total)} ms sampled, busy ${ms(busy)} ms (${((100 * busy) / total).toFixed(0)} %), idle ${ms(idle)} ms`);
console.log('\nby script (self time, share of busy):');
for (const [k, v] of [...byScript].sort((a, b) => b[1] - a[1]).slice(0, 10)) console.log(`  ${k.padEnd(28)} ${ms(v).padStart(7)} ms  ${((100 * v) / busy).toFixed(0)} %`);

let names = null;
if (mapFile) {
  // Resolve generated positions with the source map when the "source-map" package is not around:
  // a small VLQ decoder for the mappings string.
  const map = JSON.parse(fs.readFileSync(mapFile, 'utf8'));
  const B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  const lines = map.mappings.split(';');
  const table = []; // per generated line: [col, srcIdx, srcLine, srcCol, nameIdx]
  let src = 0, sl = 0, sc = 0, nm = 0;
  for (const line of lines) {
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
  names = (line, col) => {
    const segs = table[line] || []; let best = null;
    for (const s of segs) if (s[0] <= col) best = s; else break;
    return best ? `${map.sources[best[1]].replace(/^.*\/(lib|packages)\//, '$1/')}:${best[2] + 1}${best[4] >= 0 ? ' ' + map.names[best[4]] : ''}` : null;
  };
}
const resolve = (k) => {
  if (!names) return k;
  const m = /^(.*?)[: ](?:main\.dart\.js:)?(\d+):(\d+)$/.exec(k);
  if (!m) return k;
  return `${m[1]} @ ${names(+m[2], +m[3]) || '?'}`;
};
console.log(`\nheaviest functions (self time):`);
for (const [k, v] of [...byFn].sort((a, b) => b[1] - a[1]).slice(0, top)) console.log(`  ${ms(v).padStart(7)} ms  ${resolve(k)}`);
console.log(`\ntime inside Dart functions, including callees (nearest Dart frame):`);
for (const [k, v] of [...dartIncl].sort((a, b) => b[1] - a[1]).slice(0, top)) console.log(`  ${ms(v).padStart(7)} ms  ${resolve(k)}`);
