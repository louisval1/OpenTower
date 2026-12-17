const { chromium } = require('/opt/node-tools/node_modules/playwright');
const fs = require('fs'), path = require('path');
const { pages, wrap, S } = require('./pages');
const OUT = '/mnt/project-files/ui-mockups/';
(async () => {
  const only = process.argv.slice(2);
  const jobs = [];
  for (const [n, f] of Object.entries(pages)) jobs.push([n, 'neutral', f]);
  for (const sk of ['gouache', 'gloss', 'diorama', 'inkwash', 'midcentury']) jobs.push([`03-hud-${sk}`, sk, pages['03-hud']]);
  const b = await chromium.launch();
  const pg = await b.newPage({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: 2 });
  for (const [n, sk, f] of jobs) {
    if (only.length && !only.some(o => n.includes(o))) continue;
    const k = S[sk];
    const html = wrap(k, f(k), n);
    const hp = path.join(__dirname, n + (sk === 'neutral' ? '' : '') + '.html');
    fs.writeFileSync(hp, html);
    await pg.goto('file://' + hp); await pg.waitForTimeout(150);
    await pg.screenshot({ path: OUT + n + '.png' });
    console.log('rendered', n);
  }
  await b.close();
})();
