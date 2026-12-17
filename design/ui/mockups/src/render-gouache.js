const { chromium } = require('/opt/node-tools/node_modules/playwright');
const fs = require('fs'), path = require('path');
const { wrap, S } = require('./pages');
const U = require('./ui');
const { icon } = require('./icons');
const { world_gouache } = require('./world_gouache');
const OUT = '/mnt/project-files/ui-mockups/v2/03-hud-gouache.png';
const k = S.gouache;
function hud() {
  const wr = world_gouache(k, { ev: { '6-L0': 'w', '6-R0': 'g', '8-L0': 'g', '1-L0': 'g', '5-L0': 'g', '3-L0': 'g', '9-L0': 'g' }, sel: '6-L0' });
  const toast = (ic, t, urg, btn) => U.toast(ic, t, urg, btn).replace('width:480px;height:64px', 'width:340px;height:72px');
  const toasts = `<div class="a col g8" style="left:1478px;top:16px;z-index:6">${toast('fire', 'Fire on floor 4. Brigade called.', true, [['Jump', 'pri']])}${toast('crown', 'Prestige II reached.', false, [])}</div>`;
  const cats = ['office', 'apartment', 'snack', 'hotel', 'security'];
  const build = `<div class="a pnl tx row g4" style="left:12px;bottom:12px;padding:4px;z-index:4">${cats.map((c, i) => `<div class="row c" style="width:44px;height:44px;border-radius:var(--r);background:${i === 4 ? 'var(--sd)' : 'var(--s2)'};color:${i === 4 ? 'var(--inv)' : 'var(--ink)'}">${icon(c, 26)}</div>`).join('')}</div>`;
  const rail = (side, items) => `<div class="a dock tx col" style="${side}:0;top:56px;width:48px;height:1024px;align-items:center;padding:10px 0;gap:10px;border-${side === 'left' ? 'right' : 'left'}:var(--fw) solid var(--frame);z-index:5"><div class="row c" style="width:36px;height:36px;border:var(--fw) solid var(--frame);border-radius:var(--r)">${icon(side === 'left' ? 'chev1' : 'left', 16, { sw: 7 })}</div>${items}</div>`;
  const it = (ic, badge, col) => `<div class="row c" style="width:38px;height:38px;position:relative;border-radius:var(--r);background:var(--s2);color:${col || 'var(--ink)'}">${icon(ic, 24)}${badge ? `<span class="a chip al" style="right:-6px;top:-6px;height:18px;padding:0 5px;font-size:12px;border-radius:9px">${badge}</span>` : ''}</div>`;
  return `<div class="a" style="left:48px;top:56px;width:1824px;height:1024px;overflow:hidden">${wr.svg}${U.toolstrip(0)}${toasts}${build}</div>
  ${rail('left', it('alert', 7, 'var(--alert)') + it('fire', 0, 'var(--alert)') + it('queue') + it('leaving') + it('dirty'))}${rail('right', it('info') + it('people') + it('overlays'))}${U.topbar(k)}`;
}
(async () => {
  const hp = path.join(__dirname, '03-hud-gouache-v2.html');
  fs.writeFileSync(hp, wrap(k, hud(), '03-hud-gouache-v2'));
  fs.mkdirSync(path.dirname(OUT), { recursive: true });
  const b = await chromium.launch(); const pg = await b.newPage({ viewport: { width: 1920, height: 1080 }, deviceScaleFactor: 2 });
  pg.on('pageerror', e => console.log('ERR', e)); await pg.goto('file://' + hp); await pg.waitForTimeout(400);
  await pg.screenshot({ path: OUT }); await b.close(); console.log('rendered');
})();
