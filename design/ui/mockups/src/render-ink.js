const { chromium } = require('/opt/node-tools/node_modules/playwright');
const fs = require('fs'), path = require('path');
const { hudInk, wrap, S } = require('./pages-ink');
const OUT = '/mnt/project-files/ui-mockups/v2/';
(async () => {
  fs.mkdirSync(OUT, { recursive: true });
  const b = await chromium.launch();
  const pg = await b.newPage({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: 2 });
  const k = S.inkwash;
  const hp = path.join(__dirname, '03-hud-inkwash-v2.html');
  fs.writeFileSync(hp, wrap(k, hudInk(k, { night: process.argv[2] === 'night' }), '03-hud-inkwash-v2'));
  await pg.goto('file://' + hp); await pg.waitForTimeout(300);
  await pg.screenshot({ path: OUT + (process.argv[2] === 'night' ? '03-hud-inkwash-night.png' : '03-hud-inkwash.png') });
  console.log('ok'); await b.close();
})();
