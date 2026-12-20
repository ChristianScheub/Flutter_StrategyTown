// Minimal Chrome DevTools Protocol client and Chrome launcher (Node 22+, no packages).
const { spawn, execSync } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

class Cdp {
  constructor(ws) {
    this.ws = ws;
    this.nextId = 1;
    this.pending = new Map();
    this.handlers = [];
    ws.addEventListener('message', (ev) => {
      const msg = JSON.parse(ev.data);
      if (msg.id) {
        const p = this.pending.get(msg.id);
        if (!p) return;
        this.pending.delete(msg.id);
        msg.error ? p.reject(new Error(msg.error.message + ' (' + p.method + ')')) : p.resolve(msg.result);
      } else {
        for (const h of this.handlers) h(msg);
      }
    });
  }
  static async connect(url) {
    const ws = new WebSocket(url);
    await new Promise((res, rej) => { ws.addEventListener('open', res); ws.addEventListener('error', rej); });
    return new Cdp(ws);
  }
  send(method, params = {}, sessionId) {
    const id = this.nextId++;
    const msg = { id, method, params };
    if (sessionId) msg.sessionId = sessionId;
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject, method });
      this.ws.send(JSON.stringify(msg));
      setTimeout(() => { if (this.pending.delete(id)) reject(new Error('timeout: ' + method)); }, 90000);
    });
  }
  on(fn) { this.handlers.push(fn); }
  close() { this.ws.close(); }
}

// Two scenes drawing at once, or any other heavy load, spoil every number: refuse to start while a
// Chrome of an earlier run is alive, and say how busy the machine is.
function checkQuiet() {
  const mains = execSync('ps -axo pid,args', { encoding: 'utf8' }).split('\n')
    .filter((l) => /rm-chrome-/.test(l) && /remote-debugging-port/.test(l) && !/Helper/.test(l) && !/grep|ps -axo/.test(l));
  if (mains.length) throw new Error('A Chrome of an earlier run is still alive (kill it first):\n' + mains.join('\n'));
  const load = execSync("ps -A -o pcpu= | awk '{s+=$1} END {print s}'", { encoding: 'utf8' }).trim();
  const top = execSync('ps -A -r -o pcpu=,comm= | head -3', { encoding: 'utf8' }).trim().replace(/\s+/g, ' ');
  console.error(`machine load before start: ${load} % CPU summed over all processes; busiest: ${top}`);
}

// Starts a headed Chrome with a fresh profile and returns a session on its first page.
async function launch({ width = 1280, height = 700, dpr = 0, port = 9333, args = [], url = 'about:blank' } = {}) {
  checkQuiet();
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'rm-chrome-'));
  const proc = spawn(CHROME, [
    `--remote-debugging-port=${port}`,
    `--user-data-dir=${dir}`,
    `--window-size=${width},${height + 100}`,
    '--window-position=0,0',
    '--no-first-run',
    '--no-default-browser-check',
    // Keep rendering at full rate when the window is covered or in the background.
    '--disable-backgrounding-occluded-windows',
    '--disable-renderer-backgrounding',
    '--disable-background-timer-throttling',
    '--disable-features=CalculateNativeWinOcclusion',
    '--ignore-gpu-blocklist',
    ...args,
    url,
  ], { stdio: 'ignore' });
  const stop = () => { try { proc.kill(); } catch {} };
  process.on('exit', stop);
  for (const sig of ['SIGINT', 'SIGTERM']) process.on(sig, () => { stop(); process.exit(1); });
  let version;
  for (let i = 0; i < 100; i++) {
    try { version = await (await fetch(`http://127.0.0.1:${port}/json/version`)).json(); break; } catch { await sleep(200); }
  }
  if (!version) throw new Error('Chrome did not start');
  const browser = await Cdp.connect(version.webSocketDebuggerUrl);
  const { targetInfos } = await browser.send('Target.getTargets');
  const target = targetInfos.find((t) => t.type === 'page');
  const { sessionId } = await browser.send('Target.attachToTarget', { targetId: target.targetId, flatten: true });
  const page = {
    cdp: browser,
    sessionId,
    send: (m, p) => browser.send(m, p, sessionId),
    async eval(expression) {
      const r = await browser.send('Runtime.evaluate', { expression, awaitPromise: true, returnByValue: true }, sessionId);
      if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
      return r.result.value;
    },
  };
  await page.send('Page.enable');
  await page.send('Runtime.enable');
  // dpr 0: the screen's own ratio and the window's own size (no emulation, which breaks screenshots).
  // Otherwise the page is emulated at width x height and that ratio (a phone, for example).
  page.emulate = async () => { if (dpr) await page.send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: dpr, mobile: dpr > 2 }); };
  await page.emulate();
  return {
    browser, page, proc, dir,
    async close() {
      try { await browser.send('Browser.close'); } catch {}
      try { proc.kill(); } catch {}
      try { fs.rmSync(dir, { recursive: true, force: true }); } catch {}
    },
  };
}

module.exports = { Cdp, launch, sleep };
