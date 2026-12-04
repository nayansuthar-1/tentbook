import { createServer } from 'node:http';
import { readFile, mkdtemp, rm } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve, sep } from 'node:path';
import { spawn } from 'node:child_process';
import { setTimeout as delay } from 'node:timers/promises';

const root = process.env.WEB_BUILD_DIR
  ? resolve(process.env.WEB_BUILD_DIR)
  : resolve(import.meta.dirname, '..', 'build', 'web');
const chromePath = process.env.CHROME_PATH ??
  'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe';
const types = { '.html': 'text/html', '.js': 'text/javascript',
  '.json': 'application/json', '.wasm': 'application/wasm',
  '.bin': 'application/octet-stream', '.ttf': 'font/ttf', '.otf': 'font/otf' };

function extension(path) {
  const match = /\.[^.]+$/.exec(path);
  return match?.[0] ?? '';
}

if (!existsSync(join(root, 'index.html')) || !existsSync(chromePath)) {
  throw new Error('Build the web app and set CHROME_PATH if Chrome is elsewhere.');
}

const server = createServer(async (request, response) => {
  const pathname = decodeURIComponent(new URL(request.url, 'http://localhost').pathname);
  let file = resolve(root, `.${pathname === '/' ? '/index.html' : pathname}`);
  if (file !== root && !file.startsWith(root + sep)) {
    response.writeHead(403).end();
    return;
  }
  try {
    const bytes = await readFile(file);
    response.writeHead(200, { 'content-type': types[extension(file)] ??
      'application/octet-stream' }).end(bytes);
  } catch (_) {
    file = join(root, 'index.html');
    response.writeHead(200, { 'content-type': 'text/html' })
      .end(await readFile(file));
  }
});
await new Promise((accept) => server.listen(0, '127.0.0.1', accept));
const appUrl = `http://127.0.0.1:${server.address().port}/`;
const profile = await mkdtemp(join(tmpdir(), 'tentbook-web-check-'));
const chrome = spawn(chromePath, [
  '--headless=new', '--disable-gpu', '--no-first-run',
  '--no-default-browser-check', '--remote-debugging-port=0',
  `--user-data-dir=${profile}`, 'about:blank',
], { windowsHide: true, stdio: 'ignore' });

let socket;
try {
  let port;
  for (let attempt = 0; attempt < 100; attempt++) {
    try {
      port = Number((await readFile(join(profile, 'DevToolsActivePort'), 'utf8'))
        .split(/\r?\n/)[0]);
      break;
    } catch (_) {
      await delay(200);
    }
  }
  if (!port) throw new Error('Chrome DevTools did not start');
  const targets = await (await fetch(`http://127.0.0.1:${port}/json`)).json();
  const target = targets.find((entry) => entry.type === 'page');
  if (!target) throw new Error('Chrome page target missing');
  socket = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((accept, reject) => {
    socket.onopen = accept;
    socket.onerror = reject;
  });
  let sequence = 0;
  const pending = new Map();
  const consoleEvents = [];
  socket.onmessage = (event) => {
    const message = JSON.parse(event.data);
    if (message.method === 'Runtime.consoleAPICalled') {
      consoleEvents.push(message.params.args.map((arg) => arg.value ??
        arg.description ?? '').join(' '));
    }
    if (!message.id || !pending.has(message.id)) return;
    const { accept, reject } = pending.get(message.id);
    pending.delete(message.id);
    message.error ? reject(Error(message.error.message)) : accept(message.result);
  };
  function command(method, params = {}) {
    return new Promise((accept, reject) => {
      const id = ++sequence;
      pending.set(id, { accept, reject });
      socket.send(JSON.stringify({ id, method, params }));
    });
  }
  async function evaluate(expression) {
    const result = await command('Runtime.evaluate', {
      expression, awaitPromise: true, returnByValue: true,
    });
    if (result.exceptionDetails) throw Error(result.exceptionDetails.text);
    return result.result.value;
  }
  async function until(expression) {
    for (let attempt = 0; attempt < 150; attempt++) {
      try {
        const value = await evaluate(expression);
        if (value) return value;
      } catch (_) { /* Navigation can replace the execution context. */ }
      await delay(200);
    }
    throw new Error(`Browser condition did not complete: ${expression}`);
  }
  async function untilConsole(marker) {
    for (let attempt = 0; attempt < 150; attempt++) {
      if (consoleEvents.some((entry) => entry.includes(marker))) return;
      if (consoleEvents.some((entry) => entry.includes('DRIFT_PROBE_FAILED'))) {
        throw new Error(consoleEvents.join(' | '));
      }
      await delay(200);
    }
    throw new Error(`Browser console did not report ${marker}: ${consoleEvents.join(' | ')}`);
  }
  await command('Page.enable');
  await command('Runtime.enable');
  await command('Network.enable');
  await command('Page.navigate', { url: appUrl });
  await until("document.querySelector('flutter-view') !== null");
  if (process.env.DRIFT_PROBE === '1') {
    await untilConsole('DRIFT_PROBE_CREATED');
  }
  await until("navigator.serviceWorker.controller !== null");
  const shellCached = await until(`caches.open('tentbook-app-shell-v1')
    .then(cache => cache.match('./main.dart.js')).then(Boolean)`);
  if (!shellCached) throw new Error('Web shell was not cached');
  await evaluate(`new Promise((accept, reject) => {
    const request = indexedDB.open('tentbook-phase7-probe', 1);
    request.onupgradeneeded = () => request.result.createObjectStore('values');
    request.onerror = () => reject(request.error);
    request.onsuccess = () => {
      const db = request.result;
      const tx = db.transaction('values', 'readwrite');
      tx.objectStore('values').put('persisted', 'check');
      tx.oncomplete = () => { db.close(); accept(true); };
      tx.onerror = () => reject(tx.error);
    };
  })`);
  await command('Network.emulateNetworkConditions', {
    offline: true, latency: 0, downloadThroughput: 0, uploadThroughput: 0,
  });
  consoleEvents.length = 0;
  await command('Page.reload');
  await until("document.querySelector('flutter-view') !== null");
  if (process.env.DRIFT_PROBE === '1') {
    await untilConsole('DRIFT_PROBE_RELOADED');
  }
  const persisted = await evaluate(`new Promise((accept, reject) => {
    const request = indexedDB.open('tentbook-phase7-probe', 1);
    request.onerror = () => reject(request.error);
    request.onsuccess = () => {
      const db = request.result;
      const tx = db.transaction('values');
      const get = tx.objectStore('values').get('check');
      get.onsuccess = () => { db.close(); accept(get.result); };
      get.onerror = () => reject(get.error);
    };
  })`);
  if (persisted !== 'persisted') throw new Error('Browser storage did not survive reload');
  console.log('Offline web reload and browser storage persistence passed.');
} finally {
  socket?.close();
  chrome.kill();
  await new Promise((accept) => server.close(accept));
  const safeTempRoot = resolve(tmpdir());
  const safeProfile = resolve(profile);
  if (safeProfile.startsWith(safeTempRoot + sep) &&
      safeProfile.slice(safeTempRoot.length + 1).startsWith('tentbook-web-check-')) {
    try { await rm(safeProfile, { recursive: true, force: true }); } catch (_) {}
  }
}
