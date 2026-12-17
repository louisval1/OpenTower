// Midcentury-print world (world-art-direction.md section 0 + 3). Standalone: does not touch world.js.
// Authoring scale 16 px/m. Viewport-space backdrop, tower drawn in a scaled group (hero zoom).
const { FL, M } = require('./world');
const K = '#232A33', T = '#2B7A78', MU = '#E0A82E', R = '#D9482F', O = '#7D8F3F', SK = '#8FB8C9', P = '#F1E8D4';
const DEEP = '#18585F'; // sky x teal overprint, precomputed
const hash = (a, b) => ((a * 73 + b * 151 + 17) * 2654435761 >>> 0) % 1000 / 1000;
const FONT = "font-family=\"'Liberation Sans','Inter',sans-serif\" font-weight=\"800\"";

// ---- misregistered shape helpers: fill layer offset (+1.5,+1), outline layer true ----
const sh = (tag, geo, fill, o = {}) => (fill && fill !== 'none' ? `<${tag} ${geo} fill="${fill}" transform="translate(1.5 1)"/>` : '') +
  `<${tag} ${geo} fill="none" stroke="${K}" stroke-width="${o.lw ?? 2}" stroke-linejoin="miter"${o.extra || ''}/>`;
const RC = (x, y, w, h, f, o) => sh('rect', `x="${x}" y="${y}" width="${w}" height="${h}"`, f, o);
const CI = (x, y, r, f, o) => sh('circle', `cx="${x}" cy="${y}" r="${r}"`, f, o);
const PA = (d, f, o) => sh('path', `d="${d}"`, f, o);
const fr = (x, y, w, h, f, extra = '') => `<rect x="${x}" y="${y}" width="${w}" height="${h}" fill="${f}" ${extra}/>`; // flat field, no outline
const ML = 'style="mix-blend-mode:multiply"';

const defs = () => `<defs>
<pattern id="ht-s" width="5" height="5" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><circle cx="2.5" cy="2.5" r="1" fill="${K}"/></pattern>
<pattern id="ht-d" width="5" height="5" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><circle cx="2.5" cy="2.5" r="1.8" fill="${K}"/></pattern>
<pattern id="ht-sT" width="5" height="5" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><circle cx="2.5" cy="2.5" r="1" fill="${T}"/></pattern>
<pattern id="ht-dT" width="5" height="5" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><circle cx="2.5" cy="2.5" r="1.8" fill="${T}"/></pattern>
<pattern id="ht-dP" width="5" height="5" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><circle cx="2.5" cy="2.5" r="1.5" fill="${P}"/></pattern>
<pattern id="hat-T" width="8" height="8" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><rect width="1.6" height="8" fill="${T}"/></pattern>
<pattern id="hat-O" width="8" height="8" patternUnits="userSpaceOnUse" patternTransform="rotate(-45)"><rect width="1.6" height="8" fill="${O}"/></pattern>
<pattern id="dot-R" width="10" height="10" patternUnits="userSpaceOnUse"><circle cx="5" cy="5" r="1.7" fill="${R}"/></pattern>
<pattern id="dot-T" width="10" height="10" patternUnits="userSpaceOnUse"><circle cx="5" cy="5" r="1.7" fill="${T}"/></pattern>
<pattern id="str-O" width="14" height="14" patternUnits="userSpaceOnUse"><rect width="4" height="14" fill="${O}"/></pattern>
<pattern id="str-T" width="14" height="14" patternUnits="userSpaceOnUse"><rect width="4" height="14" fill="${T}"/></pattern>
<pattern id="haz" width="18" height="18" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><rect width="18" height="18" fill="${MU}"/><rect width="9" height="18" fill="${K}"/></pattern>
<pattern id="chk" width="12" height="12" patternUnits="userSpaceOnUse"><rect width="12" height="12" fill="${P}"/><rect width="6" height="6" fill="${K}"/><rect x="6" y="6" width="6" height="6" fill="${K}"/></pattern>
<pattern id="chkT" width="12" height="12" patternUnits="userSpaceOnUse"><rect width="12" height="12" fill="${T}"/><rect width="6" height="6" fill="${P}"/><rect x="6" y="6" width="6" height="6" fill="${P}"/></pattern>
<pattern id="winP" width="10" height="13" patternUnits="userSpaceOnUse"><rect x="2" y="3" width="5" height="6" fill="${P}"/></pattern>
<pattern id="winM" width="10" height="13" patternUnits="userSpaceOnUse"><rect x="2" y="3" width="5" height="6" fill="${SK}"/></pattern>
</defs>`;

// ---- people: geometric. head = circle (1/4 height), body trapezoid/rect/triangle, legs 2 rects, no arms ----
const INKS = [R, T, MU, O, K];
function person(x, fy, o = {}) {
  const { pose = 'stand', shape = 'suit', lvl = 0, col = R, s = 1 } = o;
  const f = lvl >= 3 ? R : col;
  const dy = pose === 'sit' ? 7 : 0;
  const body = { coat: 'M-6.5 -9 L-5 -27 L5 -27 L6.5 -9 Z', suit: 'M-5.5 -9 L-5.5 -26 L5.5 -26 L5.5 -9 Z', dress: 'M0 -27 L8 -8 L-8 -8 Z', kid: 'M-5.5 -9 L-5.5 -26 L5.5 -26 L5.5 -9 Z' }[shape];
  const tilt = lvl >= 3 ? ` rotate(8 0 -10)` : '';
  let g = `<g transform="translate(${x} ${fy}) scale(${s})">`;
  if (pose === 'stand') g += `<rect x="-4.2" y="-9" width="3.2" height="9" fill="${K}"/><rect x="1" y="-9" width="3.2" height="9" fill="${K}"/>`;
  else if (pose === 'walk') g += `<path d="M-1 -9 L-5.5 0 M1 -9 L5.5 0" stroke="${K}" stroke-width="3.2" fill="none"/>`;
  g += `<g transform="translate(0 ${dy})${tilt}">`;
  g += PA(body, f, { lw: 2 });
  if (lvl >= 3) g += `<path d="${body}" fill="url(#ht-d)"/>`;
  g += CI(0, -31.5, 5, f, { lw: 2 });
  if (lvl >= 4) g += `<circle cx="0" cy="-31.5" r="9.5" fill="none" stroke="${R}" stroke-width="2.4"/><circle cx="0" cy="-31.5" r="13" fill="none" stroke="url(#ht-d)" stroke-width="4"/>`;
  return g + '</g></g>';
}
// equal-gap rhythm of n people across [x0,x1]; avoid wall ink in colour pick
function crowd(x0, x1, fy, n, seed, wallInk, poses = ['stand'], lvls = null) {
  let s = '';
  const pal = INKS.filter(c => c !== wallInk);
  const shapes = ['coat', 'suit', 'dress', 'kid'];
  for (let i = 0; i < n; i++) {
    const h = hash(seed, i * 7 + 3), h2 = hash(i + 5, seed * 3);
    const shape = shapes[(h * 4 | 0)];
    const lvl = lvls ? lvls[i % lvls.length] : (h2 > .93 ? 3 : 0);
    s += person(x0 + (x1 - x0) * (i + .5) / n, fy, { pose: poses[i % poses.length], shape, lvl, col: pal[(h * 997 | 0) % pal.length], s: shape === 'kid' ? .75 : 1 });
  }
  return s;
}

// ---- small motifs ----
const atom = (cx, cy) => `<circle cx="${cx}" cy="${cy}" r="3.2" fill="${R}" stroke="${K}" stroke-width="1.6"/>` +
  [[-7, 5], [7, 5], [0, -7]].map(([dx, dy]) => `<path d="M${cx} ${cy}L${cx + dx} ${cy + dy}" stroke="${K}" stroke-width="1.4"/><circle cx="${cx + dx}" cy="${cy + dy}" r="1.9" fill="${K}"/>`).join('');
const cone = (cx, y0, y1, hw) => `<path d="M${cx - 5} ${y0} L${cx + 5} ${y0} L${cx + hw} ${y1} L${cx - hw} ${y1} Z" fill="${MU}" ${ML}/>`;
const star = (cx, cy, r1, r2, n, f) => { let d = ''; for (let i = 0; i < n * 2; i++) { const a = Math.PI * i / n, r = i % 2 ? r2 : r1; d += (i ? 'L' : 'M') + (cx + Math.cos(a) * r).toFixed(1) + ' ' + (cy + Math.sin(a) * r).toFixed(1); } return PA(d + 'Z', f, { lw: 1.6 }); };
const lolly = (x, gy, r, c, h = 30) => `<rect x="${x - 2.5}" y="${gy - h}" width="5" height="${h}" fill="${K}"/><circle cx="${x + 1.5}" cy="${gy - h - r + 5 + 1}" r="${r}" fill="${c}" /><circle cx="${x}" cy="${gy - h - r + 5}" r="${r}" fill="none" stroke="${K}" stroke-width="2"/>`;
const pine = (x, gy, c, h = 56) => `<rect x="${x - 2.5}" y="${gy - 10}" width="5" height="10" fill="${K}"/>` + PA(`M${x - 17} ${gy - 8} L${x} ${gy - h} L${x + 17} ${gy - 8} Z`, c) + PA(`M${x - 13} ${gy - 28} L${x} ${gy - h - 14} L${x + 13} ${gy - 28} Z`, c);
const plant = (x, b) => RC(x - 6, b - 14, 12, 14, R) + `<circle cx="${x + 1.5}" cy="${b - 25}" r="12" fill="${O}"/><circle cx="${x}" cy="${b - 26}" r="12" fill="none" stroke="${K}" stroke-width="2"/><path d="M${x} ${b - 14}V${b - 28}M${x} ${b - 20}L${x - 6} ${b - 26}M${x} ${b - 22}L${x + 6} ${b - 30}" stroke="${K}" stroke-width="1.4"/>`;
const boomer = (x, y, w, f) => PA(`M${x} ${y} Q${x + w * .3} ${y - 7} ${x + w * .6} ${y} Q${x + w * .85} ${y + 5} ${x + w} ${y - 2} L${x + w} ${y + 3} Q${x + w * .8} ${y + 9} ${x + w * .55} ${y + 5} Q${x + w * .3} ${y + 1} ${x} ${y + 5} Z`, f, { lw: 1.8 });
const win = (x, y, w, h, v = 0, dark = false) => RC(x, y, w, h, dark ? 'url(#ht-d)' : SK) + (dark ? '' : `<path d="M${x + 4} ${y + h - 3}L${x + 12} ${y + 3}M${x + 10} ${y + h - 3}L${x + 18} ${y + 3}" stroke="${P}" stroke-width="2"/>`) + (v ? `<path d="M${x + w / 2} ${y}v${h}" stroke="${K}" stroke-width="2"/>` : '');
const desk = (x, b, w) => RC(x, b - 20, w, 4, MU) + RC(x + 3, b - 16, 4, 10, T, { lw: 1.6 }) + RC(x + w - 7, b - 16, 4, 10, T, { lw: 1.6 });
const monitor = (x, b) => RC(x, b - 31, 13, 11, K, { lw: 1.6 }) + fr(x + 2, b - 29, 9, 7, MU) + fr(x + 5, b - 20, 3, 3, K);
const chair = (x, b) => RC(x - 6, b - 14, 12, 3, R, { lw: 1.6 }) + `<rect x="${x - 1}" y="${b - 11}" width="2.4" height="5" fill="${K}"/>`;
const floorStrip = (x, w, b, kind) => {
  const fill = { off: T, apt: MU, snack: 'url(#chk)', hotel: R, clean: K, lobby: 'url(#chk)', pale: P }[kind] || P;
  return `<rect x="${x}" y="${b - 6}" width="${w}" height="6" fill="${fill}"/>` + (kind === 'clean' ? `<rect x="${x}" y="${b - 6}" width="${w}" height="6" fill="url(#ht-dP)"/>` : '') + `<path d="M${x} ${b - 6}H${x + w}" stroke="${K}" stroke-width="2"/>`;
};

function room(type, x, y, w, fi) {
  const b = y + 56, v = Math.floor(hash(fi, x) * 3), mx = x + w / 2;
  let s = '', wallInk = P;
  const wallF = (base, motif) => { s += fr(x, y, w, 56, base) + (motif ? fr(x, y, w, 56, motif) : ''); wallInk = base; };
  const shade = () => { s += `<rect x="${x}" y="${b - 24}" width="${w}" height="18" fill="url(#ht-s)"/>`; };
  if (type === 'off') {
    wallF(P, v === 1 ? 'url(#hat-O)' : 'url(#hat-T)'); shade();
    if (v === 1) s += win(x + 12, y + 8, w - 24, 20, 1); else s += win(x + 12, y + 8, w / 2 - 20, 20) + win(x + w / 2 + 8, y + 8, w / 2 - 20, 20);
    s += floorStrip(x, w, b, 'off');
    s += cone(mx, y + 13, b - 6, 34) + atom(mx, y + 9);
    if (v === 0) { // desk row + monitors
      s += chair(x + 36, b - 6) + chair(x + 100, b - 6) + crowd(x + 24, x + 112, b - 6, 2, fi, wallInk, ['sit']);
      s += desk(x + 12, b - 6, 50) + desk(x + 76, b - 6, 50) + monitor(x + 22, b - 6) + monitor(x + 86, b - 6);
      s += `<circle cx="${x + 54}" cy="${b - 28}" r="3" fill="${MU}" stroke="${K}" stroke-width="1.5"/>`;
    } else if (v === 1) { // open plan with partition
      s += RC(mx - 3, b - 40, 6, 34, T) + `<rect x="${mx - 3}" y="${b - 40}" width="6" height="34" fill="url(#ht-sP)"/>`.replace('ht-sP', 'ht-dP');
      s += chair(x + 36, b - 6) + chair(x + w - 36, b - 6) + crowd(x + 30, x + w - 30, b - 6, 3, fi + 1, wallInk, ['sit', 'stand', 'sit']);
      s += desk(x + 8, b - 6, 46) + monitor(x + 18, b - 6) + desk(x + w - 54, b - 6, 46) + monitor(x + w - 40, b - 6);
    } else { // meeting table + whiteboard
      s += RC(x + w - 56, y + 10, 44, 24, P) + `<path d="M${x + w - 50} ${y + 26} l8 -8 l6 6 l8 -10 l10 8" stroke="${R}" stroke-width="2" fill="none"/>`;
      s += crowd(x + 24, x + w - 24, b - 6, 3, fi + 2, wallInk, ['stand', 'sit', 'stand']);
      s += boomer(x + 26, b - 20, w - 52, MU) + RC(mx - 3, b - 15, 6, 9, K, { lw: 1.4 });
    }
  } else if (type === 'apt') {
    wallF(P, v === 1 ? 'url(#dot-T)' : 'url(#dot-R)'); shade();
    s += win(x + 12, y + 8, 40, 24, 1) + `<rect x="${x + 7}" y="${y + 6}" width="7" height="30" fill="${R}"/><rect x="${x + 50}" y="${y + 6}" width="7" height="30" fill="${R}"/><path d="M${x + 7} ${y + 6}h7v30h-7zM${x + 50} ${y + 6}h7v30h-7z" fill="none" stroke="${K}" stroke-width="1.6"/>`;
    s += floorStrip(x, w, b, 'apt');
    if (v === 0) {
      s += cone(x + 140, y + 14, b - 6, 36) + `<path d="M${x + 140} ${y} v14" stroke="${K}" stroke-width="1.6"/>` + PA(`M${x + 130} ${y + 22}a10 10 0 0 1 20 0z`, MU, { lw: 1.6 });
      s += crowd(x + 78, x + 112, b - 6, 1, fi, wallInk, ['sit']) + crowd(x + 150, x + 190, b - 6, 1, fi + 4, wallInk, ['stand']);
      s += RC(x + 70, b - 24, 56, 18, T) + RC(x + 64, b - 28, 10, 22, T) + RC(x + 122, b - 28, 10, 22, T) + RC(x + 76, b - 30, 44, 8, MU);
      s += RC(x + 160, b - 22, 32, 4, K) + RC(x + 165, b - 18, 22, 3, K, { lw: 1.4 }) + RC(x + 158, b - 40, 36, 20, K) + fr(x + 161, b - 37, 30, 14, SK);
    } else if (v === 1) {
      s += RC(x + 70, b - 18, 90, 12, T) + RC(x + 70, b - 36, 7, 30, MU) + RC(x + 80, b - 26, 22, 8, P) + RC(x + 150, b - 10, 5, 4, K, { lw: 1 });
      s += crowd(x + 176, x + 206, b - 6, 1, fi + 3, wallInk, ['stand']);
      s += `<path d="M${x + 60} ${b - 6}v-30" stroke="${K}" stroke-width="2"/>` + PA(`M${x + 51} ${b - 36}a9 9 0 0 1 18 0z`, MU, { lw: 1.6 }) + cone(x + 60, b - 36, b - 6, 22);
    } else {
      s += RC(x + 66, b - 26, 70, 20, O) + RC(x + 66, b - 30, 70, 5, P) + RC(x + 78, b - 40, 14, 10, T, { lw: 1.6 }) + CI(x + 116, b - 35, 5, MU, { lw: 1.6 });
      s += boomer(x + 148, b - 18, 40, R) + RC(x + 166, b - 16, 4, 10, K, { lw: 1.2 });
      s += crowd(x + 150, x + 196, b - 6, 2, fi + 6, wallInk, ['stand', 'sit']);
      s += `<path d="M${x + 168} ${y} v10" stroke="${K}" stroke-width="1.6"/>` + PA(`M${x + 160} ${y + 18}a8 8 0 0 1 16 0z`, MU, { lw: 1.6 });
    }
  } else if (type === 'snack') {
    wallF(MU, null);
    s += fr(x, y + 4, w, 9, v === 1 ? O : R) + `<rect x="${x}" y="${y + 4}" width="${w}" height="9" fill="url(#ht-s)" opacity="0"/>`;
    for (let k = 0; k < w; k += 16) s += `<path d="M${x + k} ${y + 13}h16a8 8 0 0 1 -16 0z" fill="${k % 32 ? P : R}" stroke="${K}" stroke-width="1.6"/>`;
    shade();
    s += floorStrip(x, w, b, 'snack');
    s += RC(x + 10, y + 26, 42, 13, K, { lw: 1.6 }) + `<path d="M${x + 15} ${y + 33}h32" stroke="${MU}" stroke-width="3"/>` + star(x + 62, y + 32, 7, 3, 8, R);
    for (let k = 0; k < 3; k++) { const px = x + 80 + k * 38; s += `<path d="M${px} ${y + 12}v${12 + (k % 2) * 5}" stroke="${K}" stroke-width="1.6"/>` + PA(`M${px - 9} ${y + 24 + (k % 2) * 5}a9 9 0 0 1 18 0z`, P, { lw: 1.8 }) + cone(px, y + 28 + (k % 2) * 5, b - 6, 20); }
    if (v === 0) { // counter + stools
      s += crowd(x + 22, x + w - 22, b - 6, 4, fi, wallInk, ['sit', 'stand', 'sit', 'stand']);
      s += RC(x + 10, b - 24, w - 20, 18, R) + RC(x + 10, b - 27, w - 20, 4, P);
      for (let k = 0; k < 4; k++) s += `<rect x="${x + 30 + k * 40}" y="${b - 14}" width="2.4" height="8" fill="${K}"/>` + RC(x + 24 + k * 40, b - 17, 14, 3.5, T, { lw: 1.4 });
    } else if (v === 1) { // booths
      for (const bx of [x + 10, x + w - 82]) { s += RC(bx, b - 40, 72, 34, T) + `<rect x="${bx}" y="${b - 40}" width="72" height="34" fill="url(#ht-dP)" opacity=".5"/>` + RC(bx + 26, b - 20, 20, 3, P, { lw: 1.4 }) + `<rect x="${bx + 35}" y="${b - 17}" width="2.4" height="11" fill="${K}"/>`; }
      s += crowd(x + 28, x + w - 28, b - 6, 4, fi + 2, wallInk, ['sit', 'sit', 'sit', 'sit']);
      s += RC(x + 10, b - 22, 72, 16, T) + RC(x + w - 82, b - 22, 72, 16, T);
    } else { // buffet
      s += crowd(x + 24, x + w - 24, b - 6, 4, fi + 5, wallInk, ['stand', 'walk', 'stand', 'stand']);
      s += RC(x + 40, b - 22, w - 80, 16, P) + RC(x + 40, b - 26, w - 80, 4, R);
      for (let k = 0; k < 5; k++) s += CI(x + 54 + k * ((w - 110) / 4), b - 30, 4.5, [R, O, T, R, O][k], { lw: 1.6 });
    }
  } else if (type === 'sgl' || type === 'dbl' || type === 'pent') {
    wallF(P, v === 1 ? 'url(#str-T)' : 'url(#str-O)'); shade();
    if (type !== 'sgl') s += win(x + 8, y + 8, type === 'pent' ? 54 : 28, 22, type === 'pent') + `<rect x="${x + 5}" y="${y + 6}" width="5" height="26" fill="${R}" stroke="${K}" stroke-width="1.4"/>`;
    s += floorStrip(x, w, b, 'hotel');
    const bed = (bx, bw, hb) => RC(bx, b - 16, bw, 10, hb ? T : R) + RC(bx - 2, b - 30, 6, 24, MU) + RC(bx + 6, b - 22, 14, 6, P, { lw: 1.6 });
    if (type === 'sgl') { s += bed(x + 8, 40, v % 2); s += `<path d="M${x + w - 12} ${y + 14}v-8" stroke="${K}" stroke-width="1.6"/>` + PA(`M${x + w - 19} ${y + 24}a7 7 0 0 1 14 0z`, MU, { lw: 1.6 }) + cone(x + w - 12, y + 25, b - 6, 14); if (v === 2) s += crowd(x + 30, x + 50, b - 6, 1, fi, wallInk, ['stand']); }
    if (type === 'dbl') { s += bed(x + 8, 34, 0) + bed(x + 50, 34, 1) + RC(x + 44, b - 14, 4, 8, K, { lw: 1.2 }) + `<path d="M${x + 46} ${y + 14}v8" stroke="${K}"/>` + PA(`M${x + 39} ${y + 23}a7 7 0 0 1 14 0z`, MU, { lw: 1.6 }) + cone(x + 46, y + 24, b - 6, 14); if (v) s += crowd(x + 72, x + 88, b - 6, 1, fi, wallInk, ['stand']); }
    if (type === 'pent') {
      s += bed(x + 74, 66, v % 2) + RC(x + 8, b - 20, 58, 14, MU) + RC(x + 4, b - 26, 8, 20, MU) + RC(x + 62, b - 26, 8, 20, MU);
      s += `<path d="M${x + 36} ${y}v8" stroke="${K}" stroke-width="1.6"/><path d="M${x + 36} ${y + 10}m-16 6l8-8h16l8 8z" fill="${MU}" stroke="${K}" stroke-width="1.8"/>` + [-14, -5, 5, 14].map(d => `<path d="M${x + 36 + d} ${y + 16}v6" stroke="${K}" stroke-width="1.4"/><circle cx="${x + 36 + d}" cy="${y + 24}" r="2" fill="${R}"/>`).join('') + cone(x + 36, y + 17, b - 6, 36);
      s += crowd(x + 28, x + 130, b - 6, 2, fi + 9, wallInk, ['sit', 'stand']);
    }
  } else if (type === 'clean') {
    wallF(SK, null); shade();
    s += floorStrip(x, w, b, 'clean');
    s += `<path d="M${x + 150} ${y + 12}H${x + w - 8}" stroke="${K}" stroke-width="2.4"/>`;
    for (let k = 0; k < 5; k++) { const gx = x + 156 + k * 12; s += `<path d="M${gx} ${y + 12}l-1 ${8 + (k % 3) * 5}" stroke="${K}" stroke-width="1.4"/>` + PA(`M${gx - 5} ${y + 20 + (k % 3) * 5}h10l2 14h-14z`, [R, P, MU, T, R][k], { lw: 1.6 }); }
    for (let k = 0; k < 3; k++) { const mx0 = x + 10 + k * 40; s += RC(mx0, b - 36, 34, 30, k === 1 ? MU : P) + CI(mx0 + 17, b - 20, 10, SK, { lw: 2 }) + `<path d="M${mx0 + 8} ${b - 20}a9 9 0 0 1 18 0" stroke="${P}" stroke-width="2.5" fill="none"/>` + fr(mx0 + 4, b - 33, 8, 3, R) + `<rect x="${mx0 + 4}" y="${b - 36}" width="30" height="8" fill="url(#ht-s)" opacity="0"/>`; }
    s += RC(x + 140, b - 22, 24, 15, T) + CI(x + 146, b - 5, 3, K, { lw: 1.4 }) + CI(x + 158, b - 5, 3, K, { lw: 1.4 }) + `<path d="M${x + 164} ${b - 22}l8 -14" stroke="${K}" stroke-width="2"/>`;
    s += crowd(x + 130, x + w - 40, b - 6, 1, fi, wallInk, ['stand']) + crowd(x + 180, x + w - 12, b - 6, 1, fi + 4, wallInk, ['walk']);
    s += cone(x + 40, y + 6, b - 36, 28).replace(MU, MU);
  } else if (type === 'lobby') {
    wallF(T, null);
    for (let k = 0; k < w; k += 64) s += RC(x + k + 28, y, 10, 50, P, { lw: 1.8 });
    s += `<rect x="${x}" y="${b - 24}" width="${w}" height="18" fill="url(#ht-dT)" opacity="0"/>`;
    s += `<rect x="${x}" y="${b - 30}" width="${w}" height="24" fill="url(#ht-s)"/>`;
    s += floorStrip(x, w, b, 'lobby').replace('height="6"', 'height="6"');
    const L = x < 400;
    if (L) {
      s += RC(x + 12, y + 10, 100, 38, SK) + `<path d="M${x + 62} ${y + 10}v38M${x + 12} ${y + 29}h100" stroke="${K}" stroke-width="2"/>`;
      s += RC(x + 146, y + 8, 84, 18, K) + star(x + 164, y + 17, 9, 4, 10, MU) + `<path d="M${x + 180} ${y + 14}h40M${x + 180} ${y + 20}h28" stroke="${P}" stroke-width="2.4"/>`;
      s += RC(x + 140, b - 26, 96, 20, MU) + RC(x + 140, b - 29, 96, 4, P);
      s += plant(x + 262, b - 6) + cone(x + 60, y + 4, b - 6, 40);
      s += RC(x + 296, b - 52, 62, 46, P) + CI(x + 327, b - 29, 17, SK, { lw: 2 }) + `<path d="M${x + 327} ${b - 46}v34M${x + 310} ${b - 29}h34" stroke="${K}" stroke-width="2.4"/>`;
      s += crowd(x + 26, x + 280, b - 6, 5, fi + 11, wallInk, ['walk', 'stand', 'walk', 'stand', 'walk']);
    } else {
      s += RC(x + 14, y + 10, 70, 30, SK) + RC(x + 98, y + 10, 70, 30, SK);
      s += RC(x + 196, y + 8, 110, 38, K) + `<path d="M${x + 208} ${y + 18}h60M${x + 208} ${y + 26}h82M${x + 208} ${y + 34}h46" stroke="${MU}" stroke-width="2.6"/>`;
      s += RC(x + 130, b - 20, 60, 14, R) + RC(x + 126, b - 28, 8, 22, R) + RC(x + 186, b - 28, 8, 22, R) + RC(x + 134, b - 30, 52, 8, MU);
      s += plant(x + 346, b - 6) + plant(x + 18, b - 6);
      s += cone(x + 160, y + 4, b - 6, 40);
      s += crowd(x + 40, x + 330, b - 6, 5, fi + 13, wallInk, ['stand', 'sit', 'walk', 'stand', 'walk']);
    }
    for (let k = 0; k < 3; k++) s += `<path d="M${x + 60 + k * 120} ${y}v6" stroke="${K}" stroke-width="1.6"/>` + atom(x + 60 + k * 120, y + 10);
  } else if (type === 'vac') {
    wallF(P, null); shade();
    s += floorStrip(x, w, b, 'pale');
    s += win(x + 8, y + 24, Math.min(w - 16, 40), 18, 0, true);
    s += `<path d="M${mx - 18} ${y}v10M${mx + 18} ${y}v10" stroke="${K}" stroke-width="1.6"/>` + RC(mx - 30, y + 9, 60, 18, K) + `<text x="${mx}" y="${y + 21.5}" text-anchor="middle" font-size="8.5" ${FONT} fill="${P}" letter-spacing=".6">FOR RENT</text>`;
  } else if (type === 'cons') {
    wallF(P, null); shade();
    s += `<rect x="${x}" y="${y}" width="${w}" height="6" fill="url(#haz)"/><rect x="${x}" y="${b - 6}" width="${w}" height="6" fill="url(#haz)"/><path d="M${x} ${y + 6}H${x + w}M${x} ${b - 6}H${x + w}" stroke="${K}" stroke-width="2"/>`;
    for (let k = 0; k < 3; k++) { const px = x + 14 + k * 56; s += `<path d="M${px} ${y + 6}V${b - 6}M${px + 40} ${y + 6}V${b - 6}M${px} ${y + 22}L${px + 40} ${y + 38}M${px + 40} ${y + 22}L${px} ${y + 38}" stroke="${K}" stroke-width="2.2"/>` + RC(px - 4, y + 34, 48, 5, MU, { lw: 1.6 }); }
    s += RC(x + w - 50, b - 22, 36, 16, MU) + `<path d="M${x + w - 44} ${b - 22}l30 -16" stroke="${K}" stroke-width="2.4"/>` + CI(x + w - 70, y + 14, 5, MU) + cone(x + w - 70, y + 17, b - 6, 18);
    s += person(x + 150, b - 6, { pose: 'stand', shape: 'suit', col: MU, s: 1 });
  } else if (type === 'bare') {
    s += fr(x, y, w, 56, K) + `<rect x="${x}" y="${y}" width="${w}" height="56" fill="url(#ht-dP)" opacity=".55"/>`;
    for (let k = 0; k < w; k += 96) s += `<rect x="${x + k}" y="${y}" width="7" height="56" fill="${K}"/>`;
    s += RC(x, y + 8, w, 6, T) + RC(x, y + 20, w, 4, R);
    s += RC(x + 30, b - 20, 28, 20, MU) + `<path d="M${x + 30} ${b - 20}l28 20M${x + 58} ${b - 20}l-28 20" stroke="${K}" stroke-width="1.6"/>` + RC(x + 62, b - 14, 22, 14, MU) + RC(x + 40, b - 36, 22, 16, MU);
    s += `<path d="M${mx + 100} ${y + 24}v12" stroke="${P}" stroke-width="1.6"/>` + CI(mx + 100, y + 40, 5, MU, { lw: 1.6 }) + cone(mx + 100, y + 44, b - 3, 30);
    s += `<rect x="${x}" y="${b - 6}" width="${w}" height="6" fill="${K}"/>`;
  } else if (type === 'stairs') {
    wallF(P, null); shade();
    s += floorStrip(x, w, b, 'pale');
    let d = `M${x + 6} ${b - 6}`;
    for (let k = 0; k < 6; k++) d += `V${b - 6 - (k + 1) * 7}H${x + 6 + (k + 1) * 14}`;
    d += `V${b - 6}Z`;
    s += PA(d, T) + `<path d="M${x + 6} ${b - 52}L${x + 90} ${b - 52 - 0}" stroke="none"/><path d="M${x + 6} ${b - 38}L${x + 90} ${b - 82}" stroke="${K}" stroke-width="2" opacity="0"/>`;
    s += `<path d="M${x + 12} ${b - 14}L${x + 90} ${b - 56}" stroke="${K}" stroke-width="2.4"/>` + person(x + 52, b - 6 - 21, { pose: 'walk', shape: 'coat', col: R });
  }
  return s;
}

function badge(x, y, k) {
  const sh_ = { g: `<circle cx="7" cy="7" r="8" fill="${O}" stroke="${K}" stroke-width="2"/><path d="M3.5 7.2l2.4 2.4 4.6-5" fill="none" stroke="${P}" stroke-width="2"/>`,
    w: `<path d="M7 -1l8.5 8-8.5 8-8.5-8z" fill="${MU}" stroke="${K}" stroke-width="2"/><path d="M7 3.4v4.4M7 9.6v1.4" stroke="${K}" stroke-width="2"/>`,
    r: `<path d="M7 -1l9 16H-2z" fill="${R}" stroke="${K}" stroke-width="2"/><path d="M7 5v4.6M7 11v1" stroke="${P}" stroke-width="2"/>` }[k];
  return `<g transform="translate(${x} ${y})">${sh_}</g>`;
}

function world_print(o = {}) {
  const { W = 1920, H = 1024, Z = 1.1, topPad = 92, tx = 168, gy = 800, ev = {}, fire = true, queue = true, sel = null, lifts = true } = o;
  const fy = f => gy - 56 - 64 * f;
  const ry = fy(9) - 8;
  const oy = topPad - Z * (ry - 6 - 74), ox = W / 2 - Z * (tx + 416);
  const SY = a => oy + Z * a;      // authoring y -> screen y
  const gyS = SY(gy);
  let s = `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}" class="world">${defs()}`;
  // ---- sky: flat stepped bands ----
  s += fr(0, 0, W, H, SK) + fr(0, gyS - 250, W, 250, P) + fr(0, gyS - 300, W, 50, '#C7D3CC', ''); // middle step = sky/paper stepped band, via flat inks below
  s = s.replace(fr(0, gyS - 300, W, 50, '#C7D3CC', ''), `<rect y="${gyS - 300}" width="${W}" height="50" fill="${P}"/><rect y="${gyS - 300}" width="${W}" height="50" fill="url(#ht-sP)"/>`.replace('ht-sP', 'ht-s'));
  // sun: starburst + disc + 2 offset arcs
  const sx = W - 250, sy = 150;
  s += star(sx, sy, 78, 56, 14, MU).replace(/stroke-width="1\.6"/, 'stroke-width="0"') + CI(sx, sy, 40, R, { lw: 2.4 }) + `<path d="M${sx - 52} ${sy + 10}a52 52 0 0 0 40 38" fill="none" stroke="${K}" stroke-width="2.4"/><path d="M${sx - 62} ${sy + 14}a62 62 0 0 0 48 46" fill="none" stroke="${K}" stroke-width="2.4"/>`;
  // clouds: 3 circles + flat bottom, 2 variants
  const cloud = (cx, cy, k, vv) => `<g transform="translate(${cx} ${cy}) scale(${k})"><path d="${vv ? 'M-50 0a16 16 0 0 1 10-22a22 22 0 0 1 40-6a18 18 0 0 1 36 8a12 12 0 0 1 4 20z' : 'M-44 0a14 14 0 0 1 14-18a24 24 0 0 1 44-2a16 16 0 0 1 24 20z'}" fill="${P}" stroke="${K}" stroke-width="2"/></g>`;
  s += cloud(210, 120, 1.2, 0) + cloud(640, 80, .9, 1) + cloud(1340, 190, 1.0, 0) + cloud(1020, 60, .7, 1);
  // ---- city: stepped geometric blocks, far teal / near deep teal (sky x teal overprint) ----
  let sd = 11; const rnd = () => (sd = (sd * 16807) % 2147483647) / 2147483647;
  const city = (col, minH, maxH, wmin, wspan) => {
    let x = -30, t = '';
    while (x < W) {
      const w = wmin + rnd() * wspan, h = minH + rnd() * (maxH - minH), top = gyS - h, kind = rnd();
      t += `<rect x="${x}" y="${top}" width="${w}" height="${h + 4}" fill="${col}"/>`;
      if (kind < .22) t += `<rect x="${x + w * .12}" y="${top - 18}" width="${w * .76}" height="20" fill="${col}"/><rect x="${x + w * .3}" y="${top - 34}" width="${w * .4}" height="18" fill="${col}"/>`;
      else if (kind < .4) t += `<path d="M${x + w * .38} ${top} L${x + w / 2} ${top - 44} L${x + w * .62} ${top} Z" fill="${col}"/>`;
      else if (kind < .55) t += `<path d="M${x + w * .1} ${top} a${w * .4} ${w * .4} 0 0 1 ${w * .8} 0z" fill="${col}"/>`;
      t += `<rect x="${x + 4}" y="${top + 6}" width="${w - 8}" height="${h - 6}" fill="url(#winP)" opacity=".9"/>`;
      t += `<rect x="${x}" y="${top}" width="${w}" height="${h * .3}" fill="url(#ht-dP)" opacity=".7"/>`;
      x += w + 2 + rnd() * 6;
    }
    return t;
  };
  s += city(T, 120, 300, 54, 56) + city(DEEP, 60, 170, 50, 50);
  // ---- ground + basement soil ----
  s += fr(0, gyS - 2, W, H - gyS + 2, P) + `<rect y="${gyS + 6}" width="${W}" height="${H - gyS}" fill="url(#ht-s)"/>`;
  s += `<rect y="${gyS - 8}" width="${W}" height="14" fill="${O}"/><rect y="${gyS + 2}" width="${W}" height="5" fill="${K}"/>`;
  const txS = ox + Z * tx;
  s += [[-.28, 0], [-.18, 1], [1.2, 0], [1.38, 2]].map(([f, t]) => t === 2 ? pine(txS + f * 832 * Z, gyS - 4, T) : t ? pine(txS + f * 832 * Z, gyS - 4, O, 62) : lolly(txS + f * 832 * Z, gyS - 4, 22, O, 34)).join('');
  s += pine(60, gyS - 4, T, 70) + lolly(150, gyS - 4, 20, O, 30) + lolly(W - 140, gyS - 4, 24, T, 36) + pine(W - 60, gyS - 4, O, 70);
  // car (one, small, tomato) and lamp post
  s += `<g transform="translate(${txS + 1.07 * 832 * Z} ${gyS - 6})">${RC(0, -18, 64, 14, R)}${PA('M12 -18 L20 -32 H44 L52 -18Z', SK, { lw: 2 })}${CI(14, -3, 6, K, { lw: 1 })}${CI(50, -3, 6, K, { lw: 1 })}</g>`;
  s += `<g transform="translate(${txS - 0.1 * 832 * Z - 60} ${gyS - 4})"><rect x="-2.5" y="-90" width="5" height="90" fill="${K}"/><path d="M0 -90h26" stroke="${K}" stroke-width="4"/>${CI(26, -84, 6, MU, { lw: 2 })}</g>`;

  // ---- tower (scaled group) ----
  s += `<g transform="translate(${ox} ${oy}) scale(${Z})">`;
  const lx = tx + 24 * M, rx = tx + 28 * M;
  const roomRects = {};
  for (let f = 9; f >= -1; f--) {
    const y = fy(f), [left, right] = FL[f];
    let x = tx;
    left.forEach(([t, w], i) => { s += room(t, x, y, w * M, f * 10 + i); roomRects[`${f}-L${i}`] = [x, y, w * M, 56, t]; x += w * M; });
    x = rx;
    right.forEach(([t, w], i) => { s += room(t, x, y, w * M, f * 10 + 5 + i); roomRects[`${f}-R${i}`] = [x, y, w * M, 56, t]; x += w * M; });
    for (const [side, list] of [[tx, left], [rx, right]]) { let px = side; list.forEach(([, w], i) => { px += w * M; if (i < list.length - 1) s += `<rect x="${px - 1.5}" y="${y}" width="3" height="56" fill="${K}"/>`; }); }
    // lift shaft
    s += `<rect x="${lx}" y="${y}" width="64" height="56" fill="${K}"/><rect x="${lx}" y="${y}" width="64" height="56" fill="url(#ht-dP)" opacity=".18"/>`;
    s += RC(lx + 10, y + 12, 44, 44, P, { lw: 1.8 }) + `<rect x="${lx + 31}" y="${y + 12}" width="2" height="44" fill="${K}"/>` + `<rect x="${lx + 24}" y="${y + 3}" width="16" height="5" fill="${MU}"/>`;
    s += `<rect x="${tx - 8}" y="${y + 56}" width="848" height="8" fill="${K}"/>`;
  }
  s += `<rect x="${tx - 8}" y="${ry}" width="8" height="${gy - ry + 64}" fill="${K}"/><rect x="${tx + 832}" y="${ry}" width="8" height="${gy - ry + 64}" fill="${K}"/>`;
  s += RC(tx - 12, ry - 6, 856, 14, K) + `<rect x="${tx - 12}" y="${ry - 6}" width="856" height="14" fill="${K}"/>`;
  // rooftop: sign, water tank, vent, short antenna
  s += `<g transform="translate(${tx + 30} ${ry - 6})">${RC(0, -30, 200, 30, T, { lw: 2.4 })}<text x="100" y="-10" text-anchor="middle" font-size="13.5" ${FONT} letter-spacing="2.2" fill="${P}">MARLOW COURT</text>${star(14, -15, 6, 2.6, 8, MU)}${star(186, -15, 6, 2.6, 8, MU)}</g>`;
  s += `<g transform="translate(${tx + 560} ${ry - 6})">${RC(0, -30, 56, 30, MU)}<path d="M10 -30v30M22 -30v30M34 -30v30M46 -30v30" stroke="${K}" stroke-width="1.4"/>${RC(70, -50, 38, 12, R)}${RC(76, -38, 4, 38, K, { lw: 1 })}${RC(98, -38, 4, 38, K, { lw: 1 })}${PA('M64 -50 L89 -66 L114 -50z', T)}${CI(140, -14, 14, P)}<path d="M140 -28v28M126 -14h28" stroke="${K}" stroke-width="2"/></g>`;
  s += `<g transform="translate(${tx + 790} ${ry - 6})"><path d="M0 0V-74" stroke="${K}" stroke-width="3"/><path d="M-12 -24h24M-8 -42h16M-5 -58h10" stroke="${K}" stroke-width="2"/>${CI(0, -78, 5, R, { lw: 2 })}</g>`;
  // lifts
  if (lifts) {
    const car = (f, n, lv) => { const y = fy(f) + 8; let t = RC(lx + 6, y, 52, 48, P, { lw: 2 }) + `<path d="M${lx + 32} ${y + 4}V${y + 48}" stroke="${K}" stroke-width="2"/>`;
      for (let k = 0; k < n; k++) t += person(lx + 17 + k * 15, y + 46, { pose: 'stand', shape: ['coat', 'suit', 'dress'][k % 3], lvl: lv[k % lv.length], col: [T, R, MU][k % 3], s: .8 });
      return t; };
    s += `<path d="M${lx + 20} ${ry}V${fy(5) + 8}M${lx + 44} ${ry}V${fy(1) + 8}" stroke="${K}" stroke-width="2"/>`;
    s += car(5, 2, [1, 2]) + car(1, 3, [0, 1, 1]);
    s += `<path d="M${lx + 27} ${fy(5) + 2}l5 -6 5 6z" fill="${R}" stroke="${K}" stroke-width="1.6"/>`;
  }
  // queue
  if (queue) {
    const yb = fy(8) + 56 - 6;
    s += [3, 4, 3, 2, 3].map((l, k) => person(lx - 12 - k * 19, yb, { pose: 'stand', shape: ['suit', 'coat', 'dress', 'suit', 'coat'][k], lvl: l, col: [T, MU, O, T, K][k] })).join('');
    s += `<g transform="translate(${lx - 14 - 5 * 19 - 52} ${yb - 54})">${RC(0, 0, 50, 18, MU, { lw: 2 })}<text x="25" y="13" text-anchor="middle" font-size="11" ${FONT} fill="${K}">38 s</text></g>`;
  }
  for (const [k, vv] of Object.entries(ev)) { const r = roomRects[k]; if (r) s += badge(r[0] + 8, r[1] + 8, vv); }
  if (fire) {
    const r = roomRects['4-L0'];
    s += `<rect x="${r[0] + 3}" y="${r[1] + 3}" width="${r[2] - 6}" height="48" fill="${R}" ${ML} opacity=".35"/>`;
    for (const [dx, sc] of [[110, 1.4], [140, 1.9], [172, 1.2], [194, .9]]) s += `<g transform="translate(${r[0] + dx} ${r[1] + 50}) scale(${sc})">${PA('M0 0C-10 0-13-9-8-17C-6-22-4-26-5-31C2-26 11-18 10-8C13-11 13-14 12-18C17-9 14 0 0 0Z', R, { lw: 1.6 })}${PA('M0 0C-5 0-6-4-4-8C-1-6 1-9 0-15C5-10 7-4 3 0Z', MU, { lw: 1.2 })}</g>`;
    s += `<rect x="${r[0] + 2}" y="${r[1] + 2}" width="${r[2] - 4}" height="52" fill="none" stroke="${R}" stroke-width="3.5" stroke-dasharray="10 5"/>` + badge(r[0] + r[2] - 24, r[1] + 8, 'r');
  }
  if (sel) { const r = roomRects[sel]; s += `<rect x="${r[0] - 2}" y="${r[1] - 2}" width="${r[2] + 4}" height="60" fill="none" stroke="${K}" stroke-width="7"/><rect x="${r[0] - 2}" y="${r[1] - 2}" width="${r[2] + 4}" height="60" fill="none" stroke="${MU}" stroke-width="3.6"/>`; }
  s += `</g></svg>`;
  return { svg: s, roomRects, fyS: f => SY(fy(f)), Z, oy, ox, gyS };
}
module.exports = { world_print };
