// Runs inside the page (injected before the app starts by measure.js --probe 1).
// Wraps every WebGL2 context: splits a frame into passes at every framebuffer change, counts draw calls,
// triangles and instances per pass, and times each pass on the GPU with EXT_disjoint_timer_query_webgl2.
// A frame ends at OffscreenCanvas.transferToImageBitmap. window.__glProbe.dump() returns the last frames.
(() => {
  const P = (window.__glProbe = { ctxs: [], frames: [] });
  const MAX_FRAMES = 60;
  const TRI = 0x0004, STRIP = 0x0005, FAN = 0x0006;
  const trisOf = (mode, count) => (mode === TRI ? count / 3 : mode === STRIP || mode === FAN ? Math.max(0, count - 2) : 0);

  function wrap(gl) {
    if (gl.__probed) return;
    gl.__probed = true;
    const ext = gl.getExtension('EXT_disjoint_timer_query_webgl2');
    const st = { id: P.ctxs.length, gl, ext, fbos: new WeakMap(), nextFbo: 1, cur: null, pass: null, passes: [], vp: [0, 0, 0, 0], pool: [], pending: [], frames: 0 };
    P.ctxs.push(st);
    const wrapFn = (name, make) => {
      const orig = gl[name];
      if (typeof orig !== 'function') return;
      const bound = orig.bind(gl);
      gl[name] = make(bound);
    };
    const fboId = (fb) => (fb ? (st.fbos.get(fb) || (st.fbos.set(fb, st.nextFbo), st.nextFbo++, st.fbos.get(fb))) : 0);
    const endPass = () => {
      if (!st.pass) return;
      if (st.pass.q) gl.endQuery(ext.TIME_ELAPSED_EXT);
      st.pass = null;
    };
    const startPass = () => {
      const p = { fb: fboId(st.cur), vp: st.vp.slice(2), d: 0, t: 0, i: 0, clears: 0, q: null, ms: null };
      if (ext) {
        p.q = st.pool.pop() || gl.createQuery();
        gl.beginQuery(ext.TIME_ELAPSED_EXT, p.q);
      }
      st.passes.push(p);
      st.pass = p;
    };
    const active = () => { if (!st.pass) startPass(); return st.pass; };

    wrapFn('bindFramebuffer', (f) => (target, fb) => {
      if (fb !== st.cur) { endPass(); st.cur = fb; }
      return f(target, fb);
    });
    wrapFn('viewport', (f) => (x, y, w, h) => { st.vp = [x, y, w, h]; return f(x, y, w, h); });
    for (const n of ['drawElements', 'drawArrays']) wrapFn(n, (f) => (mode, a, b, c) => {
      const p = active(); p.d++; p.i++; p.t += trisOf(mode, n === 'drawArrays' ? b : a); return f(mode, a, b, c);
    });
    for (const n of ['drawElementsInstanced', 'drawArraysInstanced']) wrapFn(n, (f) => (mode, a, b, c, inst) => {
      const p = active(); const count = n === 'drawArraysInstanced' ? b : a; const k = n === 'drawArraysInstanced' ? c : inst;
      p.d++; p.i += k; p.t += trisOf(mode, count) * k; return f(mode, a, b, c, inst);
    });
    wrapFn('drawRangeElements', (f) => (mode, s, e, count, type, off) => { const p = active(); p.d++; p.i++; p.t += trisOf(mode, count); return f(mode, s, e, count, type, off); });
    for (const n of ['clear', 'clearBufferfv', 'clearBufferfi', 'clearBufferiv', 'clearBufferuiv', 'blitFramebuffer']) wrapFn(n, (f) => (...a) => { active().clears++; return f(...a); });

    // Graphics memory in use (textures, render buffers, vertex data), estimated from the calls: a level of a
    // texture counts width x height x bytes per pixel, generateMipmap adds a third, deletes give it back.
    const BPP = { 0x8058: 4, 0x8051: 3, 0x8C41: 4, 0x8C43: 4, 0x8D62: 2, 0x8056: 2, 0x8057: 2, 0x8229: 1, 0x822B: 2, 0x822D: 2, 0x822F: 4, 0x8814: 16, 0x881A: 8,
      0x881B: 6, 0x8815: 12, 0x8C3A: 4, 0x8C3D: 4, 0x81A5: 2, 0x81A6: 3, 0x81A7: 4, 0x8CAC: 4, 0x88F0: 4, 0x8D48: 1, 0x1908: 4, 0x1907: 3, 0x1909: 1, 0x190A: 2, 0x1903: 1,
      0x8232: 1, 0x8234: 2, 0x8F94: 1, 0x8F95: 2, 0x8F97: 4, 0x8C42: 3, 0x8D7C: 4, 0x8D7D: 3, 0x8059: 4, 0x8DAF: 4 };
    const mem = (st.mem = { tex: 0, rb: 0, buf: 0, peak: 0, textures: 0 });
    const texOf = new WeakMap(), bufOf = new WeakMap(), rbOf = new WeakMap();
    const live = (st.live = new Set());
    const bound = {}; let boundBuf = {}; let boundRb = null;
    const total = () => mem.tex + mem.rb + mem.buf;
    const bump = () => { if (total() > mem.peak) mem.peak = total(); };
    const addTex = (t, bytes) => { if (!t) return; const i = texOf.get(t) || { bytes: 0, w: 0, h: 0, bpp: 4 }; i.bytes += bytes; texOf.set(t, i); mem.tex += bytes; bump(); };
    wrapFn('createTexture', (f) => () => { const t = f(); if (t) { const i = { bytes: 0, w: 0, h: 0, bpp: 4, fmt: 0, levels: 0, target: 0 }; texOf.set(t, i); live.add(i); mem.textures++; } return t; });
    wrapFn('bindTexture', (f) => (target, t) => { bound[target] = t; return f(target, t); });
    wrapFn('deleteTexture', (f) => (t) => { const i = t && texOf.get(t); if (i) { mem.tex -= i.bytes; mem.textures--; live.delete(i); texOf.delete(t); } return f(t); });
    wrapFn('texStorage2D', (f) => (target, levels, fmt, w, h) => {
      let b = 0; for (let l = 0; l < levels; l++) b += Math.max(1, w >> l) * Math.max(1, h >> l) * (BPP[fmt] || 4);
      { const i = texOf.get(bound[target]); if (i) { i.w = w; i.h = h; i.fmt = fmt; i.levels = levels; i.bpp = BPP[fmt] || 4; } }
      addTex(bound[target], b); return f(target, levels, fmt, w, h);
    });
    wrapFn('texStorage3D', (f) => (target, levels, fmt, w, h, d) => {
      let b = 0; for (let l = 0; l < levels; l++) b += Math.max(1, w >> l) * Math.max(1, h >> l) * d * (BPP[fmt] || 4);
      addTex(bound[target], b); return f(target, levels, fmt, w, h, d); });
    wrapFn('texImage2D', (f) => (target, level, fmt, a, b, c, d, e, g) => {
      let w, h;
      if (typeof c === 'number' && g !== undefined || typeof c === 'number' && typeof d === 'number') { w = a; h = b; } else { const src = e === undefined ? d : g; w = (src && (src.width || src.videoWidth)) || 0; h = (src && (src.height || src.videoHeight)) || 0; }
      const t = bound[target]; const i = t && texOf.get(t);
      if (i) { if (level === 0) { i.w = w; i.h = h; i.bpp = BPP[fmt] || 4; i.fmt = fmt; } i.levels++; addTex(t, w * h * (BPP[fmt] || 4)); }
      return f(target, level, fmt, a, b, c, d, e, g);
    });
    wrapFn('generateMipmap', (f) => (target) => { const t = bound[target]; const i = t && texOf.get(t); if (i && i.w) addTex(t, Math.round(i.w * i.h * i.bpp / 3)); return f(target); });
    wrapFn('bindBuffer', (f) => (target, b) => { boundBuf[target] = b; return f(target, b); });
    wrapFn('bufferData', (f) => (target, data, usage, ...r) => {
      const b = boundBuf[target]; const old = (b && bufOf.get(b)) || 0;
      const size = typeof data === 'number' ? data : (data && (data.byteLength || 0)) || 0;
      if (b) { bufOf.set(b, size); mem.buf += size - old; bump(); }
      return f(target, data, usage, ...r);
    });
    wrapFn('deleteBuffer', (f) => (b) => { if (b && bufOf.has(b)) { mem.buf -= bufOf.get(b); bufOf.delete(b); } return f(b); });
    wrapFn('bindRenderbuffer', (f) => (target, rb) => { boundRb = rb; return f(target, rb); });
    for (const n of ['renderbufferStorage', 'renderbufferStorageMultisample']) wrapFn(n, (f) => (...a) => {
      const ms = n === 'renderbufferStorage' ? 1 : Math.max(1, a[1]); const [fmt, w, h] = n === 'renderbufferStorage' ? [a[1], a[2], a[3]] : [a[2], a[3], a[4]];
      const old = (boundRb && rbOf.get(boundRb)) || 0; const size = w * h * (BPP[fmt] || 4) * ms;
      if (boundRb) { rbOf.set(boundRb, size); mem.rb += size - old; bump(); }
      return f(...a);
    });
    wrapFn('deleteRenderbuffer', (f) => (rb) => { if (rb && rbOf.has(rb)) { mem.rb -= rbOf.get(rb); rbOf.delete(rb); } return f(rb); });

    st.endFrame = () => {
      endPass();
      const passes = st.passes; st.passes = []; st.frames++;
      if (passes.length) st.pending.push({ passes, no: st.frames });
      poll(st);
    };
  }

  function poll(st) {
    const { gl, ext } = st;
    while (st.pending.length) {
      const fr = st.pending[0];
      if (ext) {
        if (!fr.passes.every((p) => !p.q || gl.getQueryParameter(p.q, gl.QUERY_RESULT_AVAILABLE))) {
          if (st.pending.length > 12) { for (const p of fr.passes) if (p.q) st.pool.push(p.q); st.pending.shift(); continue; }
          break;
        }
        const disjoint = gl.getParameter(ext.GPU_DISJOINT_EXT);
        for (const p of fr.passes) { if (p.q) { p.ms = disjoint ? null : gl.getQueryParameter(p.q, gl.QUERY_RESULT) / 1e6; st.pool.push(p.q); p.q = null; } }
      }
      st.pending.shift();
      P.frames.push({ ctx: st.id, no: fr.no, passes: fr.passes.map((p) => ({ fb: p.fb, vp: p.vp, d: p.d, t: Math.round(p.t), i: p.i, clears: p.clears, ms: p.ms })) });
      if (P.frames.length > MAX_FRAMES * Math.max(1, P.ctxs.length)) P.frames.shift();
    }
  }

  for (const C of [HTMLCanvasElement, OffscreenCanvas]) {
    const orig = C.prototype.getContext;
    C.prototype.getContext = function (type, ...rest) {
      const ctx = orig.call(this, type, ...rest);
      if (ctx && (type === 'webgl2' || type === 'webgl')) wrap(ctx);
      return ctx;
    };
  }
  const t2i = OffscreenCanvas.prototype.transferToImageBitmap;
  OffscreenCanvas.prototype.transferToImageBitmap = function () {
    for (const st of P.ctxs) if (st.gl.canvas === this) st.endFrame();
    return t2i.call(this);
  };
  P.dump = () => ({ ctxs: P.ctxs.map((s) => ({ id: s.id, frames: s.frames, timer: !!s.ext })), frames: P.frames });
  // The live textures grouped by size and format: [{w, h, fmt, count, MB}], biggest first.
  P.textureGroups = () => P.ctxs.map((s) => { const g = {}; for (const i of s.live) { const k = i.w + 'x' + i.h + ' fmt 0x' + i.fmt.toString(16) + ' levels ' + i.levels; (g[k] = g[k] || { key: k, count: 0, MB: 0 }); g[k].count++; g[k].MB += i.bytes / 1048576; } return Object.values(g).map((x) => ({ ...x, MB: +x.MB.toFixed(1) })).sort((a, b) => b.MB - a.MB).slice(0, 14); });
  P.reset = () => { P.frames.length = 0; };
  // MB now and at most so far, per context: textures, render buffers, vertex and index data.
  P.memory = () => P.ctxs.map((s) => ({ id: s.id, textures: s.mem.textures, texMB: +(s.mem.tex / 1048576).toFixed(1), renderbufferMB: +(s.mem.rb / 1048576).toFixed(1), bufferMB: +(s.mem.buf / 1048576).toFixed(1), totalMB: +((s.mem.tex + s.mem.rb + s.mem.buf) / 1048576).toFixed(1), peakMB: +(s.mem.peak / 1048576).toFixed(1) }));
})();
