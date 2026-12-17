// Ink-wash (sumi-e) world drawing. world-art-direction.md section 0 + 2. Authoring scale 16 px/m; floor 64 (56 interior + 8 slab).
// Own file: does not touch world.js. Reuses FL (floor plan) only.
const { FL, M } = require('./world');
const hash = (a, b) => ((a * 73 + b * 151 + 17) * 2654435761 >>> 0) % 1000 / 1000;

const DAY = { paper: '#F2EEE4', paper2: '#E4E0D5', ink: '#1E1D1B', w1: '#E4E0D5', w2: '#CFCCC3', w3: '#9C9A94', w4: '#5A5A57', red: '#C8372D', gold: '#E9C46A', pine: '#3F5E4E', ochre: '#C99A3A', indigo: '#3B4D6B', sun: '#D9D4C6', walls: ['#E4E0D5', '#E9E5DB', '#DFDBCF'], night: false };
const NIGHT = { paper: '#3A3B3E', paper2: '#2E2F32', ink: '#E4E0D5', w1: '#46474A', w2: '#55565A', w3: '#7B7B7B', w4: '#B5B2A8', red: '#D9483D', gold: '#E9C46A', pine: '#5E8A74', ochre: '#C99A3A', indigo: '#7A8FB5', sun: '#EDEAE0', walls: ['#46474A', '#4B4C4F', '#414245'], night: true };

// tapered brush polygon from (x1,y1) to (x2,y2): width w0 at start, w1 at end
const taper = (x1, y1, x2, y2, w0, w1, fill, op = 1) => {
  const dx = x2 - x1, dy = y2 - y1, l = Math.hypot(dx, dy) || 1, nx = -dy / l, ny = dx / l;
  return `<path d="M${(x1 + nx * w0 / 2).toFixed(1)} ${(y1 + ny * w0 / 2).toFixed(1)}L${(x2 + nx * w1 / 2).toFixed(1)} ${(y2 + ny * w1 / 2).toFixed(1)}L${(x2 - nx * w1 / 2).toFixed(1)} ${(y2 - ny * w1 / 2).toFixed(1)}L${(x1 - nx * w0 / 2).toFixed(1)} ${(y1 - ny * w0 / 2).toFixed(1)}z" fill="${fill}" opacity="${op}"/>`;
};

function person(x, y, lvl, t, pose, s, P) {
  const sit = pose === 'sit', walk = pose === 'walk';
  const H = sit ? 26 : 36, hr = 5.4, hy = -H + hr, ny = -H + 2 * hr - 1.2;
  const red = lvl >= 3, fill = red ? P.red : P.ink, op = red ? .92 : .86;
  const sh = [7.5, 5.8, 9.5, 6.2][t];
  let bw = sit ? sh + .5 : [9, 4.2, 8, 4.8][t];
  let bot = walk ? -13 : 0;
  if (walk) bw = sh * .55;
  const mid = (ny + bot) / 2 + (t === 2 ? 2 : 0);
  let g = '';
  if (!sit && !walk) g += `<ellipse cx="0" cy="0.5" rx="9" ry="1.6" fill="${P.ink}" opacity=".13"/>`;
  g += `<path d="M0 ${ny}C${sh * .7} ${ny} ${sh} ${ny + 2.5} ${sh} ${ny + 7}C${sh} ${mid + 3} ${bw} ${bot - 8} ${bw} ${bot}L${-bw} ${bot}C${-bw} ${bot - 8} ${-sh} ${mid + 3} ${-sh} ${ny + 7}C${-sh} ${ny + 2.5} ${-sh * .7} ${ny} 0 ${ny}z" fill="${fill}" opacity="${op}"/>`;
  if (walk) g += taper(-1.4, -13.5, -6, 0, 3.4, 1.6, P.ink, .86) + taper(1.4, -13.5, 5, 0, 3.4, 1.6, P.ink, .86);
  g += `<circle cx="0" cy="${hy}" r="${hr}" fill="${P.ink}" opacity=".9"/>`;
  if (t === 3) g += `<ellipse cx="0" cy="${-H + 2.6}" rx="8.6" ry="1.7" fill="${P.ink}"/><path d="M-4.7 ${-H + 2.6}a4.7 4.4 0 0 1 9.4 0z" fill="${P.ink}"/>`;
  if (lvl === 4) g += `<circle cx="0" cy="${hy}" r="9.6" fill="none" stroke="${P.red}" stroke-width="1.6"/>`;
  const rot = red && !sit ? ' rotate(7)' : '';
  return `<g transform="translate(${x.toFixed(1)} ${y.toFixed(1)}) scale(${s})${rot}">${g}</g>`;
}

function room(type, x, y, w, ctx, f, slot, side) {
  const { P } = ctx, b = 56, ink = P.ink;
  const key = f * 10 + slot + (side ? 5 : 0);
  const v = (Math.floor(hash(slot * 3 + side, w) * 3) + f + 30) % 3;
  const wall = P.walls[(v + slot + 1) % 3];
  const lv = k => { const r = hash(key, k + 3); return r < .5 ? 0 : r < .76 ? 1 : r < .92 ? 2 : 3; };
  const T = k => Math.floor(hash(key, k + 11) * 4);
  const R = (a, c, e, d, fill, o = 1, ex = '') => `<rect x="${a}" y="${c}" width="${e}" height="${d}" fill="${fill}" opacity="${o}" ${ex}/>`;
  const ln = (x1, y1, x2, y2, sw = 1, o = .6) => `<path d="M${x1} ${y1}L${x2} ${y2}" stroke="${ink}" stroke-width="${sw}" opacity="${o}" fill="none" stroke-linecap="round"/>`;
  const box = (a, c, e, d, fill, o = 1) => `<rect x="${a}" y="${c}" width="${e}" height="${d}" fill="${fill}" fill-opacity="${o}" stroke="${ink}" stroke-width="1" stroke-opacity=".7"/>`;
  const win = (a, c, e, d, mull = true) => `<rect x="${a}" y="${c}" width="${e}" height="${d}" fill="${ctx.lit ? P.gold : P.paper}" fill-opacity="${ctx.lit ? .75 : 1}" stroke="${ink}" stroke-width="1.5" stroke-opacity=".85"/>` + (mull ? `<path d="M${a + e / 2} ${c}v${d}M${a} ${c + d * .55}h${e}" stroke="${ink}" stroke-width=".8" opacity=".5"/>` : '') + `<path d="M${a + 3} ${c + d - 3}l${e * .3} ${-d * .4}" stroke="${ink}" stroke-width=".7" opacity=".18"/>`;
  const pp = (px, py, k, pose = 'stand', s = 1) => person(px, py, lv(k), T(k), pose, s, P);
  const dot = (cx, cy) => `<circle cx="${cx}" cy="${cy}" r="1.6" fill="${ink}" opacity=".85"/>`;
  const occupied = !['vac', 'bare', 'cons'].includes(type);
  let s = '';
  // base wall wash
  if (type !== 'vac') s += R(0, 0, w, 56, type === 'bare' ? P.w2 : type === 'cons' ? P.paper : wall, type === 'cons' ? .0 : 1);
  if (type === 'lobby' || type === 'stairs') s += R(0, 0, w, 56, 'url(#blocks)', 1);
  if (occupied) {
    s += R(0, 40, w, 16, 'url(#floorwash)');
    s += R(0, 51, w, 5, P.w2, .9);
  }
  if (ctx.lit && occupied) s += R(0, 0, w, 56, P.gold, .2);
  let people = '';
  if (type === 'off') {
    s += R(4, 3, w - 8, 41, 'url(#hatch)', 1);
    s += dot(w / 2, 3.5) + ln(w / 2, 0, w / 2, 3, 1, .5);
    const desk = (dx, dw, k, sitr = true) => {
      let d = box(dx, 43, dw, 13, P.w2) + R(dx - 2, 41, dw + 4, 3, ink, .8);
      d += `<rect x="${dx + dw / 2 - 8}" y="31" width="16" height="10" fill="${ink}" opacity=".88"/><rect x="${dx + dw / 2 - 6}" y="33" width="12" height="6" fill="${ctx.lit ? P.gold : P.paper2}" opacity=".85"/><path d="M${dx + dw / 2} 41v2" stroke="${ink}" stroke-width="2"/>`;
      return d;
    };
    if (v === 0) {
      s += win(10, 7, w - 20, 22);
      s += box(w - 24, 14, 16, 42, P.w3, .45) + ln(w - 24, 26, w - 8, 26) + ln(w - 24, 38, w - 8, 38);
      people += pp(34, 49, 1, 'sit') + pp(88, 49, 2, 'sit') + (hash(key, 5) > .35 ? pp(w - 36 - 2, 56, 3, 'stand') : '');
      s += '<!--P-->' + desk(14, 42) + desk(68, 42);
    } else if (v === 1) {
      s += win(w - 62, 8, 52, 18);
      s += box(w / 2 - 2, 20, 4, 36, P.w3, .5) + box(8, 22, 30, 3, P.w3, .5);
      people += pp(26, 49, 0, 'sit') + pp(w / 2 - 22, 49, 1, 'sit') + pp(w - 26, 49, 2, 'sit');
      s += '<!--P-->' + desk(8, 38) + desk(w / 2 + 6, 42) + `<rect x="${w / 2 - 2}" y="20" width="4" height="22" fill="${ink}" opacity=".3"/>`;
    } else {
      s += box(10, 10, 40, 28, P.paper) + `<path d="M16 18h26M16 24h18M16 30h24" stroke="${ink}" stroke-width="1" opacity=".5" fill="none"/>` + ln(10, 38, 50, 38, 1.4, .8);
      s += win(w - 54, 8, 44, 18);
      people += pp(24, 56, 0, 'stand') + pp(w / 2 + 6, 47, 1, 'sit') + pp(w - 34, 47, 3, 'sit');
      s += '<!--P-->' + R(56, 43, w - 78, 3, ink, .85) + R(w / 2 - 12, 46, 3, 10, ink, .7) + R(w / 2 + 24, 46, 3, 10, ink, .7);
    }
  } else if (type === 'apt') {
    s += R(4, 3, w - 8, 42, 'url(#stipple)', 1);
    const wx = 14;
    s += win(wx, 8, 52, 26) + R(wx - 8, 4, 8, 40, P.w3, .45) + R(wx + 52, 4, 8, 40, P.w3, .45);
    s += ln(wx - 4, 4, wx - 4, 44, .8, .4) + ln(wx + 56, 4, wx + 56, 44, .8, .4);
    if (v === 0) {
      people += pp(110, 47, 1, 'sit') + pp(132, 47, 2, 'sit');
      s += box(88, 26, 66, 16, P.w3, .45) + '<!--P-->' + box(88, 40, 66, 12, P.w2) + box(82, 36, 8, 18, P.w2) + box(152, 36, 8, 18, P.w2);
      s += box(172, 44, 42, 12, P.w2) + `<rect x="177" y="29" width="32" height="15" fill="${ink}" opacity=".88"/><path d="M180 32l10 9" stroke="${P.paper}" stroke-width="1" opacity=".5"/>`;
    } else if (v === 1) {
      s += box(84, 20, 7, 36, P.w3, .7) + box(84, 42, 84, 9, P.w2) + R(88, 40, 20, 4, P.paper, 1, 'rx="2"') + R(120, 43, 44, 3, ink, .35);
      s += ln(190, 16, 190, 54, 1.8, .85) + `<path d="M180 34l10-14 10 14z" fill="${P.paper}" stroke="${ink}" stroke-width="1.1"/>` + box(176, 50, 28, 6, P.w2);
      people += pp(138, 47, 0, 'sit') + pp(w - 12, 56, 2, 'stand');
      s += '<!--P-->';
    } else {
      s += box(124, 12, 88, 14, P.w2) + box(124, 32, 88, 24, P.w2) + ln(124, 32, 212, 32, 2, .85) + R(150, 8, 30, 3, ink, .5);
      s += ln(60, 40, 112, 40, 2, .85) + ln(66, 40, 66, 56, 1.6, .8) + ln(106, 40, 106, 56, 1.6, .8);
      s += R(56, 47, 14, 2, ink, .8) + R(104, 47, 14, 2, ink, .8);
      people += pp(160, 56, 3, 'stand') + pp(86, 47, 1, 'sit', .95);
      s += '<!--P-->';
    }
    s += `<path d="M${w - 26} ${b} v-8 M${w - 26} ${b - 8} q-10 -2 -9 -12 M${w - 26} ${b - 10} q10 -2 9 -12 M${w - 26} ${b - 12} q-3 -8 1 -14" stroke="${ink}" stroke-width="1.4" fill="none" opacity=".7"/>`;
  } else if (type === 'snack') {
    // awning stripes
    for (let k = 0; k < w; k += 12) s += R(k, 0, 6, 11, ink, .72);
    s += `<path d="M0 11` + Array.from({ length: Math.ceil(w / 12) }, (_, k) => `q6 6 12 0`).join('') + `" fill="none" stroke="${ink}" stroke-width="1.2" opacity=".7"/>`;
    s += R(0, 22, w, 8, P.w3, .38);
    s += R(0, 51, w, 5, 'url(#checker)', 1);
    if (v === 0) {
      s += box(100, 14, 66, 14, P.paper) + `<path d="M106 20h40M106 24h26" stroke="${ink}" stroke-width="1.2" opacity=".6"/>`;
      for (const sx of [24, 46, 68]) s += ln(sx, 40, sx, 55, 1.6, .8) + R(sx - 6, 38, 12, 3, ink, .85);
      people += pp(24, 38, 0, 'sit', .95) + pp(68, 38, 1, 'sit', .95) + pp(130, 56, 2, 'stand');
      s += '<!--P-->' + box(94, 36, 86, 20, P.w2) + R(92, 34, 90, 3, ink, .85);
    } else if (v === 1) {
      for (const bx of [10, 108]) s += box(bx, 22, 60, 34, P.w2, .8) + R(bx + 12, 40, 36, 3, ink, .8) + ln(bx + 30, 43, bx + 30, 56, 1.6, .8);
      people += pp(36, 41, 0, 'sit') + pp(52, 41, 2, 'sit') + pp(138, 41, 1, 'sit');
      s += '<!--P-->' + box(6, 46, 20, 10, P.w2) + box(104, 46, 20, 10, P.w2);
      s += R(w - 12, 34, 4, 22, ink, .5);
    } else {
      for (const lx of [28, 78, 128]) s += ln(lx, 11, lx, 24, 1, .7) + `<path d="M${lx - 7} 24h14l-3 -6h-8z" fill="${ink}" opacity=".85"/>`;
      s += box(20, 38, 108, 18, P.w2) + R(18, 36, 112, 3, ink, .85) + `<path d="M24 36q12 -18 26 0M72 36q14 -18 28 0" fill="${P.paper}" fill-opacity=".6" stroke="${ink}" stroke-width="1"/>`;
      for (let k = 0; k < 6; k++) s += `<circle cx="${34 + k * 16}" cy="33" r="2.2" fill="${ink}" opacity=".6"/>`;
      people += pp(w - 50, 56, 1, 'walk') + pp(w - 28, 56, 0, 'stand') + pp(140, 56, 2, 'stand', .95);
      s += '<!--P-->';
    }
  } else if (type === 'sgl' || type === 'dbl' || type === 'pent') {
    s += R(4, 0, 9, 50, P.w3, .42) + ln(7, 0, 7, 50, .8, .35) + ln(10, 0, 10, 50, .8, .35);
    if (type === 'pent') {
      s += win(w - 62, 8, 52, 24);
      s += ln(w / 2 - 10, 0, w / 2 - 10, 10, 1, .7) + `<path d="M${w / 2 - 22} 10h24l-4 7h-16zM${w / 2 - 16} 17h12l-3 5h-6z" fill="${P.paper}" stroke="${ink}" stroke-width="1"/>`;
    }
    const bw = type === 'sgl' ? w - 22 : type === 'dbl' ? 34 : 70;
    const bx = type === 'sgl' ? 16 : 20;
    const bed = (ox, bwid, k, person_) => {
      let t = box(ox, 30, 5, 26, P.w3, .8) + box(ox, 44, bwid, 8, P.w2) + R(ox + 4, 41, 14, 4, P.paper, 1, 'rx="2"') + R(ox + bwid * .45, 45, bwid * .5, 3, ink, .35 + .1 * v);
      return t;
    };
    s += bed(bx, bw, 1);
    if (type === 'dbl') s += bed(bx + bw + 12, bw, 2);
    if (type === 'pent') s += box(bx + bw + 14, 40, 44, 12, P.w2) + box(bx + bw + 14, 34, 8, 8, P.w3, .8);
    if (v === 1 && type !== 'sgl') s += box(w - 22, 38, 14, 18, P.w2) + R(w - 22, 35, 14, 3, ink, .8);
    s += ln(w - 12, 22, w - 12, 55, 1.6, .75) + `<path d="M${w - 18} 26l6-8 6 8z" fill="${P.paper}" stroke="${ink}" stroke-width=".9"/>`;
    if (v === 1) s += box(w - 40, 40, 26, 3, P.w2) + ln(w - 38, 43, w - 38, 55, 1.4, .8) + ln(w - 16, 43, w - 16, 55, 1.4, .8) + box(w - 50, 50, 8, 6, P.w3, .8) + box(w - 34, 30, 14, 10, P.paper);
    if (v === 2) s += `<path d="M${w - 38} 55v-14q0 -8 10 -8h10q6 0 6 8v14z" fill="${P.w3}" fill-opacity=".7" stroke="${ink}" stroke-width="1"/>` + box(w - 36, 10, 18, 14, P.paper) + `<path d="M${w - 33} 21l5-6 4 3 4-5" stroke="${ink}" stroke-width="1" fill="none" opacity=".6"/>`;
    const n = type === 'sgl' ? (hash(key, 1) > .5 ? 1 : 0) : type === 'dbl' ? (hash(key, 2) > .35 ? 1 : 0) : 2;
    if (n >= 1) people += pp(bx + bw * .55, 46, 1, 'sit', .95);
    if (n >= 2) people += pp(w - 38, 56, 2, 'stand');
    s += '<!--P-->';
    // re-cover bottoms of seated people with bed for first bed
    s += box(bx, 44, bw, 8, P.w2) + R(bx + bw * .45, 45, bw * .5, 3, ink, .35);
  } else if (type === 'clean') {
    s += R(0, 0, w, 42, P.w3, .12);
    if (v === 0) {
      for (let k = 0; k < 4; k++) { const mx = 12 + k * 44; s += box(mx, 20, 38, 36, P.w2) + `<circle cx="${mx + 19}" cy="38" r="11" fill="${P.paper}" stroke="${ink}" stroke-width="1.6"/><circle cx="${mx + 19}" cy="38" r="6.5" fill="${ink}" opacity=".35"/><circle cx="${mx + 8}" cy="25" r="1.6" fill="${ink}"/><rect x="${mx + 24}" y="23" width="9" height="3" fill="${ink}" opacity=".6"/>`; }
      people += pp(w - 36, 56, 0, 'stand') + (hash(key, 4) > .3 ? pp(w - 70, 56, 1, 'walk') : '');
    } else if (v === 1) {
      s += ln(10, 14, 150, 14, 2, .85);
      for (let k = 0; k < 9; k++) { const gx = 18 + k * 15, gh = 14 + (k * 7 % 9); s += ln(gx, 14, gx, 17, 1, .8) + `<path d="M${gx - 5} 17h10l${k % 2 ? 3 : -3} ${gh}h${k % 2 ? -16 : 16}z" fill="${k % 3 ? P.paper : P.w3}" fill-opacity=".9" stroke="${ink}" stroke-width=".9"/>`; }
      s += box(160, 38, 60, 18, P.w2) + R(160, 36, 60, 3, ink, .8);
      people += pp(184, 56, 2, 'walk') + pp(60, 56, 0, 'stand');
    } else {
      for (let k = 0; k < 2; k++) { const mx = 14 + k * 44; s += box(mx, 20, 38, 36, P.w2) + `<circle cx="${mx + 19}" cy="38" r="11" fill="${P.paper}" stroke="${ink}" stroke-width="1.6"/>`; }
      s += box(116, 12, 8, 44, P.w3, .5) + box(116, 26, 50, 3, P.w3, .9) + box(116, 40, 50, 3, P.w3, .9) + R(122, 20, 18, 6, P.paper, 1) + R(142, 34, 18, 6, P.paper, 1);
      s += `<path d="M176 40h34l-4 14h-26z" fill="${P.paper}" stroke="${ink}" stroke-width="1.2"/><path d="M180 40q10 -10 24 0" fill="${P.w2}" stroke="${ink}" stroke-width="1"/><circle cx="182" cy="56" r="2.6" fill="${ink}"/><circle cx="204" cy="56" r="2.6" fill="${ink}"/>`;
      people += pp(w - 72, 56, 1, 'stand');
    }
    s += '<!--P-->';
  } else if (type === 'lobby') {
    const left = side === 0;
    s += R(0, 0, w, 6, ink, .15);
    s += R(0, 49, w, 7, P.w2);
    for (let k = 0; k < w; k += 24) s += `<path d="M${k} 49l-6 7" stroke="${ink}" stroke-width=".8" opacity=".4"/>`;
    s += ln(0, 49, w, 49, 1, .5);
    for (const cx of [left ? 150 : 50, left ? 340 : 240]) s += box(cx, 4, 12, 46, P.w3, .55) + R(cx - 3, 2, 18, 4, ink, .75) + R(cx - 3, 48, 18, 4, ink, .75);
    if (left) {
      s += win(60, 8, 80, 38, false) + R(60, 44, 80, 2, ink, .6);
      // revolving door
      s += `<circle cx="34" cy="30" r="18" fill="${ctx.lit ? P.gold : P.paper}" fill-opacity=".85" stroke="${ink}" stroke-width="1.6"/><path d="M16 30h36M34 12v36" stroke="${ink}" stroke-width="1.4" opacity=".8"/><path d="M20 18l28 24M48 18l-28 24" stroke="${ink}" stroke-width=".8" opacity=".35"/>`;
      s += box(190, 34, 110, 22, P.w2) + R(188, 32, 114, 3, ink, .85) + box(210, 6, 70, 13, P.paper) + `<path d="M216 12h58" stroke="${ink}" stroke-width="2.2" opacity=".75"/>` + ln(220, 0, 220, 6, 1) + ln(270, 0, 270, 6, 1);
      s += `<path d="M330 56v-12M330 44q-13-3-12-16M330 44q13-3 12-16M330 42q-4-12 1-22" stroke="${ink}" stroke-width="1.6" fill="none" opacity=".75"/><path d="M322 56h16l-2 -6h-12z" fill="${P.w3}" stroke="${ink}" stroke-width="1"/>`;
      people += pp(100, 56, 0, 'walk') + pp(165, 56, 1, 'stand') + pp(240, 56, 3, 'stand') + pp(312, 56, 0, 'walk', 1) + pp(70, 56, 2, 'walk');
    } else {
      s += win(20, 8, 66, 30, false) + win(100, 8, 66, 30, false);
      s += box(190, 32, 90, 12, P.w2) + box(186, 24, 8, 22, P.w2) + box(276, 24, 8, 22, P.w2) + box(190, 44, 90, 3, P.w3, .6);
      s += box(304, 8, 54, 34, P.paper) + `<path d="M312 16h38M312 23h26M312 30h34" stroke="${ink}" stroke-width="2" opacity=".6"/>`;
      s += `<path d="M6 56v-12M6 44q-13-3-12-16M6 44q13-3 12-16" stroke="${ink}" stroke-width="1.6" fill="none" opacity=".7"/>`;
      people += pp(122, 56, 1, 'walk') + pp(215, 41, 0, 'sit') + pp(250, 41, 2, 'sit') + pp(300, 56, 3, 'stand') + pp(60, 56, 1, 'stand');
    }
    s += '<!--P-->';
  } else if (type === 'vac') {
    s += `<path d="M6 55h${w - 12}" stroke="${ink}" stroke-width="1" opacity=".3" stroke-dasharray="14 5"/>`;
    const sc = w < 80 ? .7 : 1, cx = w / 2;
    if (v === 0) s += `<g transform="translate(${cx} 9) scale(${sc})"><path d="M-14 0v8M14 0v8" stroke="${ink}" stroke-width="1"/><rect x="-28" y="8" width="56" height="19" fill="${P.paper}" stroke="${ink}" stroke-width="1.3"/><text x="0" y="21" text-anchor="middle" font-size="9.5" font-family="Caladea,serif" font-weight="700" letter-spacing=".6" fill="${ink}">FOR RENT</text></g>`;
    else if (v === 1) s += `<g transform="translate(${cx} 56) scale(${sc}) rotate(-4)"><path d="M-16 0l4-16M16 0l-4-16" stroke="${ink}" stroke-width="1.2"/><rect x="-28" y="-36" width="56" height="20" fill="${P.paper}" stroke="${ink}" stroke-width="1.3"/><text x="0" y="-22" text-anchor="middle" font-size="9.5" font-family="Caladea,serif" font-weight="700" letter-spacing=".6" fill="${ink}">FOR RENT</text></g>`;
    else s += `<g transform="translate(${cx} 18) scale(${sc})"><rect x="-26" y="-9" width="52" height="19" fill="${P.paper}" stroke="${ink}" stroke-width="1.3" transform="rotate(-3)"/><text x="0" y="4" text-anchor="middle" font-size="9.5" font-family="Caladea,serif" font-weight="700" letter-spacing=".6" fill="${ink}" transform="rotate(-3)">FOR RENT</text></g>`;
  } else if (type === 'cons') {
    s += R(0, 0, w, 6, 'url(#hazard)', 1) + R(0, 50, w, 6, 'url(#hazard)', 1);
    for (let k = 0; k < 3; k++) { const px = 8 + k * 52; s += ln(px, 6, px, 50, 2, .85) + ln(px + 46, 6, px + 46, 50, 2, .85) + ln(px, 38, px + 46, 38, 2.2, .85) + ln(px, 20, px + 46, 20, 1.6, .7) + ln(px, 38, px + 46, 20, 1.2, .6) + ln(px, 20, px + 46, 38, 1.2, .6); }
    s += box(30, 40, 30, 10, P.ochre, .5) + `<path d="M${w - 40} 56l8-18 8 18z" fill="${P.ochre}" stroke="${ink}" stroke-width="1.2"/>` + ln(w - 80, 6, w - 80, 16, 1) + `<path d="M${w - 86} 16h12l-2 4h-8z" fill="${ink}"/>`;
    if (hash(key, 3) > 0) people += pp(w - 100, 50, 0, 'stand', .9).replace(/rotate\(7\)/, '') ;
    s += '<!--P-->';
  } else if (type === 'bare') {
    s += R(0, 0, w, 6, ink, .35);
    s += taper(0, 14, w, 12, 5, 3, ink, .5) + taper(0, 24, w, 25, 3.5, 2.4, ink, .38);
    for (let k = 0; k < w; k += 64) s += `<rect x="${k + 20}" y="9" width="6" height="21" fill="${ink}" opacity=".6"/>` + (k % 128 === 0 ? `<circle cx="${k + 23}" cy="19" r="7" fill="none" stroke="${ink}" stroke-width="1.6" opacity=".7"/><path d="M${k + 16} 19h14M${k + 23} 12v14" stroke="${ink}" stroke-width="1" opacity=".6"/>` : '');
    for (const cx of [90, 200, 300]) s += R(cx, 0, 8, 56, ink, .2);
    s += box(30 + v * 20, 38, 30, 18, P.w3, .6) + box(64 + v * 20, 44, 24, 12, P.w3, .6) + box(40 + v * 20, 24, 24, 14, P.w3, .6);
    s += ln(w - 70, 0, w - 70, 20, 1) + `<circle cx="${w - 70}" cy="23" r="3" fill="${ink}"/>`;
  } else if (type === 'stairs') {
    let st = '';
    for (let k = 0; k < 6; k++) st += `<path d="M${6 + k * 14} ${b}v${-8 - k * 7}h14v${8 + k * 7}z" fill="${P.w2}" stroke="${ink}" stroke-width="1" stroke-opacity=".7"/>`;
    s += st + ln(6, 4 + 10, 90, 4 + 10 + 0, 0, 0) + ln(6, 44, 90, 6, 1.6, .8) + ln(6, 56, 6, 44, 1.2, .6);
    if (hash(key, 1) > .25) people += pp(50, 56 - 8 - 3 * 7, 0, 'walk', .9);
    s += '<!--P-->';
  }
  s = s.replace('<!--P-->', people);
  if (!s.includes(people) && people) s += people;
  // outline: dry line edges with open corners (30% of edges)
  const open = k => hash(key, 40 + k) < .3 ? 6 : 1;
  const e = (x1, y1, x2, y2) => `<path d="M${x1} ${y1}L${x2} ${y2}" stroke="${ink}" stroke-width="1" opacity=".6" fill="none" stroke-linecap="round"/>`;
  s += e(open(0), .5, w - open(1), .5) + e(w - .5, open(1), w - .5, 56 - open(2)) + e(w - open(2), 55.5, open(3), 55.5) + e(.5, 56 - open(3), .5, open(0));
  return s;
}

function personAt(x, y, lvl, t, pose, s, P) { return person(x, y, lvl, t, pose, s, P); }

function worldInk(o = {}) {
  const night = !!o.night, P = night ? NIGHT : DAY;
  const { W = 1422, H = 800, tx = 295, gy = 730, ev = {}, fire = true, queue = true, lifts = true, sel = null } = o;
  const ctx = { P, lit: night };
  const fy = f => gy - 56 - 64 * f;
  const ink = P.ink;
  let s = `<svg xmlns="http://www.w3.org/2000/svg" width="${o.pxW || W}" height="${o.pxH || H}" viewBox="0 0 ${W} ${H}" class="world">`;
  s += `<defs>
  <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${P.paper}"/><stop offset=".55" stop-color="${P.paper}"/><stop offset="1" stop-color="${night ? '#303134' : '#E4E0D5'}"/></linearGradient>
  <linearGradient id="mist" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${P.paper}" stop-opacity="0"/><stop offset="1" stop-color="${P.paper}" stop-opacity=".92"/></linearGradient>
  <linearGradient id="mist2" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${P.paper}" stop-opacity="0"/><stop offset=".5" stop-color="${P.paper}" stop-opacity=".7"/><stop offset="1" stop-color="${P.paper}" stop-opacity="0"/></linearGradient>
  <linearGradient id="floorwash" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${P.w3}" stop-opacity="0"/><stop offset="1" stop-color="${P.w3}" stop-opacity=".38"/></linearGradient>
  <linearGradient id="earth" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${P.w2}" stop-opacity=".85"/><stop offset="1" stop-color="${P.w2}" stop-opacity=".25"/></linearGradient>
  <linearGradient id="emh" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#000"/><stop offset=".22" stop-color="#fff"/><stop offset=".78" stop-color="#fff"/><stop offset="1" stop-color="#000"/></linearGradient>
  <mask id="earthmask"><rect width="${W}" height="${H}" fill="url(#emh)"/></mask>
  <pattern id="hatch" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><path d="M0 0v6" stroke="${ink}" stroke-width="1" opacity=".2"/></pattern>
  <pattern id="stipple" width="8" height="8" patternUnits="userSpaceOnUse"><circle cx="2" cy="2" r="1" fill="${ink}" opacity=".3"/><circle cx="6" cy="6" r="1" fill="${ink}" opacity=".3"/></pattern>
  <pattern id="checker" width="12" height="10" patternUnits="userSpaceOnUse"><rect width="6" height="5" fill="${ink}" opacity=".5"/><rect x="6" y="5" width="6" height="5" fill="${ink}" opacity=".5"/><rect x="6" width="6" height="5" fill="${P.paper}"/><rect y="5" width="6" height="5" fill="${P.paper}"/></pattern>
  <pattern id="blocks" width="28" height="14" patternUnits="userSpaceOnUse"><path d="M0 .5h28M14 .5v14M0 7.5v0" stroke="${ink}" stroke-width=".7" opacity=".16" fill="none"/><path d="M0 7.5h28" stroke="${ink}" stroke-width=".5" opacity=".1"/></pattern>
  <pattern id="hazard" width="12" height="12" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><rect width="6" height="12" fill="${P.ochre}"/><rect x="6" width="6" height="12" fill="${ink}" opacity=".75"/></pattern>
  <filter id="inkedge" x="-3%" y="-3%" width="106%" height="106%"><feGaussianBlur stdDeviation=".4" result="b"/><feTurbulence type="turbulence" baseFrequency=".05" numOctaves="3" seed="8" result="t"/><feDisplacementMap in="b" in2="t" scale="3" xChannelSelector="R" yChannelSelector="G"/></filter>
  <filter id="wash" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency=".012 .03" numOctaves="3" seed="4" result="n"/><feColorMatrix in="n" type="matrix" values="0 0 0 0 .22 0 0 0 0 .21 0 0 0 0 .18 0 0 0 .55 -.12" result="m"/><feComposite in="m" in2="SourceGraphic" operator="in" result="mm"/><feMerge><feMergeNode in="SourceGraphic"/><feMergeNode in="mm"/></feMerge></filter>
  <filter id="washsoft" x="-5%" y="-5%" width="110%" height="110%"><feGaussianBlur stdDeviation=".8" result="b"/><feTurbulence type="fractalNoise" baseFrequency=".012 .03" numOctaves="3" seed="9" result="n"/><feColorMatrix in="n" type="matrix" values="0 0 0 0 .22 0 0 0 0 .21 0 0 0 0 .18 0 0 0 .5 -.1" result="m"/><feComposite in="m" in2="b" operator="in" result="mm"/><feMerge><feMergeNode in="b"/><feMergeNode in="mm"/></feMerge></filter>
  <filter id="dry" x="-5%" y="-20%" width="110%" height="140%"><feTurbulence type="fractalNoise" baseFrequency=".05 .9" numOctaves="2" seed="2" result="n"/><feColorMatrix in="n" type="matrix" values="0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 6 -1.8" result="a"/><feComposite in="SourceGraphic" in2="a" operator="in" result="c"/><feGaussianBlur in="c" stdDeviation=".3" result="cb"/><feTurbulence type="turbulence" baseFrequency=".04" numOctaves="2" seed="5" result="t"/><feDisplacementMap in="cb" in2="t" scale="3"/></filter>
  <filter id="cloudblur" x="-20%" y="-50%" width="140%" height="200%"><feGaussianBlur stdDeviation="7"/></filter>
  <filter id="paper" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency=".6 .08" numOctaves="3" seed="6"/><feColorMatrix values="0 0 0 0 .3 0 0 0 0 .28 0 0 0 0 .22 0 0 0 .8 -.28"/></filter>
  <clipPath id="vp"><rect width="${W}" height="${H}"/></clipPath></defs><g clip-path="url(#vp)">`;
  // paper sky
  s += `<rect width="${W}" height="${H}" fill="url(#sky)"/>`;
  // wash clouds / mist streaks
  s += `<g filter="url(#cloudblur)" fill="${P.w2}" opacity="${night ? .25 : .5}"><ellipse cx="190" cy="150" rx="150" ry="9"/><ellipse cx="${W - 260}" cy="230" rx="190" ry="10"/><ellipse cx="560" cy="70" rx="120" ry="7"/><ellipse cx="${W - 120}" cy="80" rx="100" ry="6"/></g>`;
  // sun / moon
  const sx = o.sunX ?? W - 170, sy = o.sunY ?? 120;
  s += night ? `<circle cx="${sx}" cy="${sy}" r="40" fill="${P.sun}" opacity=".9"/>` : `<circle cx="${sx}" cy="${sy}" r="40" fill="none" stroke="${ink}" stroke-width="1.5" opacity=".7" filter="url(#inkedge)"/><circle cx="${sx}" cy="${sy}" r="39" fill="${P.sun}" opacity=".5"/>`;
  // birds
  for (const [bx, by] of [[250, 210], [284, 196], [220, 228]]) s += `<path d="M${bx - 7} ${by}q4 -5 7 0q3 -5 7 0" stroke="${ink}" stroke-width="1.3" fill="none" opacity=".55" stroke-linecap="round"/>`;
  // mountain-tower skyline, 2 layers
  const layer = (seed0, minH, maxH, col, op) => {
    let x = -30, t = '', k = 0;
    while (x < W + 30) {
      const hh = hash(seed0, k) , w = 38 + hash(k, seed0) * 60, h = minH + hh * (maxH - minH), kind = Math.floor(hash(seed0 + 5, k) * 4);
      if (kind === 0) t += `<path d="M${x} ${gy}V${gy - h + 10}Q${x + w / 2} ${gy - h - 12} ${x + w} ${gy - h + 10}V${gy}z" fill="${col}"/>`;
      else if (kind === 1) t += `<path d="M${x} ${gy}V${gy - h}h${w}V${gy}z" fill="${col}"/><path d="M${x - 5} ${gy - h}Q${x + w * .2} ${gy - h - 2} ${x + w / 2} ${gy - h - 18}Q${x + w * .8} ${gy - h - 2} ${x + w + 5} ${gy - h}z" fill="${col}"/>`;
      else if (kind === 2) t += `<path d="M${x - 20} ${gy}Q${x + w * .3} ${gy - h * .8} ${x + w * .55} ${gy - h * .9}Q${x + w} ${gy - h * .7} ${x + w + 30} ${gy}z" fill="${col}"/>`;
      else t += `<path d="M${x} ${gy}V${gy - h * .8}h${w * .6}V${gy - h}h${w * .4}V${gy}z" fill="${col}"/><rect x="${x + w * .6 + 3}" y="${gy - h - 14}" width="${w * .12}" height="14" fill="${col}"/>`;
      x += w * .7 + 4; k++;
    }
    return `<g fill="${col}" opacity="${op}" filter="url(#washsoft)">${t}</g>`;
  };
  s += layer(3, 190, 400, P.w2, .9) + `<rect y="${gy - 400}" width="${W}" height="400" fill="url(#mist)" opacity=".6"/>` + layer(11, 90, 230, P.w3, .42);
  // near layer sparse dots
  for (let k = 0; k < 26; k++) s += `<circle cx="${hash(k, 2) * W}" cy="${gy - 20 - hash(k, 9) * 110}" r="1" fill="${ink}" opacity=".3"/>`;
  s += `<rect y="${gy - 210}" width="${W}" height="190" fill="url(#mist2)" opacity=".9"/><rect y="${gy - 380}" width="${W}" height="380" fill="url(#mist)" opacity=".6"/>`;
  // earth and ground brush
  s += `<g mask="url(#earthmask)"><rect y="${gy}" width="${W}" height="${H - gy}" fill="url(#earth)"/></g>`;
  for (let k = 0; k < 9; k++) s += `<path d="M${hash(k, 5) * W} ${gy + 14 + hash(k, 8) * 70}q40 -6 90 0" stroke="${ink}" stroke-width="1.4" opacity=".14" fill="none" filter="url(#dry)"/>`;
  s += `<g filter="url(#dry)">` + taper(-10, gy + 2, W * .5, gy - 1, 13, 7, ink, .55) + taper(W * .5, gy - 1, W + 10, gy + 3, 7, 12, ink, .55) + `</g>`;
  s += taper(0, gy - 7, W, gy - 8, 6, 2, P.w3, .45);
  // pines
  const pine = (px, sc) => {
    const base = gy; let g = `<g transform="translate(${px} ${base}) scale(${sc})" filter="url(#dry)">`;
    g += `<path d="M0 0C-3 -22 3 -44 -1 -70" stroke="${ink}" stroke-width="3.2" fill="none" opacity=".85" stroke-linecap="round"/>`;
    for (const [dy, hw] of [[-30, 26], [-48, 21], [-66, 14]]) g += taper(-hw, dy + 5, hw, dy - 2, 2.5, 6, ink, .8) + taper(-hw * .6, dy - 4, hw * .7, dy - 8, 3, 5, ink, .7);
    return g + `</g>`;
  };
  for (const [px, sc] of [[tx - 150, 1.15], [tx - 80, .8], [tx + 920, .9], [tx + 1000, 1.2]]) s += pine(px, sc);
  // ---- tower
  s += `<g filter="url(#inkedge)">`;
  const lx = tx + 24 * M, rx = tx + 28 * M, roomRects = {};
  const ry = fy(9) - 8;
  let body = '';
  for (let f = 9; f >= -1; f--) {
    const y = fy(f), [left, right] = FL[f];
    let x = tx;
    let fg = '';
    left.forEach(([t, w], i) => { fg += `<g transform="translate(${x} ${y})">` + room(t, 0, 0, w * M, ctx, f, i, 0) + `</g>`; roomRects[`${f}-L${i}`] = [x, y, w * M, 56, t]; x += w * M; });
    x = rx;
    right.forEach(([t, w], i) => { fg += `<g transform="translate(${x} ${y})">` + room(t, 0, 0, w * M, ctx, f, i, 1) + `</g>`; roomRects[`${f}-R${i}`] = [x, y, w * M, 56, t]; x += w * M; });
    // partitions: tapered dry lines
    let px = tx; for (const [, w] of left) { px += w * M; fg += taper(px, y + 1, px, y + 55, 2.6, 1.3, ink, .6); }
    px = rx; for (const [, w] of right) { px += w * M; fg += taper(px, y + 1, px, y + 55, 2.6, 1.3, ink, .6); }
    // lift shaft
    fg += `<rect x="${lx}" y="${y}" width="64" height="56" fill="${P.w3}" opacity=".6"/><path d="M${lx + 10} ${y}v56M${lx + 54} ${y}v56" stroke="${ink}" stroke-width=".8" opacity=".35"/>`;
    fg += `<rect x="${lx + 12}" y="${y + 12}" width="19" height="44" fill="${P.paper}" stroke="${ink}" stroke-width="1.2" opacity=".85"/><rect x="${lx + 33}" y="${y + 12}" width="19" height="44" fill="${P.paper}" stroke="${ink}" stroke-width="1.2" opacity=".85"/><circle cx="${lx + 32}" cy="${y + 7}" r="2" fill="${ink}"/>`;
    // slab (brush: heavy at left)
    fg += taper(tx - 10, y + 60, tx + 842, y + 60, 8.5, 6.5, ink, .93);
    fg += `<path d="M${tx - 10} ${y + 56.5}H${tx + 842}" stroke="${ink}" stroke-width=".8" opacity=".5"/>`;
    body += fg;
  }
  s += body;
  // outer walls: tapered brush verticals
  s += taper(tx - 4, fy(9) - 8, tx - 4, gy + 72, 9, 5, ink, .94) + taper(tx + 836, fy(9) - 8, tx + 836, gy + 72, 9, 5.5, ink, .94);
  // roof: curved eave + top slab
  s += `<path d="M${tx - 44} ${ry - 16}Q${tx - 14} ${ry + 3} ${tx + 20} ${ry + 3}H${tx + 812}Q${tx + 846} ${ry + 3} ${tx + 876} ${ry - 16}Q${tx + 846} ${ry - 7} ${tx + 812} ${ry - 7}H${tx + 20}Q${tx - 14} ${ry - 7} ${tx - 44} ${ry - 16}z" fill="${ink}" opacity=".95"/>`;
  s += `<rect x="${tx - 8}" y="${ry - 8}" width="848" height="10" fill="${ink}" opacity=".95"/>`;
  // rooftop: plant room, sign, mast
  s += `<g transform="translate(${tx + 690} ${ry - 8})"><rect x="0" y="-34" width="60" height="34" fill="${P.w2}" stroke="${ink}" stroke-width="1.5"/><path d="M8 -30v26M18 -30v26M28 -30v26M38 -30v26M48 -30v26" stroke="${ink}" stroke-width="1" opacity=".4"/><rect x="70" y="-22" width="40" height="22" fill="${P.paper}" stroke="${ink}" stroke-width="1.3"/><circle cx="90" cy="-11" r="8" fill="none" stroke="${ink}" stroke-width="1.8"/><path d="M90 -11l5 -4" stroke="${ink}" stroke-width="1.4"/></g>`;
  s += `<g transform="translate(${tx + 790} ${ry - 8})"><path d="M0 0V-62" stroke="${ink}" stroke-width="2.6" stroke-linecap="round"/><path d="M-11 -20h22M-7 -36h14M-4 -50h8" stroke="${ink}" stroke-width="1.8"/></g>`;
  s += `<g transform="translate(${tx + 36} ${ry - 8})"><rect x="0" y="-30" width="172" height="30" fill="${P.paper}" stroke="${ink}" stroke-width="2"/><rect x="4" y="-26" width="164" height="22" fill="none" stroke="${ink}" stroke-width=".8" opacity=".6"/><text x="86" y="-9" text-anchor="middle" font-family="Caladea,'Liberation Serif',serif" font-weight="700" font-size="17" letter-spacing="3.5" fill="${ink}">MARLOW COURT</text><path d="M20 0v-30M152 0v-30" stroke="${ink}" stroke-width="1" opacity=".0"/></g>`;
  // lifts: cables and cars
  if (lifts) {
    const car = (f, n, lvs, up) => {
      const y = fy(f) + 8; let t = `<rect x="${lx + 6}" y="${y}" width="52" height="48" fill="${P.paper}" stroke="${ink}" stroke-width="1.8"/><path d="M${lx + 6} ${y + 4}h52" stroke="${ink}" stroke-width="1" opacity=".4"/>`;
      for (let k = 0; k < n; k++) t += person(lx + 15 + k * 14, y + 47, lvs[k % lvs.length], k % 4, 'stand', .88, P);
      t += `<path d="M${lx + 32} ${y - 3}l${up ? -5 : -5} ${up ? 5 : -5}h10z" fill="${ink}" opacity="0"/>`;
      return t;
    };
    s += `<path d="M${lx + 20} ${ry}V${fy(5) + 8}M${lx + 44} ${ry}V${fy(1) + 8}" stroke="${ink}" stroke-width="1.2" opacity=".85"/>`;
    s += car(5, 2, [1, 2]) + car(1, 3, [0, 1, 1]);
    s += `<path d="M${lx + 32} ${fy(5) + 2}l-5 -5h10z" fill="${ink}"/>`;
  }
  s += `</g>`; // tower filter group
  // queue at floor 8
  if (queue) {
    const y = fy(8) + 56;
    ;[3, 4, 3, 2, 3].forEach((l, k) => s += person(lx - 14 - k * 19, y - 2, l, (k + 1) % 4, k === 4 ? 'walk' : 'stand', 1, P));
    s += `<g transform="translate(${lx - 126} ${y - 62})"><rect x="0" y="0" width="64" height="22" fill="${P.paper}" stroke="${ink}" stroke-width="1.4"/><g transform="translate(6 3)">${[1, 2, 3, 4, 4].map((h, k) => `<rect x="${k * 4}" y="${15 - h * 3.2}" width="3" height="${h * 3.2}" fill="${P.red}"/>`).join('')}</g><text x="30" y="16" font-family="Caladea,serif" font-size="12.5" font-weight="700" fill="${ink}">38 s</text></g>`;
  }
  // badges
  const badge = (x, y, k) => {
    const col = { g: P.pine, w: P.ochre, r: P.red }[k];
    const sh = { g: `<circle cx="7" cy="7" r="7" fill="${col}"/><path d="M3.5 7.2l2.4 2.4 4.6-5" fill="none" stroke="${P.paper}" stroke-width="1.8"/>`, w: `<path d="M7 0l7 7-7 7-7-7z" fill="${col}"/><path d="M7 3.6v4M7 9.2v1.4" stroke="${ink}" stroke-width="1.8"/>`, r: `<path d="M7 0l7.5 13H-.5z" fill="${col}"/><path d="M7 4.6v4.4M7 10.6v1" stroke="#fff" stroke-width="1.8"/>` }[k];
    return `<g transform="translate(${x} ${y}) scale(1.15)" stroke="${ink}" stroke-width=".8">${sh}</g>`;
  };
  for (const [k, v] of Object.entries(ev)) { const r = roomRects[k]; if (r) s += badge(r[0] + 6, r[1] + 5, v); }
  // fire in 4-L0
  if (fire) {
    const r = roomRects['4-L0'];
    s += `<g filter="url(#washsoft)"><ellipse cx="${r[0] + 150}" cy="${r[1] + 12}" rx="56" ry="15" fill="${ink}" opacity=".35"/><ellipse cx="${r[0] + 176}" cy="${r[1] - 4}" rx="30" ry="10" fill="${ink}" opacity=".2"/></g>`;
    for (const [dx, sc] of [[96, 1.3], [128, 1.9], [162, 1.2], [184, .9]]) s += `<g transform="translate(${r[0] + dx} ${r[1] + 54}) scale(${sc})"><path d="M0 0c-9 0-12-8-8-16 2-5 4-8 3-14 6 4 12 10 11 18 2-2 3-4 3-7 4 7 3 19-9 19z" fill="${P.red}" opacity=".92" stroke="${ink}" stroke-width=".9"/><path d="M0 0c-4 0-6-4-4-8 3 2 4-3 4-7 4 4 6 10 3 13-1 1-2 2-3 2z" fill="${P.paper}" opacity=".8"/></g>`;
    s += `<rect x="${r[0] + 2}" y="${r[1] + 2}" width="${r[2] - 4}" height="52" fill="none" stroke="${P.red}" stroke-width="3" stroke-dasharray="9 5"/>` + badge(r[0] + r[2] - 24, r[1] + 6, 'r');
  }
  if (sel) { const r = roomRects[sel]; s += `<rect x="${r[0] - 1}" y="${r[1] - 1}" width="${r[2] + 2}" height="58" fill="none" stroke="${P.red}" stroke-width="3.5"/>`; }
  // paper fibre overlay
  s += `<rect width="${W}" height="${H}" filter="url(#paper)" opacity=".3"/>`;
  if (night) s += `<rect width="${W}" height="${H}" fill="${P.paper}" opacity="0"/>`;
  s += `</g></svg>`;
  return { svg: s, roomRects, fy, lx, tx, gy, W, H };
}
module.exports = { worldInk, person, DAY, NIGHT };
