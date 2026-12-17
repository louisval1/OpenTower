const { chromium } = require('/opt/node-tools/node_modules/playwright');
const fs = require('fs'), path = require('path');
const { hudPrint, wrap } = require('./pages-print');
(async () => {
  const hp = path.join(__dirname, '03-hud-midcentury-print.html');
  fs.writeFileSync(hp, wrap(hudPrint(), '03-hud-midcentury'));
  fs.mkdirSync('/mnt/project-files/ui-mockups/v2', { recursive: true });
  const b = await chromium.launch();
  const pg = await b.newPage({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: 2 });
  pg.on('pageerror', e => console.log('ERR', e.message));
  await pg.goto('file://' + hp); await pg.waitForTimeout(200);
  await pg.screenshot({ path: '/mnt/project-files/ui-mockups/v2/03-hud-midcentury.png' });
  await b.close(); console.log('ok');
})();
