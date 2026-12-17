// Midcentury hero HUD (docks collapsed to 48 px rails). Standalone; reuses shared UI helpers read-only.
const S = require('./skins');
const { icon } = require('./icons');
const { world_print } = require('./world_print');
const U = require('./ui');
const B = require('./ui2');
const k = S.midcentury;
const wrap = (body, title) => `<!doctype html><html><head><meta charset="utf-8"><title>${title}</title><style>${U.css(k)}</style></head><body><div id="app" class="sk-midcentury">${body}</div></body></html>`;
function hudPrint() {
  const wr = world_print({ W: 1920, H: 1024, Z: 1.1, topPad: 92, ev: { '6-L0': 'w', '6-R0': 'g', '8-L0': 'g', '1-L0': 'g', '5-L0': 'g', '3-L0': 'g', '9-L0': 'g' }, sel: '6-L0' });
  const rail = (side, items) => `<div class="a dock tx col" style="${side}:0;top:56px;width:48px;height:1024px;${side === 'left' ? 'border-right' : 'border-left'}:3px solid var(--frame);align-items:center;padding-top:8px;gap:10px;z-index:6;background:#F1E8D4">${items}</div>`;
  const rb = (ic, extra = '', col = 'var(--ink)') => `<div class="row c" style="width:36px;height:36px;position:relative;color:${col};border:2px solid var(--frame);background:var(--s2)">${icon(ic, 22)}${extra}</div>`;
  const badgeN = n => `<span class="a" style="right:-7px;top:-8px;min-width:18px;height:18px;padding:0 4px;background:var(--alert);color:#F1E8D4;border:2px solid #232A33;font-size:12px;font-weight:800;line-height:14px;text-align:center">${n}</span>`;
  const left = rail('left', rb('right') + rb('alert', badgeN(7), 'var(--alert)') + `<div class="sep" style="width:30px"></div>` + rb('fire', '', 'var(--alert)') + rb('queue') + rb('leaving') + rb('dirty') + rb('pest'));
  const right = rail('right', rb('left') + rb('info') + rb('people') + rb('overlays'));
  const labels = [[9, '9'], [8, '8'], [7, '7'], [6, '6'], [5, '5'], [4, '4'], [3, '3'], [2, '2'], [1, '1'], [0, 'G'], [-1, 'B1']];
  const nav = `<div class="a pnl tx col" style="left:${1920 - 48 - 10 - 52}px;top:84px;width:52px;padding:0;z-index:4;background:var(--s1)"><div class="row c b" style="height:30px;font-size:14px;border-bottom:3px solid var(--frame);background:#232A33;color:#F1E8D4">${icon('jump', 14, { sw: 8 })}</div>${labels.map(([f, t]) => `<div class="row c b" style="height:30px;font-size:${t.length > 1 ? 14 : 16}px;position:relative;${f === 6 ? 'background:var(--amber)' : ''}">${t}${f === 8 || f === 6 ? `<span class="a" style="left:5px;top:9px;width:12px;height:12px;background:${f === 8 ? 'var(--alert)' : 'var(--warn)'};border:2px solid #232A33;transform:rotate(45deg) scale(.75)"></span>` : ''}${f === 4 ? `<span class="a" style="left:4px;top:8px;width:0;height:0;border:7px solid transparent;border-bottom:12px solid var(--alert);border-top:0"></span>` : ''}</div>`).join('')}</div>`;
  const toast = `<div class="a" style="left:720px;top:68px;z-index:6">${U.toast('fire', 'Fire on floor 4. City fire brigade called.', true, [['Jump'], ['Got it', 'pri']])}</div>`;
  const tabs = `<div class="a bar tx row" style="left:48px;right:48px;bottom:0;height:44px;z-index:5;border-top:3px solid var(--frame)">${B.TABS.map(([ic, t], i) => `<div class="tab ${i === 6 ? 'on tabsel' : ''}" style="width:150px;flex:none;justify-content:center;gap:4px;font-size:12px;height:44px;${i === 6 ? 'color:#232A33' : ''}">${icon(ic, 20)}<span>${t}</span></div>`).join('')}<span class="cap" style="margin-left:auto;margin-right:16px;opacity:.85">Build</span></div>`;
  return `<div class="a" style="left:0;top:56px;width:1920px;height:1024px;overflow:hidden">${wr.svg}</div>
  <div class="a" style="left:56px;top:56px;width:1px;height:1px;z-index:6"><div class="a" style="left:0;top:0">${U.toolstrip(0)}</div></div>${nav}${toast}${left}${right}${tabs}${U.topbar(k)}`;
}
module.exports = { hudPrint, wrap };
