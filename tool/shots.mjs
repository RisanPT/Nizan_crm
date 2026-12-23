// Used by tool/shots.sh (run that, not this). Serves .ux/_web and takes Playwright screenshots.
//   node tool/shots.mjs shoot <folder>               every route in tool/shots_routes.txt × size → .ux/<folder>/
//                                                    (signed in with .ux/.auth/state.json if it exists)
//   node tool/shots.mjs shoot <folder> all|<roles…>  per role: routes in tool/shots_routes/<role>.txt, signed in with
//                                                    .ux/.auth/<role>.json (tool/shots_backend.sh) → .ux/<folder>/<role>/
//   node tool/shots.mjs login                        headed Chrome; you sign in; saves .ux/.auth/state.json
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import readline from 'node:readline';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const require = createRequire(path.join(root, '.ux/.tooling/package.json'));
const { chromium } = require('playwright-core');

const [mode, folder, ...roleArgs] = process.argv.slice(2);
const webDir = path.join(root, '.ux/_web');
const mediaDir = path.join(root, '.ux/_media');
const authDir = path.join(root, '.ux/.auth');
const port = Number(process.env.SHOTS_PORT || 8765);
const base = `http://localhost:${port}`;
const routesFile = path.resolve(root, process.env.SHOTS_ROUTES || 'tool/shots_routes.txt');
const waitMs = Number(process.env.SHOTS_WAIT_MS || 2500);
const browserName = process.env.SHOTS_BROWSER || 'chrome';
const jobs = Math.max(1, Number(process.env.SHOTS_JOBS || 3));
const bottomShots = process.env.SHOTS_BOTTOM !== '0';

const ALL_SIZES = [
  { w: 360, h: 800 },
  { w: 390, h: 844 },
  { w: 430, h: 932 },
  { w: 560, h: 900 },
  { w: 1024, h: 768 },
  { w: 1440, h: 900 },
];
// SHOTS_SIZES=360,390 limits the run to those widths.
const SIZES = process.env.SHOTS_SIZES
  ? ALL_SIZES.filter(({ w }) => process.env.SHOTS_SIZES.split(',').map(Number).includes(w))
  : ALL_SIZES;
// Phones get an Android Chrome user agent, touch and 2× pixels, so Flutter treats them like a real phone.
const PHONE_UA =
  'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';

const TYPES = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.mjs': 'text/javascript',
  '.json': 'application/json', '.wasm': 'application/wasm', '.css': 'text/css', '.png': 'image/png',
  '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.gif': 'image/gif', '.webp': 'image/webp',
  '.svg': 'image/svg+xml', '.ico': 'image/x-icon', '.ttf': 'font/ttf', '.otf': 'font/otf',
  '.woff': 'font/woff', '.woff2': 'font/woff2', '.map': 'application/json',
};

function serve() {
  const server = http.createServer((req, res) => {
    const pathname = decodeURIComponent(new URL(req.url, base).pathname);
    // Test pictures made by tool/shots_backend/seed.mjs (portfolio tiles).
    if (pathname.startsWith('/shots-media/')) {
      const media = path.normalize(path.join(mediaDir, pathname.slice('/shots-media/'.length)));
      if (!media.startsWith(mediaDir) || !fs.existsSync(media)) return res.writeHead(404).end();
      res.writeHead(200, { 'Content-Type': TYPES[path.extname(media)] || 'application/octet-stream', 'Access-Control-Allow-Origin': '*' });
      return fs.createReadStream(media).pipe(res);
    }
    let file = path.normalize(path.join(webDir, pathname));
    if (!file.startsWith(webDir)) return res.writeHead(403).end();
    if (pathname === '/' || !fs.existsSync(file) || fs.statSync(file).isDirectory()) {
      // Unknown paths without a file extension are app routes: answer with index.html.
      if (path.extname(pathname)) return res.writeHead(404).end();
      file = path.join(webDir, 'index.html');
    }
    res.writeHead(200, {
      'Content-Type': TYPES[path.extname(file)] || 'application/octet-stream',
      'Cache-Control': file.endsWith('index.html') ? 'no-cache' : 'max-age=3600',
    });
    fs.createReadStream(file).pipe(res);
  });
  return new Promise((resolve, reject) => {
    server.once('error', (e) =>
      reject(e.code === 'EADDRINUSE' ? new Error(`Port ${port} is busy. Set SHOTS_PORT to another port.`) : e));
    server.listen(port, 'localhost', () => resolve(server));
  });
}

async function launch(headless) {
  try {
    return await chromium.launch({ headless, channel: browserName === 'chromium' ? undefined : browserName });
  } catch (e) {
    throw new Error(
      `Could not start ${browserName}: ${e.message.split('\n')[0]}\n` +
      'Install Google Chrome, or run `npx --prefix .ux/.tooling playwright-core install chromium` and set SHOTS_BROWSER=chromium.');
  }
}

// Flutter web draws to a canvas. Its semantics tree (real DOM nodes with roles and labels) is off until the
// hidden "Enable accessibility" placeholder is activated. Once it is on, Playwright can find and tap widgets.
async function enableSemantics(page) {
  const isOn = () => page.evaluate(() => document.querySelectorAll('flt-semantics').length > 0);
  for (let attempt = 0; attempt < 6; attempt++) {
    if (await isOn()) return true;
    await page.evaluate(() => {
      const ph = document.querySelector('flt-semantics-placeholder');
      if (!ph) return;
      const r = ph.getBoundingClientRect();
      ph.dispatchEvent(new MouseEvent('click', {
        bubbles: true, cancelable: true, clientX: r.left + r.width / 2, clientY: r.top + r.height / 2,
      }));
    });
    await page.waitForTimeout(500);
  }
  return isOn();
}

const currentRoute = (page) => page.evaluate(() => decodeURIComponent(location.hash.replace(/^#/, '')) || '/');

// The first route of a page loads the app; later routes only change the address hash, so the app (and its login)
// is not started again for every screenshot.
async function openRoute(page, route, first) {
  if (first) {
    await page.goto(`${base}/#${route}`, { waitUntil: 'load' });
    await page.waitForSelector('flutter-view, flt-glass-pane', { state: 'attached', timeout: 60_000 });
  } else {
    await page.evaluate((r) => { location.hash = r; }, route);
  }
  const semantics = await enableSemantics(page);
  await settle(page, first ? 8000 : 5000);
  await page.waitForTimeout(first ? waitMs : Math.round(waitMs / 2));
  return { semantics, landed: await currentRoute(page) };
}

// The app polls (notifications…), so "network idle" may never come: wait until no request has been open for 400 ms,
// or until [cap] ms have passed.
async function settle(page, cap) {
  const start = Date.now();
  let quietSince = Date.now();
  while (Date.now() - start < cap) {
    if (page.__inflight > 0) quietSince = Date.now();
    else if (Date.now() - quietSince >= 400) return;
    await page.waitForTimeout(100);
  }
}

function trackRequests(page) {
  page.__inflight = 0;
  page.on('request', () => { page.__inflight++; });
  const done = () => { page.__inflight = Math.max(0, page.__inflight - 1); };
  page.on('requestfinished', done);
  page.on('requestfailed', done);
}

function readRoutes(file) {
  const ids = fs.existsSync(path.join(authDir, 'ids.json')) ? JSON.parse(fs.readFileSync(path.join(authDir, 'ids.json'), 'utf8')) : {};
  return fs.readFileSync(file, 'utf8')
    .split('\n')
    .map((l) => l.trim())
    .filter((l) => l && !l.startsWith('#'))
    .map((l) => l.replace(/\{(\w+)\}/g, (_, k) => ids[k] ?? `{${k}}`));
}

const slug = (route) => (route === '/' ? 'home' : route.replace(/^\//, '').replace(/[^A-Za-z0-9._-]+/g, '_'));

async function runPool(tasks) {
  let next = 0;
  await Promise.all(Array.from({ length: Math.min(jobs, tasks.length) }, async () => {
    while (next < tasks.length) await tasks[next++]();
  }));
}

async function shootSet(browser, { label, routes, outDir, authFile }) {
  fs.mkdirSync(outDir, { recursive: true });
  const rows = [];
  const tasks = SIZES.map(({ w, h }) => async () => {
    const phone = w < 600;
    const context = await browser.newContext({
      viewport: { width: w, height: h },
      deviceScaleFactor: phone ? 2 : 1,
      isMobile: phone,
      hasTouch: phone,
      userAgent: phone ? PHONE_UA : undefined,
      serviceWorkers: 'block',
      storageState: authFile && fs.existsSync(authFile) ? authFile : undefined,
    });
    // On a Mac host Chrome keeps navigator.platform = "MacIntel" whatever the user agent says, and Flutter web picks its
    // platform from it: phone shots would draw the macOS look (scrollbars, small tap areas). Report Android, as a phone does.
    if (phone) {
      await context.addInitScript(() =>
        Object.defineProperty(Navigator.prototype, 'platform', { get: () => 'Linux armv8l' }));
    }
    const page = await context.newPage();
    trackRequests(page);
    const errors = [];
    page.on('pageerror', (e) => errors.push(e.message));
    let first = true;
    for (const route of routes) {
      const file = `${slug(route)}__${w}x${h}.png`;
      errors.length = 0;
      try {
        const { semantics, landed } = await openRoute(page, route, first);
        first = false;
        await page.screenshot({ path: path.join(outDir, file) });
        let bottom = null;
        if (phone && bottomShots) {
          // Scrolled to the end: shows whether the last item hides behind the bottom bar.
          await page.mouse.move(w / 2, h / 2);
          for (let i = 0; i < 6; i++) await page.mouse.wheel(0, 1500);
          // Off the page again, so no hover tooltip shows in this shot or the next route's.
          await page.mouse.move(-10, -10);
          await page.waitForTimeout(700);
          bottom = `${slug(route)}__${w}x${h}__bottom.png`;
          await page.screenshot({ path: path.join(outDir, bottom) });
        }
        const notes = [
          landed !== route ? `landed on ${landed}` : '',
          semantics ? '' : 'semantics OFF',
          errors.length ? `${errors.length} page error(s): ${errors[0].slice(0, 120)}` : '',
        ].filter(Boolean).join(' · ');
        console.log(`  ✔ ${label}${w}x${h} ${route}${notes ? '  (' + notes + ')' : ''}`);
        rows.push({ route, w, h, file, bottom, notes });
      } catch (e) {
        console.log(`  ✖ ${label}${w}x${h} ${route}: ${e.message.split('\n')[0]}`);
        rows.push({ route, w, h, file: null, notes: 'failed' });
        first = true; // start the app again on the next route
      }
    }
    await context.close();
  });
  return { tasks, rows, finish: () => writeIndex(outDir, label || folder, routes, rows) };
}

async function shoot() {
  const roles = roleArgs.includes('all')
    ? fs.readdirSync(path.join(root, 'tool/shots_routes')).filter((f) => f.endsWith('.txt')).map((f) => f.slice(0, -4)).sort()
    : roleArgs;
  const sets = roles.length
    ? roles.map((role) => {
      const authFile = path.join(authDir, `${role}.json`);
      if (!fs.existsSync(authFile)) console.log(`! No login for ${role} (.ux/.auth/${role}.json): run tool/shots_backend.sh start.`);
      return { label: `${role} `, routes: readRoutes(path.join(root, 'tool/shots_routes', `${role}.txt`)), outDir: path.join(root, '.ux', folder, role), authFile };
    })
    : [{ label: '', routes: readRoutes(routesFile), outDir: path.join(root, '.ux', folder), authFile: path.join(authDir, 'state.json') }];

  const server = await serve();
  const browser = await launch(true);
  const built = [];
  try {
    for (const set of sets) built.push(await shootSet(browser, set));
    await runPool(built.flatMap((b) => b.tasks));
  } finally {
    await browser.close();
    server.close();
  }
  built.forEach((b) => b.finish());
  const rows = built.flatMap((b) => b.rows);
  const failures = rows.filter((r) => !r.file).length;
  if (roles.length) writeRoleIndex(path.join(root, '.ux', folder), roles);
  console.log(`\n${rows.length - failures} screenshot set(s) in .ux/${folder}/ (open index.html)${failures ? `, ${failures} failed` : ''}`);
  process.exitCode = failures ? 1 : 0;
}

const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);

function writeIndex(outDir, title, routes, rows) {
  const img = (f) => `<a href="${esc(f)}"><img src="${esc(f)}" loading="lazy"></a>`;
  const cell = (r) => r && r.file
    ? `<td>${img(r.file)}${r.bottom ? img(r.bottom) : ''}${r.notes ? `<div class="n">${esc(r.notes)}</div>` : ''}</td>`
    : '<td class="n">failed</td>';
  const body = routes.map((route) =>
    `<tr><th>${esc(route)}</th>${SIZES.map(({ w, h }) => cell(rows.find((r) => r.route === route && r.w === w && r.h === h))).join('')}</tr>`).join('\n');
  fs.writeFileSync(path.join(outDir, 'index.html'), `<!doctype html><meta charset="utf-8"><title>${esc(title)}</title>
<style>body{font:13px system-ui;margin:16px}table{border-collapse:collapse}th,td{border:1px solid #ddd;padding:6px;vertical-align:top}
th{text-align:left;white-space:nowrap}img{width:180px;display:block;margin-bottom:4px}.n{color:#a33;font-size:12px;max-width:180px}</style>
<h1>${esc(title)}</h1><p>${new Date().toISOString()} · phone cells: top of the screen, then scrolled to the end</p>
<table><tr><th>route</th>${SIZES.map(({ w, h }) => `<th>${w}×${h}</th>`).join('')}</tr>
${body}</table>`);
}

function writeRoleIndex(outDir, roles) {
  fs.writeFileSync(path.join(outDir, 'index.html'), `<!doctype html><meta charset="utf-8"><title>${esc(folder)}</title>
<style>body{font:15px system-ui;margin:24px}li{margin:6px 0}</style><h1>${esc(folder)}</h1><ul>
${roles.map((r) => `<li><a href="${esc(r)}/index.html">${esc(r)}</a></li>`).join('\n')}</ul>`);
}

async function login() {
  const server = await serve();
  const browser = await launch(false);
  const authFile = path.join(authDir, 'state.json');
  try {
    const context = await browser.newContext({ viewport: { width: 1280, height: 860 }, serviceWorkers: 'block' });
    const page = await context.newPage();
    await page.goto(`${base}/#/login`);
    console.log('Sign in in the Chrome window. When your home screen shows, come back here and press Enter.');
    const rl = readline.createInterface({ input: process.stdin, output: process.stdout });
    await new Promise((resolve) => rl.question('', resolve));
    rl.close();
    fs.mkdirSync(authDir, { recursive: true });
    await context.storageState({ path: authFile });
    fs.chmodSync(authFile, 0o600);
    console.log('Saved the login to .ux/.auth/state.json (git-ignored). Run tool/shots.sh <folder> now.');
  } finally {
    await browser.close();
    server.close();
  }
}

try {
  if (mode === 'login') await login();
  else if (mode === 'shoot' && folder) await shoot();
  else throw new Error('Run tool/shots.sh (see tool/shots.sh --help).');
} catch (e) {
  console.error(`✖ ${e.message}`);
  process.exitCode = 1;
}
