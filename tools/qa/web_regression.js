#!/usr/bin/env node
/*
 * Web regression (plan batch R5, production/qa/regression-suite-plan.md).
 * Serves a Godot web export with COOP/COEP headers, boots it in headless Chromium and checks:
 *   1. page loads and a <canvas> appears
 *   2. no console errors / page errors beyond the known set_input_as_handled "!is_inside_tree()" one
 *   3. screenshots: desktop 1280x720, touch 1024x600, 1180x820, 800x1280 -> <out>/
 * Pixel/DOM-free: screenshots are retained as evidence only, never diffed.
 * Tab-height and attention-fold checks are NOT automated (no robust way without a DOM); see web_regression.md.
 *
 * Usage: node tools/qa/web_regression.js <web-export-dir> [--out dir] [--boot-wait ms] [--port n]
 * Exit 0 = pass, 1 = assertion failed, 2 = usage/infra error.
 */
'use strict';
const fs = require('fs');
const path = require('path');
const http = require('http');
const { chromium } = require('playwright');

const argv = process.argv.slice(2);
function opt(name, dflt) { const i = argv.indexOf('--' + name); return i < 0 ? dflt : argv[i + 1]; }
const dir = argv.find((a, i) => !a.startsWith('--') && !(i > 0 && argv[i - 1].startsWith('--')));
if (!dir || !fs.existsSync(path.join(dir, 'index.html'))) {
  console.error('usage: node web_regression.js <web-export-dir containing index.html> [--out dir] [--boot-wait ms] [--port n]');
  process.exit(2);
}
const ROOT = path.resolve(dir);
const OUT = path.resolve(opt('out', 'production/qa/evidence/web-regression'));
const BOOT_WAIT = Number(opt('boot-wait', 15000));
const PORT = Number(opt('port', 0));
const KNOWN = [/set_input_as_handled/];
// Browser noise unrelated to game code (no favicon in the export, GPU stall warnings are not type 'error').
const IGNORE = [/favicon/i, /Failed to load resource.*404.*favicon/i];

const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream',
  '.png': 'image/png', '.svg': 'image/svg+xml', '.json': 'application/json', '.css': 'text/css', '.ico': 'image/x-icon' };

function serve() {
  const srv = http.createServer((req, res) => {
    let p = decodeURIComponent(req.url.split('?')[0]);
    if (p.endsWith('/')) p += 'index.html';
    const f = path.normalize(path.join(ROOT, p));
    const hdr = { 'Cross-Origin-Opener-Policy': 'same-origin', 'Cross-Origin-Embedder-Policy': 'require-corp',
      'Cross-Origin-Resource-Policy': 'same-origin', 'Cache-Control': 'no-store' };
    if (!f.startsWith(ROOT + path.sep) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { res.writeHead(404, hdr); return res.end('not found'); }
    res.writeHead(200, Object.assign({ 'Content-Type': MIME[path.extname(f)] || 'application/octet-stream' }, hdr));
    fs.createReadStream(f).pipe(res);
  });
  return new Promise((r) => srv.listen(PORT, '127.0.0.1', () => r(srv)));
}

const VIEWPORTS = [
  { tag: 'desktop-1280x720', w: 1280, h: 720, touch: false },
  { tag: 'touch-1024x600', w: 1024, h: 600, touch: true },
  { tag: 'touch-1180x820', w: 1180, h: 820, touch: true },
  { tag: 'touch-800x1280', w: 800, h: 1280, touch: true },
];

const results = [];
function check(name, ok, detail) { results.push({ name, ok, detail }); console.log((ok ? 'PASS ' : 'FAIL ') + name + (detail ? ' -- ' + detail : '')); }

async function run(url, vp) {
  const browser = await chromium.launch({ headless: true, args: ['--no-sandbox', '--disable-dev-shm-usage', '--use-angle=swiftshader',
    '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist', '--enable-webgl', '--autoplay-policy=no-user-gesture-required'] });
  try {
    const ctx = await browser.newContext({ viewport: { width: vp.w, height: vp.h }, hasTouch: vp.touch, isMobile: false, deviceScaleFactor: 1 });
    const page = await ctx.newPage();
    const errors = [];
    page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
    page.on('pageerror', (e) => errors.push('pageerror: ' + e.message));
    let loaded = true;
    try { await page.goto(url, { waitUntil: 'load', timeout: 60000 }); } catch (e) { loaded = false; errors.push('goto: ' + e.message); }
    check(`[${vp.tag}] page loads`, loaded);
    let canvas = false;
    try { await page.waitForSelector('canvas', { timeout: 120000 }); canvas = true; } catch (e) { /* reported below */ }
    check(`[${vp.tag}] canvas present`, canvas);
    await page.waitForTimeout(BOOT_WAIT); // engine + pck load, menu draws (SwiftShader is slow)
    await page.mouse.click(Math.round(vp.w / 2), Math.round(vp.h / 2)); // focus gate
    await page.waitForTimeout(1500);
    fs.mkdirSync(OUT, { recursive: true });
    const f = path.join(OUT, `menu-${vp.tag}.png`);
    await page.screenshot({ path: f });
    check(`[${vp.tag}] screenshot saved`, fs.existsSync(f) && fs.statSync(f).size > 1000, f);
    const bad = errors.filter((e) => !KNOWN.some((k) => k.test(e)) && !IGNORE.some((k) => k.test(e)));
    check(`[${vp.tag}] no console errors beyond known`, bad.length === 0, bad.slice(0, 3).join(' | '));
    await ctx.close();
  } finally { await browser.close(); }
}

(async () => {
  const srv = await serve();
  const url = `http://127.0.0.1:${srv.address().port}/index.html`;
  console.log('serving', ROOT, 'at', url, '-> out', OUT);
  try { for (const vp of VIEWPORTS) await run(url, vp); }
  catch (e) { check('harness ran without exception', false, e.message); }
  srv.close();
  const failed = results.filter((r) => !r.ok).length;
  fs.mkdirSync(OUT, { recursive: true });
  fs.writeFileSync(path.join(OUT, 'results.json'), JSON.stringify(results, null, 2));
  console.log(`${results.length - failed}/${results.length} checks passed`);
  process.exit(failed ? 1 : 0);
})();
