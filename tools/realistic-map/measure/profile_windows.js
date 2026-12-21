#!/usr/bin/env node
// Lists the stretches of a V8 CPU profile where the main thread was busy without a break (long frames) and what ran in them.
//   node profile_windows.js <file.cpuprofile> <sourcemap main.dart.js.map> [minMs=60] [maxWindows=20]
// Every window shows its start (seconds into the profile), its length, and the Dart functions with the most time in it (the
// nearest main.dart.js frame above each sample, as analyze_profile.js does).
const fs = require('fs');
const [, , file, mapFile, minArg, maxArg] = process.argv;
const minMs = +minArg || 60, maxWin = +maxArg || 20;
const prof = JSON.parse(fs.readFileSync(file, 'utf8'));
const nodes = new Map(prof.nodes.map((n) => [n.id, n]));
const parent = new Map();
for (const n of prof.nodes) for (const c of n.children || []) parent.set(c, n.id);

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
  for (const s of table[line] || []) if (s[0] <= col) best = s; else break;
  return best ? `${map.sources[best[1]].replace(/^.*\/(lib|packages)\//, '$1/')}:${best[2] + 1}${best[4] >= 0 ? ' ' + map.names[best[4]] : ''}` : '?';
};
const cache = new Map();
const dartFrame = (id) => {
  if (cache.has(id)) return cache.get(id);
  let cur = id, found = '(not Dart)';
  while (cur !== undefined) {
    const c = nodes.get(cur).callFrame;
    if (/main\.dart\.js/.test(c.url) && c.functionName) { found = resolve(c.lineNumber, c.columnNumber); break; }
    cur = parent.get(cur);
  }
  cache.set(id, found);
  return found;
};

let t = 0;
const samples = prof.samples.map((id, i) => { t += prof.timeDeltas[i] || 0; return { t, id, dt: prof.timeDeltas[i + 1] || 0 }; });
const isIdle = (id) => nodes.get(id).callFrame.functionName === '(idle)';
const windows = [];
let cur = null;
for (const s of samples) {
  if (isIdle(s.id)) { if (cur) { windows.push(cur); cur = null; } continue; }
  if (!cur) cur = { start: s.t, end: s.t, by: new Map() };
  cur.end = s.t + s.dt;
  const k = dartFrame(s.id);
  cur.by.set(k, (cur.by.get(k) || 0) + s.dt);
}
if (cur) windows.push(cur);
const long = windows.filter((w) => (w.end - w.start) / 1000 >= minMs).sort((a, b) => (b.end - b.start) - (a.end - a.start));
console.log(`${windows.length} busy stretches, ${long.length} of at least ${minMs} ms (longest first):`);
for (const w of long.slice(0, maxWin)) {
  const top = [...w.by].sort((a, b) => b[1] - a[1]).slice(0, 4).map(([k, v]) => `${(v / 1000).toFixed(0)} ms ${k}`).join(' | ');
  console.log(`${((w.start - samples[0].t) / 1e6).toFixed(2)} s  ${((w.end - w.start) / 1000).toFixed(0)} ms  ${top}`);
}
