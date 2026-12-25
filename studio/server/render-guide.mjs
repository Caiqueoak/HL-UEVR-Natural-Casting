// Renders the guide inside the game from the current gestures: `npm run guide`.
// 1. The generator plays the reference motions through the shipped rules.
// 2. A hidden browser draws them with the Studio's scene.
// 3. tools/guide/render_tutorial.py puts the pictures on the pages.
import { execFileSync, spawn } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, join, resolve } from 'node:path';
import { createServer } from 'vite';
import { GENERATOR, STUDIO } from './python.mjs';

const PYTHON = process.env.PYTHON || (process.platform === 'win32' ? 'python' : 'python3');
const PAGES = resolve(STUDIO, '../tools/guide/render_tutorial.py');
const CAPTURES = resolve(STUDIO, 'data/guide');
const LIMIT_MS = 10 * 60 * 1000;
const BROWSERS = [
  process.env.CHROME, 'C:/Program Files/Google/Chrome/Application/chrome.exe',
  'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', '/usr/bin/google-chrome', '/usr/bin/chromium',
];

const python = (...args) => execFileSync(PYTHON, ['-B', ...args], { cwd: STUDIO, encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'] });

const browserPath = BROWSERS.find(path => path && existsSync(path));
if (!browserPath) throw new Error('No Chrome or Edge found. Set CHROME to its path.');
python(join(GENERATOR, 'generate.py'), '--references-only', '--check');
const plan = python(PAGES, '--plan');
rmSync(CAPTURES, { recursive: true, force: true });
mkdirSync(CAPTURES, { recursive: true });

const server = await createServer({
  root: STUDIO, configFile: false, base: './', logLevel: 'error', publicDir: false,
  server: { host: '127.0.0.1', port: 5190, hmr: false, watch: null }, cacheDir: join(STUDIO, 'node_modules/.vite-guide'),
});
await server.listen();
const profile = mkdtempSync(join(tmpdir(), 'guide-browser-'));
let browser;
try {
  await new Promise((done, failed) => {
    const timer = setTimeout(() => failed(new Error('The browser took too long')), LIMIT_MS);
    const finish = error => { clearTimeout(timer); if (error) failed(error); else done(); };
    server.middlewares.stack.unshift({ route: '/captures', handle: (request, response) => receive(request, response, plan, finish) });
    browser = spawn(browserPath, [
      '--headless=new', `--user-data-dir=${profile}`, '--no-first-run', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--window-size=900,900',
      new URL('guide.html', server.resolvedUrls.local[0]).href,
    ], { stdio: 'ignore', windowsHide: true });
    browser.once('error', finish);
  });
} finally {
  if (browser?.exitCode === null) await new Promise(closed => { browser.once('exit', closed); browser.kill(); });
  await server.close();
  rmSync(profile, { recursive: true, force: true, maxRetries: 20, retryDelay: 250 });
}
process.stdout.write(python(PAGES, '--captures', CAPTURES));

async function receive(request, response, planText, finish) {
  const name = basename(new URL(request.url, 'http://guide').pathname);
  if (request.method === 'GET') { response.setHeader('Content-Type', 'application/json'); response.end(planText); return; }
  const chunks = [];
  for await (const chunk of request) chunks.push(chunk);
  const body = Buffer.concat(chunks);
  response.end();
  if (name === 'error') { finish(new Error(body.toString())); return; }
  writeFileSync(join(CAPTURES, name), body);
  if (name === 'captures.json') finish();
}
