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
  P.reset = () => { P.frames.length = 0; };
})();
