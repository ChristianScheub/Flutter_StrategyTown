// Injected by measure.js with `--rafstack 1`: counts who asks for animation frames (the stacks of the requestAnimationFrame
// calls), so a page that renders more often than its frame cap allows can be traced to the code that wakes it.
(() => {
  Error.stackTraceLimit = 40;
  const raw = window.requestAnimationFrame.bind(window);
  window.__rafStacks = new Map();
  window.__rafStackOn = false;
  window.requestAnimationFrame = (cb) => {
    if (window.__rafStackOn) {
      const s = new Error().stack.split('\n').slice(2).join('\n');
      window.__rafStacks.set(s, (window.__rafStacks.get(s) || 0) + 1);
    }
    return raw(cb);
  };
})();
