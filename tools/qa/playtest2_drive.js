#!/usr/bin/env node
/*
 * Playtest-2 QA driver for the OpenTower web build (Godot canvas, no DOM UI).
 * Plan and pass/fail criteria: production/qa/playtest2-plan.md
 *
 * Usage (from the repo root; node resolves `playwright` from the global install):
 *   node tools/qa/playtest2_drive.js --step <name> [--size 1280x720] [--touch]
 *        [--url https://louisval1.github.io/OpenTower/] [--query "?perf=bigtower&speed=3"]
 *        [--profile /tmp/ot-profile] [--out production/qa/evidence/playtest2]
 *        [--start new|continue|none] [--cal cal.json] [--boot-timeout 180000]
 *
 * Steps: boot | grid | start-save | world | attention | buildbar | topbar | pace
 *   boot        menu screenshot only
 *   grid        starts a game, overlays a 100 px screen grid, screenshot (read coordinates, write cal.json)
 *   start-save  starts a new tower, waits, presses F5 (quick save into the profile's IndexedDB), screenshot
 *   world       world shots for items 1, 3, 4 at fixed pan/zoom stops (see plan section 3)
 *   attention   item 5 (fold chevron)
 *   buildbar    item 6 (tabs, slide up/down, double tap)
 *   topbar      item 7 (top bar)
 *   pace        item 2 time-lapse series; BLOCKED until the realtime-pace branch is merged (plan section 4)
 *
 * Coordinates: the canvas uses canvas_items stretch, aspect "expand" on a 1280x720 base, so the virtual
 * viewport is (W/s, H/s) with s = min(W/1280, H/720). UI offsets below are virtual px, converted with s.
 * They are DEFAULTS derived from src/ui/layout_metrics.gd and hud.gd; verify on the `grid` shot and override
 * with --cal (JSON, same keys as DEFAULT_CAL, values in virtual px).
 *
 * Nothing here starts tracing (no --trace, no context.tracing). Headless, no-sandbox, SwiftShader WebGL.
 */
'use strict';
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

function arg(name, dflt) {
  const i = process.argv.indexOf('--' + name);
  if (i < 0) return dflt;
  const v = process.argv[i + 1];
  return v === undefined || v.startsWith('--') ? true : v;
}

const STEP = arg('step', 'boot');
const [W, H] = String(arg('size', '1280x720')).split('x').map(Number);
const TOUCH = !!arg('touch', false);
const URL = String(arg('url', 'https://louisval1.github.io/OpenTower/'));
const QUERY = String(arg('query', ''));
const OUT = String(arg('out', 'production/qa/evidence/playtest2'));
const PROFILE = String(arg('profile', '/tmp/ot-playtest2-profile'));
const START = String(arg('start', 'new'));
const BOOT_TIMEOUT = Number(arg('boot-timeout', 180000));
const TAG = `${W}x${H}${TOUCH ? '-touch' : ''}`;

// Virtual px (1280x720 base). Tab strip: 56 high at the bottom edge; tabs start at the left padding.
const DEFAULT_CAL = {
  strip_h: 56,            // LayoutMetrics.STRIP_H
  tab_first_x: 70,        // centre of the first tab
  tab_pitch: 118,         // centre-to-centre; verify on the grid shot
  tab_count: 7,           // structure, work, living, food, transport, hotel, services
  top_bar_h: 48,          // TOP_BAR_MIN (touch: 56)
  top_bar_h_touch: 56,
  attention_icon_x: 70,   // folded icon centre: rail_w + GAP + 24; verify
  attention_icon_y: 90,   // top bar bottom + GAP + 24; verify
  fold_chevron_dx: 300,   // chevron "<" is at the right end of the open dock header: icon x + this
};
const CAL = Object.assign({}, DEFAULT_CAL, arg('cal', null) ? JSON.parse(fs.readFileSync(String(arg('cal')), 'utf8')) : {});

const S = Math.min(W / 1280, H / 720);
const VW = W / S, VH = H / S; // virtual viewport
const sx = (vx) => Math.round(vx * S);
const sy = (vy) => Math.round(vy * S);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

const BT = (CAL.by_tag && CAL.by_tag[TAG]) || {};
function tabPoint(i) { if (BT.tab_xs_px) return { x: BT.tab_xs_px[i], y: BT.tab_y_px || (H - sy(CAL.strip_h / 2)) }; if (CAL.tab_xs) return { x: sx(CAL.tab_xs[i]), y: H - sy(CAL.strip_h / 2) }; return { x: sx(CAL.tab_first_x + i * CAL.tab_pitch), y: H - sy(CAL.strip_h / 2) }; }

async function shot(page, name) {
  fs.mkdirSync(OUT, { recursive: true });
  const f = path.join(OUT, `${name}-${TAG}.png`);
  await page.screenshot({ path: f });
  console.log('shot', f);
  return f;
}

async function tap(page, p) {
  if (TOUCH) await page.touchscreen.tap(p.x, p.y);
  else await page.mouse.click(p.x, p.y);
}

async function launch() {
  const ctx = await chromium.launchPersistentContext(PROFILE, {
    headless: true,
    viewport: { width: W, height: H },
    hasTouch: TOUCH,
    isMobile: false, // keep desktop UA so the page does not rescale; Godot reads maxTouchPoints for touch mode
    deviceScaleFactor: 1,
    args: ['--no-sandbox', '--disable-dev-shm-usage', '--use-angle=swiftshader', '--enable-unsafe-swiftshader',
      '--ignore-gpu-blocklist', '--enable-webgl', '--autoplay-policy=no-user-gesture-required'],
  });
  const page = ctx.pages()[0] || (await ctx.newPage());
  page.on('console', (m) => { if (['error', 'warning'].includes(m.type())) console.log('[console.' + m.type() + ']', m.text()); });
  page.on('pageerror', (e) => console.log('[pageerror]', e.message));
  return { ctx, page };
}

async function boot(page) {
  await page.goto(URL + QUERY, { waitUntil: 'load', timeout: 60000 });
  await page.waitForSelector('canvas', { timeout: BOOT_TIMEOUT });
  await sleep(8000); // engine + pck load, menu draws; SwiftShader is slow
  await page.mouse.click(Math.round(W / 2), Math.round(H / 2)); // focus the canvas (audio/input gate)
  await sleep(1500);
}

async function startGame(page) {
  if (START === 'none') return;
  // Menu hotkeys (src/ui/menu/menu_model.gd): N new tower, Enter continue.
  await page.keyboard.press(START === 'continue' ? 'Enter' : 'n');
  await sleep(10000);
}

async function pausedSpeed(page, key) { await page.keyboard.press(key); }

async function main() {
  const { ctx, page } = await launch();
  try {
    await boot(page);
    if (STEP === 'boot') { await shot(page, '00-boot-menu'); return; }
    await startGame(page);
    if (TOUCH) { await sleep(1500); await page.touchscreen.tap(Math.round(W * 0.5), Math.round(H * 0.25)); await sleep(1500); } // wake Godot touch mode (layout switches on first touch)
    if (STEP === 'touchcal') { await shot(page, '00-touchcal'); return; }

    if (STEP === 'grid') {
      await page.evaluate(({ W, H }) => {
        const d = document.createElement('div');
        d.style.cssText = `position:fixed;left:0;top:0;width:${W}px;height:${H}px;pointer-events:none;z-index:99999;` +
          'background-image:linear-gradient(to right,rgba(255,0,255,.55) 1px,transparent 1px),linear-gradient(to bottom,rgba(255,0,255,.55) 1px,transparent 1px);background-size:100px 100px;' +
          'font:11px monospace;color:#f0f';
        for (let x = 0; x < W; x += 100) { const l = document.createElement('span'); l.textContent = x; l.style.cssText = `position:absolute;left:${x + 2}px;top:2px`; d.appendChild(l); }
        for (let y = 100; y < H; y += 100) { const l = document.createElement('span'); l.textContent = y; l.style.cssText = `position:absolute;left:2px;top:${y + 2}px`; d.appendChild(l); }
        document.body.appendChild(d);
      }, { W, H });
      await shot(page, 'grid-calibration');
      return;
    }

    if (STEP === 'start-save') {
      await sleep(5000);
      await page.keyboard.press('F5');
      await sleep(3000);
      await shot(page, 'start-saved');
      return;
    }

    if (STEP === 'world') {
      // Items 1, 3, 4. Space pauses; wheel zooms; WASD pans. Stops are relative to the start view.
      await pausedSpeed(page, '1');
      await sleep(20000);
      await shot(page, '10-world-start-view');
      for (let z = 0; z < 3; z++) { await page.mouse.move(W / 2, H / 2); await page.mouse.wheel(0, -300); await sleep(600); }
      await shot(page, '11-world-zoom-in');
      await page.keyboard.down('s'); await sleep(1500); await page.keyboard.up('s'); // toward street/ground
      await sleep(500); await shot(page, '12-world-street-lobby');
      await page.keyboard.down('d'); await sleep(2500); await page.keyboard.up('d');
      await sleep(500); await shot(page, '13-world-lobby-right');
      await page.keyboard.down('a'); await sleep(6000); await page.keyboard.up('a');
      await sleep(500); await shot(page, '14-world-lobby-left');
      await page.keyboard.down('w'); await sleep(2500); await page.keyboard.up('w');
      await sleep(500); await shot(page, '15-world-first-floors');
      // People over time: three frames 2 s apart for walk/wait/type/eat animation frame differences.
      for (let i = 0; i < 3; i++) { await sleep(2000); await shot(page, `16-world-anim-${i}`); }
      return;
    }

    if (STEP === 'attention') {
      await pausedSpeed(page, ' ');
      await sleep(1500);
      await shot(page, '50-attention-default-folded');
      const icon = BT.att_px ? { x: BT.att_px[0], y: BT.att_px[1] } : { x: sx(CAL.attention_icon_x), y: sy(CAL.attention_icon_y) };
      await tap(page, icon); await sleep(900);
      await shot(page, '51-attention-unfolded');
      await tap(page, BT.chev_px ? { x: BT.chev_px[0], y: BT.chev_px[1] } : { x: sx(CAL.attention_icon_x + CAL.fold_chevron_dx), y: sy(CAL.attention_icon_y + (CAL.fold_chevron_dy === undefined ? -16 : CAL.fold_chevron_dy)) }); await sleep(900);
      await shot(page, '52-attention-refolded-by-chevron');
      await tap(page, icon); await sleep(900);
      await page.keyboard.press('Escape'); await sleep(900);
      await shot(page, '53-attention-after-esc');
      return;
    }

    if (STEP === 'buildbar') {
      await pausedSpeed(page, ' ');
      await sleep(1500);
      await shot(page, '60-tabs-closed');
      const names = ['structure', 'work', 'living', 'food', 'transport', 'hotel', 'services', 'visitors'];
      for (let i = 0; i < Math.min(CAL.tab_count, names.length); i++) {
        if (i === 1 || i > 4) { /* Work is opened last-but-one so it is the active tab for the close test below */ }
        await tap(page, tabPoint(i));
        await sleep(120); await shot(page, `61-tab-${names[i]}-sliding`);
        await sleep(900); await shot(page, `62-tab-${names[i]}-open`);
      }
      // Slide down: tap the active tab again (spec: the active tab again closes the tray).
      await tap(page, tabPoint(1)); await sleep(1000); await shot(page, '62b-work-active-before-close');
      await tap(page, tabPoint(1));
      await sleep(60); await shot(page, '63-tray-closing-midslide');
      await sleep(900); await shot(page, '64-tray-closed-after-tap');
      // Double tap: two taps ~90 ms apart on the Work tab. Expected end state: tray closed (open then close),
      // no stuck half-open tray, no duplicate cards.
      const t = tabPoint(1);
      for (let r = 0; r < 3; r++) {
        await tap(page, t); await sleep(90); await tap(page, t);
        await sleep(1000); await shot(page, `65-doubletap-${r}-settled`);
      }
      // Hotkey path: Shift+2 shows Work (never closes), Esc slides it down.
      await page.keyboard.press('Shift+Digit2'); await sleep(1000); await shot(page, '66-hotkey-shift2-open');
      await page.keyboard.press('Escape'); await sleep(1000); await shot(page, '67-esc-closed');
      await page.keyboard.press('Escape'); await sleep(600);
      await page.keyboard.press('2'); await sleep(1000); await shot(page, '66b-plain-2');
      return;
    }

    if (STEP === 'topbar') {
      await pausedSpeed(page, ' ');
      await sleep(1500);
      await shot(page, '70-topbar-full');
      // Crop of the bar band for width distribution review.
      fs.mkdirSync(OUT, { recursive: true });
      const barH = Math.ceil(sy((TOUCH ? CAL.top_bar_h_touch : CAL.top_bar_h) + 12));
      await page.screenshot({ path: path.join(OUT, `71-topbar-crop-${TAG}.png`), clip: { x: 0, y: 0, width: W, height: barH } });
      console.log('shot', path.join(OUT, `71-topbar-crop-${TAG}.png`));
      console.log(`expected bar height: ${(TOUCH ? CAL.top_bar_h_touch : CAL.top_bar_h)} virtual px = ${sy(TOUCH ? CAL.top_bar_h_touch : CAL.top_bar_h)} screen px at scale ${S.toFixed(3)}`);
      return;
    }

    if (STEP === 'pace') {
      // BLOCKED until claude/realtime-pace is merged to main (plan section 4). The series is prepared:
      // 5 s interval frames at 1x for the street approach and lobby, then lift travel.
      await pausedSpeed(page, '1');
      for (let i = 0; i < 24; i++) { await sleep(5000); await shot(page, `80-pace-${String(i).padStart(2, '0')}`); }
      return;
    }
    throw new Error('unknown --step ' + STEP);
  } finally {
    await ctx.close();
  }
}

main().catch((e) => { console.error(e); process.exit(1); });
