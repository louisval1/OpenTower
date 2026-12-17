// Ink-wash hero HUD: docks collapsed to 48px rails, world fills the screen under the bars.
const S = require('./skins');
const { icon } = require('./icons');
const U = require('./ui');
const { wrap } = require('./pages');
const { worldInk } = require('./world_ink');
const Z = 1.35;
function hudInk(k, o = {}) {
  const W = 1920 / Z, H = 1080 / Z;
  const wr = worldInk({ W, H, pxW: 1920, pxH: 1080, tx: (W - 832) / 2 + 20, gy: 730, sunX: W - 150, sunY: 135, night: !!o.night,
    ev: { '6-L0': 'w', '6-R0': 'g', '8-L0': 'g', '1-L0': 'g', '5-L0': 'g', '3-L0': 'g', '9-L0': 'g' }, queue: true, fire: true });
  const sy = f => wr.fy(f) * Z;
  const labels = [[9, '9'], [8, '8'], [7, '7'], [6, '6'], [5, '5'], [4, '4'], [3, '3'], [2, '2'], [1, '1'], [0, 'G'], [-1, 'B1']];
  const fnav = `<div class="a pnl tx" style="left:${1920 - 48 - 8 - 44}px;top:${sy(9) - 6}px;width:44px;height:${64 * Z * 11 + 4}px;z-index:3;overflow:hidden;padding:0;background:var(--s1)">
   ${labels.map(([f, t]) => `<div class="a row c b" style="left:0;width:44px;top:${sy(f) - sy(9) + 6 + 28 * Z - 10}px;height:20px;font-size:${t.length > 1 ? 14 : 16}px">${t}</div>`).join('')}
   <div class="a" style="left:0;width:44px;top:${sy(8) - sy(9) + 6 + 28 * Z - 6}px;height:12px"><span style="display:block;margin:0 0 0 4px;width:12px;height:12px;background:var(--alert);border-radius:50%"></span></div>
   <div class="a" style="left:4px;top:${sy(4) - sy(9) + 6 + 28 * Z - 6}px;width:12px;height:12px;background:var(--alert);transform:rotate(45deg) scale(.8)"></div></div>`;
  const tabs = [['floor', 'Structure'], ['lift', 'Transport'], ['office', 'Work'], ['apartment', 'Living'], ['hotel', 'Hotel'], ['snack', 'Food'], ['security', 'Services'], ['crown', 'Landmark']];
  const bar = `<div class="a bar tx row" style="left:48px;right:48px;bottom:0;height:44px;z-index:4;padding:0 12px;gap:6px">${tabs.map(([ic, t], i) => `<div class="row c g4" style="height:34px;padding:0 14px;border-radius:var(--r);${i === 0 ? 'background:var(--amber);color:#1E1D1B;' : ''}font-size:14px">${icon(ic, 20)}<span>${t}</span></div>`).join('')}<span class="cap" style="margin-left:auto;opacity:.85">Build menu</span><div class="row c" style="width:36px;height:32px;border:2px solid currentColor;border-radius:var(--r)">${icon('cup' in {} ? 'up' : 'up', 16, { sw: 8 })}</div></div>`;
  const lrail = `<div class="a dock tx col" style="left:0;top:56px;bottom:0;width:48px;border-right:var(--fw) solid var(--frame);z-index:4;align-items:center;padding-top:10px;gap:10px">
   <div class="row c" style="width:36px;height:36px;border:var(--fw) solid var(--frame);border-radius:var(--r);background:var(--s2)">${icon('right', 16, { sw: 7 })}</div>
   <div style="position:relative;color:var(--alert)">${icon('alert', 28)}<span class="a chip al" style="right:-8px;top:-10px;height:20px;padding:0 5px;font-size:13px;border-radius:10px">7</span></div>
   <div style="color:var(--alert)">${icon('fire', 26)}</div><div style="color:var(--warn)">${icon('queue', 26)}</div><div>${icon('leaving', 26)}</div><div>${icon('dirty', 26)}</div></div>`;
  const rrail = `<div class="a dock tx col" style="right:0;top:56px;bottom:0;width:48px;border-left:var(--fw) solid var(--frame);z-index:4;align-items:center;padding-top:10px;gap:10px">
   <div class="row c" style="width:36px;height:36px;border:var(--fw) solid var(--frame);border-radius:var(--r);background:var(--s2)">${icon('left', 16, { sw: 7 })}</div><div>${icon('info', 28)}</div></div>`;
  const toast = `<div class="a" style="left:56px;top:978px;width:480px;transform:scale(.72);transform-origin:0 0;z-index:6">${U.toast('fire', 'Fire on floor 4. City fire brigade called.', true, [['Jump'], ['Got it', 'pri']])}</div>`;
  const tools = `<div class="a" style="left:48px;top:56px;width:100px;height:420px;z-index:3">${U.toolstrip(0)}</div>`;
  return `<div class="a" style="left:0;top:0;width:1920px;height:1080px;overflow:hidden">${wr.svg}</div>${tools}${fnav}${toast}${lrail}${rrail}${bar}${U.topbar(k)}`;
}
module.exports = { hudInk, wrap, S };
