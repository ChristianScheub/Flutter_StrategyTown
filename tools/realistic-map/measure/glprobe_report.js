#!/usr/bin/env node
// Summarises a dump of glprobe.js (<label>-<phase>.glprobe.json): per pass of the busiest context,
// the median GPU time, draw calls, instances and triangles over the recorded frames.
//   node glprobe_report.js <file.glprobe.json>
const fs = require('fs');
const dump = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const byCtx = new Map();
for (const f of dump.frames) { if (!byCtx.has(f.ctx)) byCtx.set(f.ctx, []); byCtx.get(f.ctx).push(f); }
const med = (a) => { const s = a.filter((x) => x != null).sort((x, y) => x - y); return s.length ? s[Math.floor(s.length / 2)] : null; };
let best = null;
for (const [id, frames] of byCtx) {
  const draws = Math.max(...frames.map((f) => f.passes.reduce((a, p) => a + p.d, 0)));
  if (!best || draws > best.draws) best = { id, frames, draws };
}
if (!best) { console.log('no frames recorded'); process.exit(0); }
// Only the frames of the scene itself (the others are the page's own compositing): those with at least half
// of the draw calls of the busiest frame. Then the modal number of passes per frame; frames with another
// count (a refreshed shadow tile) are reported apart.
const drawsOf = (f) => f.passes.reduce((a, p) => a + p.d, 0);
const maxDraws = Math.max(...best.frames.map(drawsOf));
best.frames = best.frames.filter((f) => drawsOf(f) >= maxDraws / 2);
const counts = new Map(); for (const f of best.frames) counts.set(f.passes.length, (counts.get(f.passes.length) || 0) + 1);
const modal = [...counts.entries()].sort((a, b) => b[1] - a[1])[0][0];
const same = best.frames.filter((f) => f.passes.length === modal);
console.log(`context ${best.id}: ${best.frames.length} frames, ${modal} passes in ${same.length} of them (pass counts: ${[...counts].map(([k, v]) => k + 'x' + v).join(' ')})`);
const rows = [];
for (let i = 0; i < modal; i++) {
  const ps = same.map((f) => f.passes[i]);
  rows.push({ i, vp: ps[0].vp.join('x'), ms: med(ps.map((p) => p.ms)), d: med(ps.map((p) => p.d)), inst: med(ps.map((p) => p.i)), tris: med(ps.map((p) => p.t)), fb: ps[0].fb });
}
const total = rows.reduce((a, r) => a + (r.ms || 0), 0);
console.log('pass  fb  viewport      gpu ms   share  draws  instances   triangles');
for (const r of rows) console.log(`${String(r.i).padStart(4)} ${String(r.fb).padStart(3)}  ${r.vp.padEnd(11)} ${r.ms == null ? '   n/a' : r.ms.toFixed(2).padStart(8)}  ${total ? (100 * (r.ms || 0) / total).toFixed(0).padStart(4) + '%' : '    '}  ${String(r.d).padStart(5)}  ${String(r.inst).padStart(9)}  ${String(r.tris).padStart(10)}`);
console.log(`total gpu ms (sum of passes, median frame): ${total.toFixed(1)}; draws ${rows.reduce((a, r) => a + r.d, 0)}; triangles ${rows.reduce((a, r) => a + r.tris, 0)}`);
