#!/usr/bin/env node
// Summarises a Chrome trace written by measure.js --mode trace.
//   node analyze_trace.js <file.trace.json>
// Prints, for the renderer's main thread and the GPU process: busy share of the traced time
// (the union of its task slices), the busiest names, per-second busy share, and the frame rate
// the page itself saw (animation frames fired).
const fs = require('fs');
const file = process.argv[2];
const raw = JSON.parse(fs.readFileSync(file, 'utf8'));
const events = Array.isArray(raw) ? raw : raw.traceEvents;

const procName = new Map(), threadName = new Map();
for (const e of events) {
  if (e.ph !== 'M') continue;
  if (e.name === 'process_name') procName.set(e.pid, e.args.name);
  if (e.name === 'thread_name') threadName.set(e.pid + ':' + e.tid, e.args.name);
}
const byThread = new Map(); // "pid:tid" -> slices {ts, dur, name}
const open = new Map();
for (const e of events) {
  const key = e.pid + ':' + e.tid;
  if (e.ph === 'X' && e.dur > 0) {
    if (!byThread.has(key)) byThread.set(key, []);
    byThread.get(key).push({ ts: e.ts, dur: e.dur, name: e.name, cat: e.cat });
  } else if (e.ph === 'B') {
    if (!open.has(key)) open.set(key, []);
    open.get(key).push(e);
  } else if (e.ph === 'E') {
    const st = open.get(key);
    const b = st && st.pop();
    if (b) {
      if (!byThread.has(key)) byThread.set(key, []);
      byThread.get(key).push({ ts: b.ts, dur: e.ts - b.ts, name: b.name, cat: b.cat });
    }
  }
}
const union = (slices) => {
  const s = slices.slice().sort((a, b) => a.ts - b.ts);
  const merged = [];
  for (const x of s) {
    const last = merged[merged.length - 1];
    if (last && x.ts <= last.end) last.end = Math.max(last.end, x.ts + x.dur);
    else merged.push({ ts: x.ts, end: x.ts + x.dur });
  }
  return merged;
};
const sum = (m) => m.reduce((a, b) => a + (b.end - b.ts), 0);
const nameOf = (key) => `${procName.get(key.split(':')[0]) || '?'} / ${threadName.get(key) || key}`;

// Renderer main thread: the CrRendererMain with the most work.
let mainKey = null, best = 0;
for (const [key, sl] of byThread) {
  if (threadName.get(key) !== 'CrRendererMain') continue;
  const t = sl.reduce((a, b) => a + b.dur, 0);
  if (t > best) { best = t; mainKey = key; }
}
const gpuKeys = [...byThread.keys()].filter((k) => ['CrGpuMain', 'VizCompositorThread'].includes(threadName.get(k)));
const compKeys = [...byThread.keys()].filter((k) => k.split(':')[0] === (mainKey || '').split(':')[0] && ['Compositor', 'CompositorTileWorker'].some((n) => (threadName.get(k) || '').startsWith(n)));

const all = [...byThread.values()].flat();
const t0 = Math.min(...(byThread.get(mainKey) || all).map((s) => s.ts));
const t1 = Math.max(...(byThread.get(mainKey) || all).map((s) => s.ts + s.dur));
const total = t1 - t0;
console.log(`file ${file}: traced ${(total / 1e6).toFixed(1)} s, ${events.length} events`);

function report(key) {
  const sl = byThread.get(key) || [];
  const m = union(sl);
  const busy = sum(m);
  const perSec = [];
  for (let s = t0; s < t1; s += 1e6) {
    const lo = s, hi = Math.min(s + 1e6, t1);
    let b = 0;
    for (const x of m) { const a = Math.max(x.ts, lo), z = Math.min(x.end, hi); if (z > a) b += z - a; }
    perSec.push(Math.round((100 * b) / (hi - lo)));
  }
  const names = new Map();
  for (const x of sl) { const n = names.get(x.name) || { ms: 0, n: 0 }; n.ms += x.dur / 1000; n.n++; names.set(x.name, n); }
  const top = [...names.entries()].sort((a, b) => b[1].ms - a[1].ms).slice(0, 10).map(([k, v]) => `${k} ${v.ms.toFixed(0)} ms x${v.n}`);
  console.log(`\n${nameOf(key)}: busy ${((100 * busy) / total).toFixed(0)} %  (per second: ${perSec.join(' ')})\n  top (inclusive): ${top.join('; ')}`);
}
if (mainKey) report(mainKey); else console.log('no renderer main thread found');
for (const k of gpuKeys) report(k);
for (const k of compKeys.slice(0, 2)) report(k);

// Frames the page saw.
const frames = events.filter((e) => /^(FireAnimationFrame|Animation Frame Fired|RequestAnimationFrame)$/.test(e.name) && e.ph !== 'M' && `${e.pid}:${e.tid}` === mainKey && (e.ph === 'X' || e.ph === 'B'));
const fired = events.filter((e) => e.name === 'FireAnimationFrame' && `${e.pid}:${e.tid}` === mainKey && (e.ph === 'X' || e.ph === 'B')).length;
const gpuTasks = events.filter((e) => e.name === 'GPUTask' && (e.ph === 'X' || e.ph === 'B' || e.ph === 'b'));
console.log(`\nanimation frames fired: ${fired} (${(fired / (total / 1e6)).toFixed(1)} per s); GPUTask events: ${gpuTasks.length}${gpuTasks.length ? ', total ' + (gpuTasks.reduce((a, e) => a + (e.dur || 0), 0) / 1000).toFixed(0) + ' ms' : ''}`);
const drawn = events.filter((e) => e.name === 'DrawFrame' || e.name === 'Display::DrawAndSwap').length;
console.log(`DrawFrame/DrawAndSwap events: ${drawn} (${(drawn / (total / 1e6)).toFixed(1)} per s)`);
