// GOUACHE world drawing (world-art-direction.md §0 + §1). Own file; does not touch world.js.
// Authoring scale 16 px/m. Exports world_gouache(o) with the same return shape as world().
const { FL, M } = require('./world');
const LINE = '#3A2E2A', SKINS = ['#E7B88F', '#B98159', '#7A4F34'], HAIR = ['#2E2420', '#6B4226', '#C9A04A', '#8A3B22', '#3B3F55'];
const TERRA = '#B5694B', SAP = '#4E8A55', CER = '#4E86B0', OCH = '#E3A92F', WOOD = '#A87850', DWOOD = '#7A5638';
const WALL = { off: '#D9DEE0', apt: '#E8CFA8', snack: '#E9B66A', sgl: '#E5D9C4', dbl: '#E5D9C4', pent: '#E5D9C4', clean: '#C9DCE0', lobby: '#EEDFC0', vac: '#CFC6B4', cons: '#CFC6B4', bare: '#9A8F82', stairs: '#E2D6BE' };
const hash = (a, b) => ((a * 73 + b * 151 + 17) * 2654435761 >>> 0) % 1000 / 1000;
let seed = 11; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
function sh(hex, p) { const n = parseInt(hex.slice(1), 16); let r = n >> 16, g = n >> 8 & 255, b = n & 255; const t = p > 0 ? 255 : 0, a = Math.abs(p);
  const m = v => Math.round(v + (t - v) * a); return '#' + [m(r), m(g), m(b)].map(v => v.toString(16).padStart(2, '0')).join(''); }

// ---------- people ----------
const TPL = [{ rx: 6, ry: 9, cy: -16, hr: 6.5, hy: -27.5 }, { rx: 5, ry: 10.5, cy: -18, hr: 6, hy: -29.5 }, { rx: 8, ry: 8, cy: -14, hr: 6.5, hy: -25.5 }, { rx: 6, ry: 9, cy: -16, hr: 6.5, hy: -27.5 }];
function person(x, fy, o, st) {
  const { t = 0, pose = 'stand', lvl = 0, dir = 1, s = 1, seed: sd = 0, hat = null } = o;
  const T = TPL[t], skin = SKINS[(sd * 7 + 1) % 3], hair = HAIR[(sd * 3 + t) % 5];
  const shirt = lvl >= 2 ? st[lvl] : [CER, TERRA, SAP, OCH][(sd + t) % 4], pants = ['#4A4F66', '#6B5646', '#3F5A55'][sd % 3];
  let b = '';
  if (pose === 'walk') b += `<rect x="-4.6" y="-10" width="4.2" height="10.5" rx="2.1" fill="${pants}" transform="rotate(22 -2.5 -9)"/><rect x=".4" y="-10" width="4.2" height="10.5" rx="2.1" fill="${pants}" transform="rotate(-22 2.5 -9)"/>`;
  else if (pose === 'sit') b += `<rect x="-3" y="-9.5" width="13" height="4.6" rx="2.3" fill="${pants}"/><rect x="6.5" y="-9" width="4.2" height="9.5" rx="2.1" fill="${pants}"/>`;
  else b += `<rect x="-5" y="-10" width="4.2" height="10.5" rx="2.1" fill="${pants}"/><rect x=".8" y="-10" width="4.2" height="10.5" rx="2.1" fill="${pants}"/>`;
  b += `<ellipse cx="0" cy="${T.cy}" rx="${T.rx}" ry="${T.ry}" fill="${shirt}"/>`;
  if (pose === 'sit') b += `<rect x="${T.rx - 3}" y="${T.cy - 1}" width="9" height="3.6" rx="1.8" fill="${shirt}"/>`;
  else if (pose === 'walk') b += `<rect x="${-T.rx - 1}" y="${T.cy - 5}" width="3.6" height="9" rx="1.8" fill="${shirt}" transform="rotate(20 ${-T.rx} ${T.cy - 5})"/><rect x="${T.rx - 2.6}" y="${T.cy - 5}" width="3.6" height="9" rx="1.8" fill="${shirt}" transform="rotate(-20 ${T.rx} ${T.cy - 5})"/>`;
  else b += `<rect x="${-T.rx - 2.2}" y="${T.cy - 5}" width="3.6" height="10" rx="1.8" fill="${shirt}"/><rect x="${T.rx - 1.4}" y="${T.cy - 5}" width="3.6" height="10" rx="1.8" fill="${shirt}"/>`;
  b += `<circle cx="0" cy="${T.hy}" r="${T.hr}" fill="${skin}"/>`;
  b += `<path d="M${-T.hr + .3} ${T.hy - 1}A${T.hr} ${T.hr} 0 0 1 ${T.hr - .3} ${T.hy - 1}Q0 ${T.hy - T.hr * .5} ${-T.hr + .3} ${T.hy - 1}z" fill="${hair}"/>`;
  if (sd % 2 === 0) b += `<circle cx="3.2" cy="${T.hy + 2}" r="1.5" fill="#E58A7A" opacity=".55"/>`;
  if (t === 3 || hat) b += `<ellipse cx="0" cy="${T.hy - T.hr + 1.5}" rx="${T.hr + 3}" ry="1.8" fill="${hat || OCH}"/><path d="M${-T.hr + 1} ${T.hy - T.hr + 1.5}q${T.hr - 1} -9 ${2 * T.hr - 2} 0z" fill="${hat || OCH}"/>`;
  const halo = lvl === 4 ? `<circle cx="0" cy="${T.hy}" r="${T.hr + 4}" fill="none" stroke="${st[4]}" stroke-width="1.6" class="halo"/>` : '';
  const tr = `translate(${x} ${fy}) scale(${dir * s} ${s})${lvl >= 3 ? ' rotate(8)' : ''}`;
  return `<g transform="${tr}"><g class="fo" transform="translate(-.9 .9)">${b}</g><g class="so">${b}</g>${halo}</g>`;
}
function badge(x, y, k, A) {
  const col = { g: A.good, w: A.warn, r: A.alert }[k];
  const sp = { g: `<circle cx="7" cy="7" r="7" fill="${col}"/><path d="M3.5 7.2l2.4 2.4 4.6-5" fill="none" stroke="#fff" stroke-width="1.8"/>`, w: `<path d="M7 0l7 7-7 7-7-7z" fill="${col}"/><path d="M7 3.6v4M7 9.2v1.4" stroke="${A.ink}" stroke-width="1.8"/>`, r: `<path d="M7 0l7.5 13H-.5z" fill="${col}"/><path d="M7 4.6v4.4M7 10.6v1" stroke="#fff" stroke-width="1.8"/>` }[k];
  return `<g transform="translate(${x} ${y})" stroke="${LINE}" stroke-width=".9">${sp}</g>`;
}

// ---------- rooms ----------
function room(type, x, y, w, ctx, fi, idx) {
  const st = ctx.st, fl = y + 51, v = (hash(fi, x) * 3) | 0, mir = type !== 'lobby' && hash(x, fi + 3) > .5;
  const tint = ((hash(fi + 5, x * 3) * 3 | 0) - 1) * .06, wc = sh(WALL[type], tint);
  const X = (dx, dw = 0) => mir ? x + w - dx - dw : x + dx, dir = mir ? -1 : 1;
  let back = '', ppl = '', front = '', uid = 0;
  const rect = (a, b, c, d, f, o = {}) => `${o.sh ? `<rect x="${a + 2}" y="${b + 2}" width="${c}" height="${d}" rx="${o.rx || 0}" fill="${LINE}" opacity=".18"/>` : ''}<rect x="${a}" y="${b}" width="${c}" height="${d}" rx="${o.rx || 0}" fill="${f}" ${o.op ? `opacity="${o.op}"` : ''}/>`;
  const Rf = (dx, top, dw, dh, f, o) => rect(X(dx, dw), fl - top, dw, dh, f, o);           // top = height of rect's top above floor
  const Ef = (dx, cy, rx, ry, f) => `<ellipse cx="${X(dx)}" cy="${fl - cy}" rx="${rx}" ry="${ry}" fill="${f}"/>`;
  const sg = s => `<g><g class="fo" transform="translate(-1 1)">${s}</g><g class="so">${s}</g></g>`;  // signature prop: stroke + misregistered fill
  const P = (dx, pose = 'stand', k = 0, extra = {}) => { const sd = Math.floor(hash(fi * 13 + k, x + dx) * 50); const lv = extra.lvl ?? (hash(k + 2, fi + x) < .55 ? 0 : Math.floor(hash(k, fi * 3 + x) * 5));
    ppl += person(X(dx), fl, { t: extra.t ?? Math.floor(hash(k + 9, x + fi) * 4), pose, lvl: lv, dir: extra.dir ?? dir, seed: sd, s: extra.s ?? 1, hat: extra.hat }, st); };
  const winPane = (dx, top, dw, dh, curt) => { const a = X(dx, dw), b = y + top; return `${rect(a - 2, b - 2, dw + 4, dh + 4, WOOD)}${rect(a, b, dw, dh, '#B9D3DA')}<path d="M${a} ${b + dh}L${a + dw * .35} ${b}H${a + dw * .5}L${a + dw * .15} ${b + dh}z" fill="#fff" opacity=".3"/><path d="M${a + dw / 2} ${b}v${dh}M${a} ${b + dh / 2}h${dw}" stroke="${WOOD}" stroke-width="1.6"/>${curt ? rect(a - 3, b - 3, 6, dh + 8, curt, { rx: 2 }) + rect(a + dw - 3, b - 3, 6, dh + 8, curt, { rx: 2 }) : ''}`; };
  const pool = (kind, cx, rw) => `<ellipse cx="${cx}" cy="${y + 14}" rx="${rw}" ry="40" fill="url(#pool${kind})"/>`;
  const lamp = (cx, col = '#F7C95A') => `<path d="M${cx} ${y + 5}v6" stroke="${LINE}" stroke-width="1.2"/><path d="M${cx - 6} ${y + 17}q6 -9 12 0z" fill="${col}"/><ellipse cx="${cx}" cy="${y + 17.5}" rx="3.5" ry="1.6" fill="#FFE9A0"/>`;
  // base: wall bands, ceiling band, floor strip
  let wall = rect(x, y, w, 56, wc) + rect(x, y + 33, w, 17, sh(wc, -.08)) + rect(x, y + 33, w, 3, sh(wc, -.16));
  if (type === 'apt') wall += `<rect x="${x}" y="${y + 5}" width="${w}" height="28" fill="url(#dabs)"/>`;
  if (type === 'off') wall += `<path d="M${x} ${y + 6}h${w}" stroke="#fff" stroke-width="1" opacity=".0"/>`;
  wall += `<rect x="${x}" y="${y}" width="${w}" height="5" fill="${LINE}" opacity="${type === 'vac' ? .22 : .12}"/>`;
  const floors = { off: '#9AA0A8', apt: '#B58A5E', snack: 'url(#checker)', sgl: '#8D7A8F', dbl: '#8D7A8F', pent: '#8D7A8F', clean: '#A9ADAA', lobby: 'url(#marble)', vac: '#B5AA97', cons: '#A09685', bare: '#756B60', stairs: '#9A8C78' };
  wall += rect(x, y + 50, w, 6, floors[type]);
  if (type === 'apt') for (let k = 10; k < w; k += 20) wall += `<path d="M${x + k} ${y + 50}v6" stroke="${LINE}" stroke-width=".8" opacity=".4"/>`;
  back += wall;
  const A = (a, b) => (v + a) % b;

  if (type === 'off') {
    if (v === 1) back += winPane(14, 9, 48, 19) + winPane(w - 62, 9, 48, 19); else back += winPane(10, 9, w - 20, 19);
    back += pool('C', x + w / 2, w * .4) + `<path d="M${x + w / 2 - 30} ${y + 5}h60" stroke="#fff" stroke-width="3" opacity=".8"/>`;
    const desk = (dx, k, per = true) => { front += sg(Rf(dx, 15, 42, 4, WOOD, { sh: 1 }) + Rf(dx + 2, 11, 38, 11, TERRA)) + Rf(dx + 8, 25, 13, 10, LINE, { rx: 1 }) + Rf(dx + 10, 23, 9, 7, '#F7C95A', { op: .9 }) + Rf(dx + 13, 15, 3, 2, LINE) ; };
    if (v === 0) { desk(8, 0); desk(76, 1); P(30, 'sit', 1); P(98, 'sit', 2); back += Rf(122, 26, 14, 26, SAP, { sh: 1 }); P(w - 18 > 130 ? 128 : 128, 'stand', 3, { dir: -dir }); front += Rf(116, 23, 20, 3, sh(SAP, .2)) ; back += Ef(18, 44, 7, 6, '#6A9A58') ; }
    if (v === 1) { back += Rf(66, 24, 6, 24, CER, { sh: 1 }); desk(12, 0); desk(84, 1); P(34, 'sit', 1, { dir: 1 }); P(106, 'sit', 2, { dir: -1 }); front += Rf(60, 22, 18, 3, sh(CER, .2)); back += Rf(w - 18, 22, 8, 22, TERRA) + Ef(w - 14, 28, 8, 7, '#6A9A58'); }
    if (v === 2) { back += sg(Rf(10, 36, 36, 22, '#FBF6EA', { sh: 1 })) + `<path d="M${X(14)} ${fl - 30}q10 -5 14 0t14 -3M${X(14)} ${fl - 22}h24" stroke="${CER}" stroke-width="1.6" fill="none"/>`;
      P(24, 'stand', 4, { dir: dir }); P(70, 'sit', 5, { dir: -dir }); P(98, 'sit', 6, { dir: dir }); P(120, 'sit', 7, { dir: -dir });
      front += sg(Rf(56, 15, 76, 4, WOOD, { sh: 1 }) + Rf(62, 11, 64, 11, DWOOD)); }
  } else if (type === 'apt') {
    back += winPane(w - 62 + (v === 1 ? -10 : 0), 8, 40, 24, OCH) + pool('W', x + w * .4, w * .4) + lamp(X(w * .45));
    if (v === 0) { back += sg(Rf(22, 22, 62, 12, TERRA, { sh: 1, rx: 4 }) + Rf(22, 12, 62, 12, sh(TERRA, .1), { rx: 4 })); P(48, 'sit', 1); P(70, 'sit', 2, { s: .9 });
      front += Rf(18, 16, 8, 14, sh(TERRA, -.1), { rx: 3 }) + Rf(80, 16, 8, 14, sh(TERRA, -.1), { rx: 3 }); back += Rf(118, 14, 36, 14, DWOOD) + Rf(121, 28, 30, 18, '#2E3544', { rx: 2 }) + Rf(124, 25, 24, 12, '#6FA8D0', { rx: 1 }); P(170, 'stand', 3); }
    if (v === 1) { back += Rf(14, 40, 5, 38, DWOOD) + sg(Rf(14, 16, 84, 12, CER, { sh: 1, rx: 3 })) + Rf(18, 21, 22, 7, '#F2E8D0', { rx: 3 }) + Rf(104, 16, 14, 16, WOOD) + `<path d="M${X(111)} ${fl - 16}v-10" stroke="${LINE}" stroke-width="1.4"/><path d="M${X(104)} ${fl - 25}h14l-3 -8h-8z" fill="#F7C95A"/>`; P(66, 'sit', 4, { s: .95 }); P(150, 'stand', 5); }
    if (v === 2) { back += sg(Rf(w - 76, 24, 64, 24, SAP, { sh: 1 }) + Rf(w - 76, 26, 64, 3, '#EDE6D2')) + Rf(w - 70, 40, 18, 14, '#D8D0BE', { rx: 1 }) + Rf(w - 44, 36, 18, 10, '#D8D0BE', { rx: 5 }); P(w - 60 > 0 ? 126 : 120, 'stand', 6, { dir: -dir });
      back += sg(Rf(22, 17, 34, 3, WOOD, { sh: 1 }) + Rf(36, 14, 5, 14, DWOOD)); P(30, 'sit', 7); P(50, 'sit', 8, { dir: -dir }); back += Ef(w - 12, 22, 8, 8, '#6A9A58') + Rf(w - 15, 14, 6, 10, TERRA); }
  } else if (type === 'snack') {
    let aw = ''; for (let k = 0; k < w; k += 16) aw += `<path d="M${x + k} ${y + 5}h16v6q-8 6 -16 0z" fill="${(k / 16) % 2 ? '#F4E8C8' : TERRA}"/>`; back += rect(x, y, w, 6, TERRA) + aw;
    back += pool('A', x + w / 2, w * .42) + [.2, .5, .8].map(f => lamp(X(w * f), '#E3A92F')).join('');
    if (v === 0) { back += rect(X(14, 44), y + 18, 44, 14, '#2E3544', { rx: 1 }) + `<path d="M${X(20, 0)} ${y + 24}h${dir * 30}M${X(20, 0)} ${y + 28}h${dir * 20}" stroke="#F7C95A" stroke-width="1.6"/>`;
      P(120, 'stand', 1); front += sg(Rf(80, 18, 100, 4, WOOD, { sh: 1 }) + Rf(82, 14, 96, 14, TERRA));
      for (let k = 0; k < 3; k++) { P(94 + k * 30, 'sit', 2 + k, { dir: -dir }); } front += [0, 1, 2].map(k => Rf(90 + k * 30, 9, 3, 9, LINE) + Rf(84 + k * 30, 11, 15, 3, CER, { rx: 1.5 })).join(''); }
    if (v === 1) for (let k = 0; k < 2; k++) { const bx = 12 + k * 92; back += Rf(bx, 30, 6, 22, sh(CER, -.1), { rx: 2 }) + Rf(bx + 66, 30, 6, 22, sh(CER, -.1), { rx: 2 }); P(bx + 20, 'sit', 2 + k * 2, { dir: dir }); P(bx + 54, 'sit', 3 + k * 2, { dir: -dir }); front += sg(Rf(bx + 28, 16, 18, 3, WOOD, { sh: 1 }) + Rf(bx + 35, 13, 4, 13, DWOOD)) + Rf(bx + 4, 13, 22, 8, CER, { rx: 3 }) + Rf(bx + 48, 13, 22, 8, CER, { rx: 3 }); }
    if (v === 2) { P(26, 'stand', 1); P(w - 30, 'stand', 2, { dir: -dir }); P(w / 2 + 6, 'stand', 3); front += sg(Rf(w / 2 - 44, 18, 88, 5, '#F2E8D0', { sh: 1 }) + Rf(w / 2 - 42, 14, 84, 14, SAP)); [0, 1, 2, 3].forEach(k => { front += Rf(w / 2 - 36 + k * 20, 22, 14, 4, [OCH, TERRA, CER, OCH][k], { rx: 2 }); }); }
  } else if (type === 'sgl' || type === 'dbl' || type === 'pent') {
    const cur = [CER, '#9A82C8', TERRA][v];
    if (type !== 'sgl') back += winPane(type === 'pent' ? 14 : w - 42, 9, type === 'pent' ? 52 : 28, 21, cur);
    back += pool('W', x + w / 2, w * .45) + `<path d="M${X(w - 14)} ${y + 12}l5 7h-10z" fill="#F7C95A"/>`;
    const bed = (dx, bw, col) => sg(Rf(dx, 26, 4, 26, DWOOD) + Rf(dx, 13, bw, 10, col, { sh: 1, rx: 3 })) + Rf(dx + 4, 17, 14, 5, '#F4EBD6', { rx: 2.5 });
    if (type === 'sgl') { back += bed(5, w - 24, [CER, SAP, TERRA][v]) + Rf(w - 13, 12, 8, 12, WOOD); if (v === 1) back += Rf(w - 13, 23, 8, 6, '#F7C95A', { rx: 2 }); if (hash(fi, x + 1) > .45) { P(w - 30, 'stand', 1, { dir: -dir }); } }
    if (type === 'dbl') { back += bed(5, 40, CER); if (v === 1) { back += sg(Rf(58, 18, 28, 3, WOOD) + Rf(62, 15, 4, 15, DWOOD)); P(72, 'sit', 2); } else back += bed(50, 38, TERRA); if (hash(fi + 1, x) > .35) P(v === 1 ? 72 : 44, 'stand', 3); }
    if (type === 'pent') { back += `<path d="M${x + w / 2 + 20} ${y + 5}v8" stroke="${LINE}" stroke-width="1.4"/><path d="M${x + w / 2 + 6} ${y + 13}h28l-5 9h-18z" fill="#F7C95A"/>` + `<circle cx="${x + w / 2 + 20}" cy="${y + 24}" r="2" fill="#FFE9A0"/>` + bed(6, 76, '#9A82C8') + Rf(100, 16, 44, 12, TERRA, { sh: 1, rx: 5 }) + Rf(100, 24, 44, 9, sh(TERRA, .1), { rx: 4 }); P(120, 'sit', 4); if (v > 0) P(150, 'stand', 5, { dir: -dir }); }
  } else if (type === 'clean') {
    back += `<rect x="${x + 8}" y="${y + 9}" width="${w - 16}" height="12" fill="${CER}" opacity=".16" rx="3"/>` + pool('C', x + w / 2, w * .4);
    if (v === 0) { for (let k = 0; k < 4; k++) back += sg(Rf(10 + k * 34, 28, 28, 28, ['#EFF2F0', '#DDE8EC', '#EFF2F0', '#DDE8EC'][k], { sh: 1, rx: 3 })) + `<circle cx="${X(24 + k * 34)}" cy="${fl - 15}" r="8" fill="${CER}" opacity=".85"/><circle cx="${X(24 + k * 34)}" cy="${fl - 15}" r="5" fill="#BEDDE8"/>`; P(w - 42, 'walk', 1); front += Rf(w - 53, 14, 10, 6, OCH, { rx: 1 }); }
    if (v === 1) { back += `<path d="M${x + 12} ${y + 12}H${x + w - 14}" stroke="${LINE}" stroke-width="2.2"/>`; for (let k = 0; k < 7; k++) back += `<path d="M${x + 22 + k * 24} ${y + 12}l-7 9v18h14v-18z" fill="${[TERRA, '#F2E8D0', CER, OCH, SAP, '#F2E8D0', TERRA][k]}" opacity=".95"/>`; P(40, 'stand', 1); P(150, 'walk', 2); }
    if (v === 2) { back += sg(Rf(20, 14, 64, 4, '#D8D0BE', { sh: 1 }) + Rf(24, 10, 56, 10, DWOOD)); [0, 1, 2].forEach(k => back += Rf(28 + k * 18, 22, 14, 6, [OCH, CER, TERRA][k], { rx: 1.5 })); P(48, 'stand', 3); back += sg(Rf(w - 70, 22, 40, 18, '#B5C1C8', { rx: 3, sh: 1 })) + Ef(w - 62, 2, 4, 4, LINE) + Ef(w - 38, 2, 4, 4, LINE); P(w - 90, 'walk', 4, { dir: -dir }); }
  } else if (type === 'lobby') {
    const left = x < ctx.tx + 100;
    for (let k = 0; k < 4; k++) back += rect(x + 8 + k * 120, y, 8, 50, sh(wc, -.12)) + rect(x + 6 + k * 120, y + 44, 12, 6, sh(wc, -.2));
    back += pool('W', x + w / 2, w * .42);
    for (let k = 0; k < 4; k++) back += lamp(x + 64 + k * 96, '#F7C95A');
    if (left) { back += winPane(36, 10, 84, 30) + sg(Rf(160, 24, 100, 20, TERRA, { sh: 1 }) + Rf(160, 26, 100, 3, WOOD)) + rect(x + 170, y + 12, 78, 11, '#2E3544', { rx: 2 }) + `<path d="M${x + 178} ${y + 17.5}h60" stroke="#F7C95A" stroke-width="2.4"/>` + Ef(300, 22, 12, 13, '#6A9A58') + Rf(296, 12, 9, 12, TERRA);
      P(205, 'stand', 1, { lvl: 0 }); P(100, 'walk', 2); P(130, 'stand', 3); P(300 - 40, 'walk', 4, { dir: -1 }); P(340, 'stand', 5); P(60, 'walk', 6); }
    else { back += winPane(24, 10, 70, 30) + winPane(108, 10, 70, 30) + sg(`<circle cx="${x + 262}" cy="${fl - 18}" r="19" fill="#B9D3DA"/>` + Rf(243, 38, 38, 3, WOOD)) + `<path d="M${x + 262} ${fl - 36}v36M${x + 243} ${fl - 18}h38" stroke="${WOOD}" stroke-width="2.4"/>` + sg(Rf(310, 18, 60, 10, SAP, { sh: 1, rx: 4 }) + Rf(310, 26, 60, 12, sh(SAP, .1), { rx: 4 }));
      P(120, 'stand', 7); P(150, 'walk', 8); P(210, 'walk', 9, { dir: -1 }); P(330, 'sit', 10); P(350, 'sit', 11, { dir: -1 }); P(284, 'stand', 12, { lvl: 3 }); }
  } else if (type === 'vac') {
    back += `<rect x="${x + w * .2}" y="${y + 8}" width="${w * .6}" height="20" fill="#7E8B96" opacity=".55"/>` + `<path d="M${x + 6} ${y + 50}h${w - 12}" stroke="${LINE}" opacity=".2"/>`;
    const cx = x + w / 2; back += `<path d="M${cx - 18} ${y + 5}L${cx - 14} ${y + 14}M${cx + 18} ${y + 5}L${cx + 14} ${y + 14}" stroke="${LINE}" stroke-width="1"/><g><g class="fo" transform="translate(-1 1)"><rect x="${cx - 27}" y="${y + 14}" width="54" height="18" fill="#F2E8D0"/></g><g class="so"><rect x="${cx - 27}" y="${y + 14}" width="54" height="18" fill="#F2E8D0"/></g></g><text x="${cx}" y="${y + 27}" text-anchor="middle" font-size="10" font-family="Carlito,sans-serif" font-weight="700" fill="${TERRA}">FOR RENT</text>`;
    if (w > 100) back += `<path d="M${x + 20} ${y + 48}q8 -6 16 0" stroke="${LINE}" opacity=".25" fill="none"/>`;
  } else if (type === 'cons') {
    back += rect(x, y, w, 56, '#D8CFBC'); const hz = rect(x, y, w, 6, 'url(#hazard)') + rect(x, y + 44, w, 6, 'url(#hazard)');
    for (let k = 0; k < 5; k++) back += rect(x + 10 + k * 46, y + 6, 5, 44, WOOD) ; back += `<path d="M${x + 12} ${y + 8}L${x + 56} ${y + 48}M${x + 58} ${y + 8}L${x + 102} ${y + 48}" stroke="${DWOOD}" stroke-width="3"/>` + hz;
    back += `<path d="M${x + 150} ${y + 50}l8 -22 8 22" stroke="${LINE}" stroke-width="2" fill="none"/><rect x="${x + 150}" y="${y + 24}" width="16" height="8" rx="2" fill="#FFE27A"/><ellipse cx="${x + 160}" cy="${y + 30}" rx="30" ry="22" fill="url(#poolA)"/>` + sg(Rf(184, 12, 30, 12, OCH, { rx: 2 }));
    P(130, 'stand', 2, { hat: OCH, t: 3 });
  } else if (type === 'bare') {
    back += `<path d="M${x} ${y + 8}h${w}M${x} ${y + 15}h${w}" stroke="#6B6358" stroke-width="4"/><path d="M${x} ${y + 9}h${w}" stroke="#B5AA97" stroke-width="1" opacity=".7"/>` + rect(x + 60, y, 8, 50, '#8A7F72');
    back += Rf(20, 15, 30, 15, WOOD, { sh: 1 }) + Rf(54, 11, 22, 11, DWOOD, { sh: 1 }) + Rf(180, 12, 40, 12, '#6B6358');
    back += `<path d="M${x + 130} ${y + 4}v10" stroke="${LINE}"/><circle cx="${x + 130}" cy="${y + 17}" r="3" fill="#FFE27A"/><ellipse cx="${x + 130}" cy="${y + 28}" rx="30" ry="24" fill="url(#poolA)"/>`;
  } else if (type === 'stairs') {
    back += rect(x, y, w, 56, '#E6DAC2');
    for (let k = 0; k < 6; k++) back += sg(Rf(6 + k * 14, 3 + k * 7, 14, 3 + k * 7, '#BBA98A')) ;
    back += `<path d="M${X(6)} ${fl - 44}L${X(90)} ${fl - 6}" stroke="${LINE}" stroke-width="2" opacity=".6"/>`; if (hash(fi, x + 2) > .3) P(44, 'walk', 3, { s: .95 }), ppl = ppl.replace(/translate\(([\d.]+) [\d.]+\)/, (m, a) => `translate(${a} ${fl - 21})`);
  }
  return `<g filter="url(#pe)">${back}</g><g filter="url(#pe3)">${ppl}</g>${front ? `<g filter="url(#pe)">${front}</g>` : ''}`;
}

// ---------- backdrop ----------
function city(W, gy, col, minH, maxH, op, windows, tint) {
  let x = -30, t = '';
  while (x < W) { const w = 40 + rnd() * 56, h = minH + rnd() * (maxH - minH), c = tint(col, rnd());
    t += `<rect x="${x}" y="${gy - h}" width="${w}" height="${h + 6}" fill="${c}" opacity="${op}"/>`;
    const r = rnd(); if (r < .25) t += `<path d="M${x - 2} ${gy - h}l${w / 2 + 2} -16 ${w / 2 + 2} 16z" fill="${sh(c, -.1)}" opacity="${op}"/>`;
    else if (r < .5) t += `<rect x="${x + w * .3}" y="${gy - h - 18}" width="${w * .4}" height="14" rx="2" fill="${sh(c, -.12)}" opacity="${op}"/><path d="M${x + w * .3} ${gy - h - 4}v4M${x + w * .7} ${gy - h - 4}v4" stroke="${sh(c, -.25)}" stroke-width="2"/>`;
    if (windows) for (let yy = gy - h + 10; yy < gy - 14; yy += 14) for (let xx = x + 6; xx < x + w - 8; xx += 12) if (rnd() < .35) t += `<rect x="${xx}" y="${yy}" width="4" height="5" fill="${rnd() < .3 ? '#F7DDA0' : sh(c, .22)}" opacity=".85"/>`;
    x += w + 2 + rnd() * 8; }
  return t;
}
function world_gouache(skin, o = {}) {
  seed = 11;
  const st = skin.st, { W = 1403, H = 788, tx = 285, gy = 768, ev = {}, fire = true, queue = true, sel = null } = o;
  const ctx = { st, tx }, A = { good: skin.good, warn: skin.warn, alert: skin.alert, ink: skin.ink };
  const fy = f => gy - 56 - 64 * f;
  const lx = tx + 24 * M, rx = tx + 28 * M;
  let s = `<svg xmlns="http://www.w3.org/2000/svg" width="1824" height="1024" viewBox="0 0 ${W} ${H}" class="world"><defs>
  <style>.fo *{stroke:none!important}.so *{fill:none!important;stroke:${LINE};stroke-width:1.7;stroke-linejoin:round;stroke-linecap:round}.so .halo{stroke-width:1.6}.so{opacity:.96}</style>
  <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#8FB6CF"/><stop offset="1" stop-color="#F2DDB5"/></linearGradient>
  <linearGradient id="mist" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F2DDB5" stop-opacity="0"/><stop offset="1" stop-color="#F2DDB5" stop-opacity=".75"/></linearGradient>
  <radialGradient id="poolW"><stop offset="0" stop-color="#FFB347" stop-opacity=".38"/><stop offset="1" stop-color="#FFB347" stop-opacity="0"/></radialGradient>
  <radialGradient id="poolA"><stop offset="0" stop-color="#FFA52E" stop-opacity=".42"/><stop offset="1" stop-color="#FFA52E" stop-opacity="0"/></radialGradient>
  <radialGradient id="poolC"><stop offset="0" stop-color="#FFF6D8" stop-opacity=".42"/><stop offset="1" stop-color="#FFF6D8" stop-opacity="0"/></radialGradient>
  <radialGradient id="sunG"><stop offset="0" stop-color="#FFF3C4" stop-opacity=".9"/><stop offset=".4" stop-color="#FFF3C4" stop-opacity=".35"/><stop offset="1" stop-color="#FFF3C4" stop-opacity="0"/></radialGradient>
  <pattern id="dabs" width="14" height="14" patternUnits="userSpaceOnUse"><circle cx="4" cy="4" r="1.5" fill="#fff" opacity=".28"/><circle cx="11" cy="11" r="1.5" fill="#fff" opacity=".28"/></pattern>
  <pattern id="checker" width="12" height="6" patternUnits="userSpaceOnUse"><rect width="12" height="6" fill="#F2E8D0"/><rect width="6" height="6" fill="#8A4A36"/></pattern>
  <pattern id="marble" width="24" height="6" patternUnits="userSpaceOnUse"><rect width="24" height="6" fill="#E9DFC8"/><path d="M0 3L6 0L12 3L6 6zM12 3L18 0L24 3L18 6z" fill="#B9A98C"/></pattern>
  <pattern id="hazard" width="12" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(35)"><rect width="6" height="12" fill="${OCH}"/><rect x="6" width="6" height="12" fill="${LINE}"/></pattern>
  <filter id="pe" x="-3%" y="-3%" width="106%" height="106%"><feTurbulence type="fractalNoise" baseFrequency=".035" numOctaves="2" seed="3"/><feDisplacementMap in="SourceGraphic" scale="5"/></filter>
  <filter id="pe3" x="-10%" y="-10%" width="120%" height="120%"><feTurbulence type="fractalNoise" baseFrequency=".035" numOctaves="2" seed="3"/><feDisplacementMap in="SourceGraphic" scale="3"/></filter>
  <filter id="bristle" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".02 .4" numOctaves="2" seed="9"/><feColorMatrix values="0 0 0 0 .3 0 0 0 0 .2 0 0 0 0 .12 0 0 0 .3 -.07"/></filter>
  <filter id="grain"><feTurbulence type="fractalNoise" baseFrequency=".8" numOctaves="3" seed="5"/><feColorMatrix values="0 0 0 0 .3 0 0 0 0 .22 0 0 0 0 .15 0 0 0 .5 -.18"/></filter>
  <clipPath id="vp"><rect width="${W}" height="${H}"/></clipPath></defs><g clip-path="url(#vp)">`;
  // sky
  s += `<g filter="url(#pe)"><rect x="-10" y="-10" width="${W + 20}" height="${H + 20}" fill="url(#sky)"/>`;
  const sx = 1180, sy = 120; s += `<circle cx="${sx}" cy="${sy}" r="110" fill="url(#sunG)"/><circle cx="${sx}" cy="${sy}" r="36" fill="#FFF0B8"/>`;
  for (const [cx, cy, k] of [[110, 90, 1.1], [520, 50, .8], [860, 130, 1], [1290, 60, .7], [60, 230, .7]]) {
    s += `<g transform="translate(${cx} ${cy}) scale(${k})" fill="#FFF4DC" opacity=".85">` + [[0, 0, 44, 12], [24, -10, 28, 15], [-24, -6, 24, 12], [8, 5, 36, 8]].map(([a, b, rx_, ry]) => `<ellipse cx="${a + rnd() * 3}" cy="${b}" rx="${rx_}" ry="${ry}"/>`).join('') + `</g>`; }
  const lt = (c, r) => sh(c, (r - .5) * .1);
  s += city(W, gy, '#C9D1CF', 230, 420, .9, false, lt) + city(W, gy, '#A9B6BD', 130, 270, .95, false, lt) + `<rect y="${gy - 330}" width="${W}" height="330" fill="url(#mist)"/>` + city(W, gy, '#8FA0AD', 50, 150, 1, true, lt) + `</g>`;
  // ground + soil
  s += `<g filter="url(#pe)"><rect y="${gy - 2}" width="${W}" height="${H - gy + 12}" fill="#8A6A4A"/>`;
  for (let k = 0; k < 10; k++) s += `<path d="M${rnd() * W} ${gy + 14 + rnd() * 40}q30 -7 70 0" stroke="#6F523A" stroke-width="3" fill="none" opacity=".6"/>`;
  s += `<rect y="${gy - 9}" width="${W}" height="9" fill="#7A8A5B"/><rect y="${gy - 2}" width="${W}" height="4" fill="#6B5F55"/>`;
  for (let k = 0; k < 90; k++) { const gx = rnd() * W; if (gx > tx - 10 && gx < tx + 842) continue; s += `<path d="M${gx} ${gy - 8}l-2 -7M${gx + 2} ${gy - 8}l1 -9M${gx + 4} ${gy - 8}l3 -6" stroke="#6B7A4C" stroke-width="1.5" stroke-linecap="round"/>`; }
  const tree = (x, k) => `<g transform="translate(${x} ${gy - 8}) scale(${k})"><path d="M-3 0v-34h6v34z" fill="${DWOOD}"/><circle cx="0" cy="-48" r="22" fill="#5F8F4E"/><circle cx="-14" cy="-38" r="14" fill="#6A9A58"/><circle cx="13" cy="-55" r="14" fill="#7BA864"/><circle cx="2" cy="-60" r="9" fill="#8DB46E"/></g>`;
  for (const [x, k] of [[40, 1.1], [112, .9], [188, 1.15], [tx + 880, 1], [tx + 950, 1.2], [tx + 1030, .9]]) s += tree(x, k);
  s += `<g transform="translate(${tx - 36} ${gy - 8})"><rect x="-2" y="-64" width="4" height="64" fill="${LINE}"/><path d="M0 -64h18" stroke="${LINE}" stroke-width="3"/><circle cx="18" cy="-61" r="5" fill="#F7C95A"/></g>`;
  s += `<g transform="translate(${tx + 870} ${gy - 6})"><rect x="0" y="-16" width="64" height="15" rx="6" fill="${TERRA}"/><rect x="12" y="-28" width="34" height="14" rx="6" fill="#B9D3DA"/><circle cx="14" cy="-1" r="5.5" fill="${LINE}"/><circle cx="50" cy="-1" r="5.5" fill="${LINE}"/></g></g>`;
  // tower
  const roomRects = {}; let tow = '', shaft = '', slabs = '';
  for (let f = 9; f >= -1; f--) {
    const y = fy(f), [left, right] = FL[f]; let x = tx, i = 0;
    left.forEach(([t, w], k) => { tow += room(t, x, y, w * M, ctx, f * 10 + k, k); roomRects[`${f}-L${k}`] = [x, y, w * M, 56, t]; x += w * M; });
    x = rx; right.forEach(([t, w], k) => { tow += room(t, x, y, w * M, ctx, f * 10 + 5 + k, k); roomRects[`${f}-R${k}`] = [x, y, w * M, 56, t]; x += w * M; });
    let px = tx; for (const [, w] of left) { px += w * M; tow += `<rect x="${px - 1.5}" y="${y}" width="3" height="56" fill="${LINE}" opacity=".5"/>`; }
    px = rx; for (const [, w] of right) { px += w * M; tow += `<rect x="${px - 1.5}" y="${y}" width="3" height="56" fill="${LINE}" opacity=".5"/>`; }
    shaft += `<rect x="${lx}" y="${y}" width="64" height="56" fill="#3A4660"/><rect x="${lx + 6}" y="${y}" width="52" height="56" fill="#46547A"/>` + `<rect x="${lx + 11}" y="${y + 11}" width="20" height="45" fill="#8E9DB5"/><rect x="${lx + 33}" y="${y + 11}" width="20" height="45" fill="#8E9DB5"/><rect x="${lx + 30}" y="${y + 11}" width="4" height="45" fill="${LINE}" opacity=".5"/><path d="M${lx + 14} ${y + 14}l5 -3 5 3z" fill="#B9C6D8"/><rect x="${lx + 26}" y="${y + 4}" width="12" height="5" rx="2.5" fill="#F7C95A"/>`;
    slabs += `<rect x="${tx - 8}" y="${y + 56}" width="848" height="8" fill="#4A5470"/><rect x="${tx - 8}" y="${y + 56}" width="848" height="2" fill="#fff" opacity=".16"/>`;
  }
  const ry = fy(9) - 8, walls = `<rect x="${tx - 8}" y="${ry}" width="8" height="${gy - ry + 64}" fill="#4A5470"/><rect x="${tx + 832}" y="${ry}" width="8" height="${gy - ry + 64}" fill="#4A5470"/>`;
  s += `<g filter="url(#pe)">${tow}${shaft}${slabs}${walls}</g>`;
  s += `<rect x="${tx}" y="${ry}" width="832" height="${gy - ry + 64}" filter="url(#bristle)" style="mix-blend-mode:multiply"/>`;
  // roof
  s += `<g filter="url(#pe)"><rect x="${tx - 12}" y="${ry - 8}" width="856" height="16" fill="#4A5470"/><rect x="${tx - 12}" y="${ry - 8}" width="856" height="3" fill="#fff" opacity=".2"/>`;
  s += `<g transform="translate(${tx + 640} ${ry - 8})"><rect x="0" y="-32" width="54" height="32" rx="4" fill="#B9AB95"/><path d="M9 -32v32M20 -32v32M31 -32v32M42 -32v32" stroke="${LINE}" opacity=".3"/><path d="M-3 -32h60l-6 -8h-48z" fill="#8F8270"/><rect x="66" y="-22" width="44" height="22" rx="3" fill="#EBDDBD"/><circle cx="88" cy="-11" r="8" fill="none" stroke="${LINE}" stroke-width="2.4"/></g>`;
  s += `<g transform="translate(${tx + 780} ${ry - 8})"><path d="M0 0V-64" stroke="${LINE}" stroke-width="3"/><path d="M-12 -22h24M-8 -38h16M-5 -52h10" stroke="${LINE}" stroke-width="2.2"/><circle cx="0" cy="-67" r="4" fill="${skin.alert}"/></g>`;
  s += `<g transform="translate(${tx + 26} ${ry - 8})"><rect x="0" y="-30" width="188" height="30" rx="3" fill="#3A4660"/><rect x="3" y="-27" width="182" height="24" rx="2" fill="none" stroke="#F7C95A" stroke-width="1.2" opacity=".7"/><text x="94" y="-9.5" text-anchor="middle" font-family="Caladea,serif" font-weight="700" font-size="16" letter-spacing="3" fill="#F7C95A">MARLOW COURT</text></g></g>`;
  // floor plaques
  for (let f = 9; f >= 0; f--) s += `<g transform="translate(${tx - 26} ${fy(f) + 28})"><circle r="11" fill="#F2E8D0" stroke="${LINE}" stroke-width="1.6"/><text y="5" text-anchor="middle" font-family="Caladea,serif" font-weight="700" font-size="${f === 0 ? 13 : 14}" fill="${LINE}">${f === 0 ? 'G' : f}</text></g>`;
  s += `<g transform="translate(${tx - 26} ${fy(-1) + 28})"><circle r="11" fill="#D8CFBC" stroke="${LINE}" stroke-width="1.6"/><text y="4" text-anchor="middle" font-family="Caladea,serif" font-weight="700" font-size="11" fill="${LINE}">B1</text></g>`;
  // lift cars
  const car = (f, n, lv) => { const y = fy(f) + 8; let t = `<g filter="url(#pe3)"><rect x="${lx + 8}" y="${y}" width="48" height="48" rx="3" fill="#EFE4CE"/><rect x="${lx + 8}" y="${y}" width="48" height="5" fill="${LINE}" opacity=".15"/></g>`; let pp = '';
    for (let k = 0; k < n; k++) pp += person(lx + 20 + k * 14, y + 47, { t: (k + f) % 4, lvl: lv[k % lv.length], seed: k * 5 + f, s: .88, dir: k % 2 ? -1 : 1 }, st);
    return t + `<g filter="url(#pe3)">${pp}</g><g class="so"><rect x="${lx + 8}" y="${y}" width="48" height="48" rx="3"/></g>`; };
  s += `<path d="M${lx + 22} ${ry}V${fy(5) + 8}M${lx + 42} ${ry}V${fy(1) + 8}" stroke="${LINE}" stroke-width="1.5"/>` + car(5, 2, [1, 2]) + car(1, 3, [0, 1, 1]);
  // queue
  if (queue) { const y = fy(8) + 51; let q = ''; [3, 4, 3, 2, 3].forEach((l, k) => q += person(lx - 14 - k * 17, y, { t: k % 4, lvl: l, seed: k * 3 + 1, pose: k % 2 ? 'stand' : 'walk', dir: 1, s: 1 }, st));
    s += `<g filter="url(#pe3)">${q}</g><g transform="translate(${lx - 108} ${fy(8) + 2})"><rect width="58" height="19" rx="4" fill="#EFE4CE" stroke="${LINE}" stroke-width="1.4"/><g transform="translate(5 3)">${[1, 2, 3, 4, 4].map((h, k) => `<rect x="${k * 4}" y="${14 - h * 3.2}" width="3" height="${h * 3.2}" fill="${skin.alert}"/>`).join('')}</g><text x="28" y="14" font-family="Carlito,sans-serif" font-size="11" font-weight="700" fill="${LINE}">38 s</text></g>`; }
  for (const [k, v] of Object.entries(ev)) { const r = roomRects[k]; if (r) s += badge(r[0] + 6, r[1] + 7, v, A); }
  if (fire) { const r = roomRects['4-L0'];
    s += `<g filter="url(#pe)"><ellipse cx="${r[0] + 150}" cy="${r[1] + 14}" rx="52" ry="15" fill="#3b3a3c" opacity=".5"/>`;
    for (const [dx, sc] of [[100, 1.2], [128, 1.8], [160, 1.15], [184, .85]]) s += `<g transform="translate(${r[0] + dx} ${r[1] + 52}) scale(${sc})"><path d="M0 0c-9 0-12-8-8-16 2-5 4-8 3-14 6 4 12 10 11 18 2-2 3-4 3-7 4 7 3 19-9 19z" fill="#E8701F"/><path d="M0 0c-4 0-6-4-4-8 3 2 4-3 4-7 4 4 6 10 3 13-1 1-2 2-3 2z" fill="#FFD84A"/></g>`;
    s += `<rect x="${r[0] + 2}" y="${r[1] + 2}" width="${r[2] - 4}" height="52" fill="none" stroke="${skin.alert}" stroke-width="3" stroke-dasharray="9 5"/></g>` + badge(r[0] + r[2] - 22, r[1] + 7, 'r', A); }
  if (sel) { const r = roomRects[sel]; s += `<g filter="url(#pe)"><rect x="${r[0] - 1}" y="${r[1] - 1}" width="${r[2] + 2}" height="58" fill="none" stroke="${skin.amber}" stroke-width="4"/></g>`; }
  s += `<rect width="${W}" height="${H}" filter="url(#grain)" opacity=".35"/></g></svg>`;
  return { svg: s, roomRects, fy, lx, tx, gy };
}
module.exports = { world_gouache };
