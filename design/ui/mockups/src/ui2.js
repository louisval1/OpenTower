const { icon, pip, stressMark } = require('./icons');
const { money } = require('./ui');

// ---------- build bar ----------
const TABS = [['floor', 'Structure'], ['lift', 'Transport'], ['office', 'Work'], ['apartment', 'Living'], ['hotel', 'Hotel'], ['snack', 'Food and Shops'], ['security', 'Services'], ['crown', 'Landmark']];
const CARDS = [
  { ic:'cleaning', n:'Cleaning Crew', c:22000, st:'ok', hk:1 },
  { ic:'security', n:'Security Post', c:45000, st:'poor', hk:2, isNew:true },
  { ic:'clinic', n:'Clinic', c:null, st:'lock', req:'Tier III', hk:3 },
  { ic:'recycle', n:'Recycling Plant', c:null, st:'lock', req:'Tier III', hk:4 },
  { ic:'carpark', n:'Car Park', c:null, st:'lock', req:'Tier III', hk:5 },
  { ic:'plantroom', n:'Plant Room', c:null, st:'lock', req:'Tier III', hk:6 },
  { ic:'eventhall', n:'Event Hall', c:null, st:'lock', req:'Tier III', hk:7 },
  { ic:'cinema', n:'Cinema', c:null, st:'lock', req:'Tier III', hk:8 },
  { ic:'transit', n:'Transit Hub', c:null, st:'lock', req:'Tier IV', hk:9 },
];
function card(c, o) {
  const hov = o.hover === c.n, foc = o.focus === c.n;
  const chip = c.st === 'lock' ? `<span class="chip lk" style="height:20px;padding:0 6px;font-size:13px">${icon('lock', 13, { sw: 7 })}${c.req}</span>`
    : c.st === 'poor' ? `<span class="chip al" style="height:20px;padding:0 6px;font-size:13px;text-decoration:underline dashed;text-underline-offset:3px">${icon('coinslash', 13, { sw: 7 })}${money(c.c)}</span>`
    : `<span class="chip" style="height:20px;padding:0 6px;font-size:13px">${money(c.c)}</span>`;
  return `<div class="card col" style="width:96px;height:96px;flex:none;position:relative;padding:5px 3px 4px;align-items:center;${hov ? 'transform:translateY(-4px);background:color-mix(in srgb,var(--s2) 70%,#fff);' : ''}${foc ? 'outline:3px solid var(--amber);outline-offset:2px;' : ''}${o.sel === c.n ? 'background:color-mix(in srgb,var(--amber) 45%,var(--s2));' : ''}">
    <span class="a cap b" style="left:6px;top:3px;font-size:12px;opacity:.7">${c.hk}</span>
    ${c.isNew ? '<span class="a chip am" style="right:3px;top:3px;height:16px;padding:0 4px;font-size:11px;border-width:1px">New</span>' : ''}
    <div class="${c.st === 'lock' ? 'lockfx' : ''}" style="height:34px;margin-top:2px;color:var(--ink)">${icon(c.ic, 32)}</div>
    <div style="font-size:14px;line-height:15px;text-align:center;font-weight:600;height:30px;display:flex;align-items:center;${c.st === 'lock' ? 'color:var(--locktxt)' : ''}">${c.n}</div>${chip}</div>`;
}
function buildbar(k, o = {}) {
  const tab = o.tab ?? 6;
  const foot = o.footer || 'Left-click place · Right-click cancel';
  return `<div class="a bar tx" style="left:256px;top:912px;width:1264px;height:168px;z-index:4;border-top:var(--fw) solid var(--frame)">
   <div class="row" style="height:44px;padding-left:0">${TABS.map(([ic, t], i) => `<div class="tab ${i === tab ? 'on tabsel' : ''}" style="width:150px;flex:none;justify-content:center;gap:4px;padding:0 2px;font-size:${k.name === 'midcentury' ? 12 : 14}px">${icon(ic, 20)}<span>${t}</span></div>`).join('')}<div class="row c" style="margin-left:auto;width:40px;height:32px;margin-right:12px;border:2px solid currentColor;border-radius:var(--r)">${icon('cdown', 16, { sw: 8 })}</div></div>
   <div class="row" style="height:100px;background:var(--s1);color:var(--ink);padding:0 8px;gap:8px;border-top:var(--fw) solid var(--frame);overflow:hidden;position:relative"><div class="row c" style="width:32px;height:64px;flex:none;border:var(--fw) solid var(--frame);border-radius:var(--r);background:var(--s2)">${icon('left', 16, { sw: 8 })}</div>${CARDS.map(c => card(c, o)).join('')}<div class="row c" style="width:32px;height:64px;flex:none;border:var(--fw) solid var(--frame);border-radius:var(--r);margin-left:auto;background:var(--s2)">${icon('right', 16, { sw: 8 })}</div></div>
   <div class="row sb" style="height:24px;background:var(--s2);color:var(--ink);padding:0 12px;font-size:14px;line-height:18px;border-top:1.5px solid color-mix(in srgb,var(--frame) 40%,transparent)"><span class="b">${o.hint || 'Security Post: Services tab, tier II'}</span><span>${o.after === '-' ? '' : `Funds after purchase: <b>${o.after || '-$13,600'}</b>`}</span><span class="mut">${foot}</span></div></div>`;
}
function tooltip(k) {
  const chk = (ok, t, v) => `<div class="row g8" style="height:24px"><span style="color:${ok ? 'var(--good)' : 'var(--ink)'}">${icon(ok ? 'ok' : 'cross', 18, { sw: 6 })}</span><span class="grow">${t}</span><span class="b">${v}</span></div>`;
  const kv = (a, b) => `<div class="row sb" style="height:22px"><span class="mut">${a}</span><span class="b">${b}</span></div>`;
  return `<div class="a pnl tx col" style="left:404px;top:482px;width:320px;padding:12px 14px 12px;z-index:9;box-shadow:var(--shadow2)">
  <div class="row g8">${icon('clinic', 40)}<div class="col"><span class="title fd" style="font-size:22px">Clinic</span><span class="cap mut">Treats sick tenants and visitors</span></div><span class="chip lk" style="margin-left:auto">${icon('lock', 14, { sw: 6 })}Locked</span></div>
  <div class="sep" style="margin:8px 0"></div>
  ${kv('Cost', 'to be set') .replace('to be set', '$80,000')}${kv('Size', '24 m wide, 1 floor')}${kv('Quarterly upkeep', '$1,200')}${kv('Income', 'None (service)')}${kv('Capacity', '60 people')}
  <div class="row g8" style="height:26px"><span class="mut" style="width:70px">Likes</span><span class="chip" style="height:20px">${icon('apartment', 14, { sw: 6 })}Apartment</span></div><div class="row g8" style="height:26px"><span class="mut" style="width:70px">Dislikes</span><span class="chip" style="height:20px">${icon('snack', 14, { sw: 6 })}Snack Bar</span></div>
  <div class="sep" style="margin:8px 0"></div>
  <div class="b" style="font-size:14px;letter-spacing:.05em;text-transform:uppercase;margin-bottom:2px">To unlock</div>
  ${chk(false, 'Prestige tier III', 'now II')}${chk(false, 'Population 1,200', '640 / 1,200')}${chk(false, 'Content tenants 60 %+', '58 %')}${chk(true, 'Lift wait 60 s or less', '19 s')}${chk(false, 'Security Post built', 'No')}${chk(true, 'Lobby built', 'Yes')}
  <div class="cap mut" style="margin-top:6px">Click a line to open it in the Tower report.</div></div>
  <div class="a" style="left:${468 + 140}px;top:${482 + 0}px;width:0;height:0"></div>`;
}
// ---------- right dock: facility panel ----------
function rdockOpen(inner) { return `<div class="a dock tx" style="left:1520px;top:56px;width:400px;height:784px;border-left:var(--fw) solid var(--frame);padding:10px 12px;overflow:hidden">${inner}</div>`; }
function sec(t) { return `<div class="row sb" style="height:22px;margin-top:8px"><span class="b" style="font-size:14px;letter-spacing:.06em;text-transform:uppercase">${t}</span></div>`; }
function stat(ic, v, lab, extra = '') { return `<div class="card col" style="flex:1;height:78px;padding:8px 8px;gap:2px;background:var(--s2)"><div class="row g4">${icon(ic, 20)}<span class="cap mut">${lab}</span></div><div class="numM b" style="line-height:26px">${v}</div>${extra}</div>`; }
function facilityHeader(name, sub, ic) {
  return `<div class="row g8" style="height:56px"><div class="card row c" style="width:52px;height:52px;background:var(--s2)">${icon(ic, 40)}</div><div class="col grow" style="min-width:0"><span class="title fd" style="font-size:24px;line-height:28px">${name}</span><span class="cap mut">${sub}</span></div><div class="col g4"><div class="row g4"><div class="btn s" style="min-width:30px;padding:0;height:26px;border-width:1.5px;box-shadow:none">${icon('left', 14, { sw: 8 })}</div><div class="btn s" style="min-width:30px;padding:0;height:26px;border-width:1.5px;box-shadow:none">${icon('right', 14, { sw: 8 })}</div></div><div class="row c" style="width:66px;height:26px;border:1.5px solid var(--frame);border-radius:var(--r)">${icon('close', 14, { sw: 8 })}</div></div></div>`;
}
function evalStrip() {
  const bars = [['ok', 'var(--good)', 22], ['ok', 'var(--good)', 26], ['ok', 'var(--good)', 24], ['warn', 'var(--warn)', 16]];
  return `<div class="card row g12" style="height:92px;padding:6px 10px;margin-top:6px"><div class="col" style="gap:3px;width:150px"><span class="cap mut">Evaluation</span><span class="chip" style="background:var(--warn);color:#1F2530;height:30px;font-size:16px;padding:0 10px;border-color:var(--frame)">${icon('warn', 20, { sw: 6 })}Warning</span><span class="cap mut" style="font-size:13px;line-height:14px">Two reds: tenants leave</span></div>
   <div class="col grow" style="gap:2px"><span class="cap mut">Last 4 quarters</span><div class="row" style="gap:10px;height:48px;align-items:flex-end">${bars.map(([ic, c, h], i) => `<div class="col" style="align-items:center;gap:2px"><div style="width:30px;height:${h + 4}px;background:${c};border:1.5px solid var(--frame);${i === 3 ? 'background-image:repeating-linear-gradient(45deg,rgba(0,0,0,.28) 0 3px,transparent 3px 7px)' : ''}"></div><span style="font-size:12px;line-height:12px">Q${i + 1}</span></div>`).join('')}</div></div></div>`;
}
function facilityPanel(k, o = {}) {
  const chipI = (ic, t, c) => `<span class="chip" style="height:26px;${c || ''}">${icon(ic, 16, { sw: 6 })}${t}</span>`;
  const person = o.person;
  const stats = person ? personView() : `<div class="row g8" style="margin-top:6px">${stat('people', '5 / 6', 'Occupancy', '')}${stat('clock', `<span class="row g4">${stressMark(2, 18)}2.4</span>`, 'Avg stress')}${stat('ok', '62 / 100', 'Service')}</div>
   <div class="col" style="margin-top:6px;gap:2px"><div class="row sb" style="height:24px"><span class="mut">Rent level</span><span class="seg" style="height:30px"><div>Low</div><div class="on">Normal</div><div>High</div></span></div>
   <div class="row sb" style="height:22px"><span class="mut">Quarter income</span><b class="row g4" style="color:var(--fpos)">${icon('up', 14, { sw: 8 })}+$4,200</b></div><div class="row sb" style="height:22px"><span class="mut">Upkeep</span><b class="row g4" style="color:var(--fneg)">${icon('down', 14, { sw: 8 })}-$300</b></div><div class="row sb" style="height:22px"><span class="mut">People inside</span><span class="b">5 workers</span></div></div>`;
  const nbBlock = `${sec('Neighbours')}<div class="col" style="gap:4px"><div class="row g8"><span class="chip" style="background:color-mix(in srgb,var(--good) 25%,var(--s2))">${icon('ok', 14, { sw: 6 })}Likes</span><span class="cap grow">Other offices: 3 on this floor</span><span class="cap mut">0 floors</span></div>
   <div class="row g8"><span class="chip" style="background:color-mix(in srgb,var(--alert) 22%,var(--s2))">${icon('alert', 14, { sw: 6 })}Dislikes</span><span class="cap grow">Snack Bar: same floor, 2 rooms</span><span class="cap mut">0 floors</span></div>
   <div class="row sb" style="height:30px"><span class="cap">Show on map</span><span class="tog ${o.showNb ? 'on' : ''}" style="transform:scale(.85);transform-origin:right"><i></i><em>${o.showNb ? 'On' : 'Off'}</em></span></div></div>`;
  const prob = `${sec('Problems and advice')}<div class="col" style="gap:4px"><div class="card row g8" style="height:44px;padding:4px 8px;background:color-mix(in srgb,var(--warn) 20%,var(--s1))"><span>${icon('queue', 22)}</span><span class="grow" style="font-size:14px;line-height:16px">Lift wait averages 31 s at this floor</span><span class="btn s" style="height:28px;font-size:13px;padding:0 8px">Add a car</span></div>
   <div class="card row g8" style="height:44px;padding:4px 8px"><span>${icon('snack', 22)}</span><span class="grow" style="font-size:14px;line-height:16px">Food smells upset office workers</span><span class="btn s" style="height:28px;font-size:13px;padding:0 8px">Show cause</span></div></div>`;
  const actions = `<div class="row g8" style="margin-top:10px"><span class="btn s" style="flex:.8;padding:0 8px">${icon('move', 16, { sw: 6 })}Move</span><span class="btn s" style="flex:1;padding:0 8px">${icon('rename', 16, { sw: 6 })}Rename</span><span class="btn s dng" style="flex:1.7;font-size:13px;padding:0 8px">${icon('bulldoze', 16, { sw: 6 })}Bulldoze +$9,000</span></div>`;
  const people = `<div class="row sb" style="height:36px;margin-top:8px;border-top:1.5px solid color-mix(in srgb,var(--frame) 40%,transparent)"><span class="b">People inside (5)</span><span class="row g4">${[2, 3, 1, 2, 2].map(l => stressMark(l, 16)).join('')}${icon(person ? 'cup' : 'cdown', 14, { sw: 8 })}</span></div>`;
  return rdockOpen(facilityHeader('Office Suite', 'Floor 6 · Suite 6-A · 9 m · built Q2', 'office') + evalStrip() + stats + nbBlock + prob + actions + people);
}
function personView() {
  const seg = [['Home', 0, 7, 'var(--s2)'], ['Commute', 7, 8, 'var(--info)'], ['Work', 8, 12, 'var(--good)'], ['Lunch', 12, 13, 'var(--amber)'], ['Work', 13, 17, 'var(--good)'], ['Commute', 17, 18, 'var(--info)'], ['Home', 18, 24, 'var(--s2)']];
  const W = 340;
  return `<div class="card col" style="margin-top:6px;padding:10px;gap:8px;height:230px">
   <div class="row g12"><div class="card row c" style="width:56px;height:56px;border-radius:50%;background:var(--s1)"><svg width="40" height="44" viewBox="0 0 40 44"><circle cx="20" cy="14" r="9" fill="var(--ink)" opacity=".75"/><path d="M4 44c0-14 6-20 16-20s16 6 16 20z" fill="var(--ink)" opacity=".75"/></svg></div>
   <div class="col grow"><span class="title" style="font-size:20px">Office worker</span><span class="cap mut">Home: Apartment 4-B · Works: Suite 6-A</span></div><span class="btn s pri">Follow</span></div>
   <div class="row g8"><span class="lbl">Stress</span><div class="grow bartrack" style="height:14px"><i style="width:77%;background:var(--st3)"></i></div><span class="row g4 b">${stressMark(3, 18)}3.1 Stressed</span></div>
   <div class="col" style="gap:3px"><span class="cap mut">Today's schedule</span><div class="row" style="width:${W - 20}px;height:20px;border:1.5px solid var(--frame)">${seg.map(([n, a, b, c], i) => `<div style="width:${(b - a) / 24 * (W - 23)}px;height:100%;background:${c};border-right:1px solid var(--frame);${n === 'Commute' ? 'background-image:repeating-linear-gradient(45deg,rgba(255,255,255,.4) 0 3px,transparent 3px 6px)' : ''}"></div>`).join('')}</div><div class="row sb cap mut" style="width:${W - 20}px"><span>0</span><span>6</span><span>12</span><span>18</span><span>24 h</span></div></div>
   <div class="col" style="gap:3px"><span class="cap mut">Current trip: now waiting for lift</span><div class="row g8" style="height:34px">${['Floor 6', 'Lift 1', 'Lobby'].map((t, i) => `<span class="chip ${i === 1 ? 'am' : ''}">${t}</span>${i < 2 ? icon('right', 12, { sw: 9 }) : ''}`).join('')}<span class="cap mut" style="margin-left:auto">wait 24 s</span></div></div></div>`;
}
function glance() { return ''; }
module.exports = { buildbar, tooltip, facilityPanel, TABS, CARDS, icon };
