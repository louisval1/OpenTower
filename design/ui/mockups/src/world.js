// Interior-cutaway tower illustration (original SVG). 16 px per metre, floor = 64 px (56 interior + 8 slab).
const L='lift';
// Floor plans: [left rooms], [right rooms]; widths in metres (24 + 4 lift + 24 = 52 m).
const FL = {
  9:[[['pent',10],['dbl',6],['sgl',4],['sgl',4]],[['pent',10],['dbl',6],['sgl',4],['sgl',4]]],
  8:[[['sgl',4],['sgl',4],['dbl',6],['dbl',6],['sgl',4]],[['dbl',6],['dbl',6],['sgl',4],['sgl',4],['sgl',4]]],
  7:[[['dbl',6],['dbl',6],['sgl',4],['sgl',4],['sgl',4]],[['clean',14],['vac',10]]],
  6:[[['off',9],['off',9],['vac',6]],[['snack',12],['off',9],['vac',3]]],
  5:[[['apt',14],['cons',10]],[['apt',14],['vac',10]]],
  4:[[['apt',14],['vac',10]],[['apt',14],['vac',10]]],
  3:[[['off',9],['off',9],['stairs',6]],[['off',9],['off',9],['vac',6]]],
  2:[[['off',9],['off',9],['vac',6]],[['off',9],['off',9],['vac',6]]],
  1:[[['snack',12],['vac',6],['stairs',6]],[['off',9],['off',9],['vac',6]]],
  0:[[['lobby',24]],[['lobby',24]]],
 '-1':[[['bare',24]],[['bare',24]]],
};
const M = 16;
let seed = 7; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const hash = (a, b) => ((a * 73 + b * 151 + 17) * 2654435761 >>> 0) % 1000 / 1000;

function person(x, fy, lvl, st, p, s = 1) {
  const c = st[lvl];
  return `<g transform="translate(${x} ${fy}) scale(${s})"><rect x="-3.2" y="-8" width="2.6" height="8" fill="${p.line}"/><rect x="0.6" y="-8" width="2.6" height="8" fill="${p.line}"/><rect x="-4.5" y="-19" width="9" height="12" rx="3" fill="${c}" stroke="${p.line}" stroke-width=".8"/><circle cx="0" cy="-23" r="4.2" fill="${p.skin}" stroke="${p.line}" stroke-width=".8"/>${lvl === 4 ? `<circle cx="0" cy="-23" r="7" fill="none" stroke="${c}" stroke-width="1.2"/>` : ''}</g>`;
}
function badge(x, y, k, p, A) {
  const col = { g: A.good, w: A.warn, r: A.alert }[k];
  const sh = { g: `<circle cx="7" cy="7" r="7" fill="${col}"/><path d="M3.5 7.2l2.4 2.4 4.6-5" fill="none" stroke="#fff" stroke-width="1.8"/>`,
    w: `<path d="M7 0l7 7-7 7-7-7z" fill="${col}"/><path d="M7 3.6v4M7 9.2v1.4" stroke="${A.ink}" stroke-width="1.8"/>`,
    r: `<path d="M7 0l7.5 13H-.5z" fill="${col}"/><path d="M7 4.6v4.4M7 10.6v1" stroke="#fff" stroke-width="1.8"/>` }[k];
  return `<g transform="translate(${x} ${y})" stroke="${p.line}" stroke-width=".7">${sh}</g>`;
}
function room(type, x, y, w, ctx, fi) {
  const { p, st } = ctx, b = y + 56;
  let s = '';
  const rect = (a, c, e, d, f, extra = '') => `<rect x="${a}" y="${c}" width="${e}" height="${d}" fill="${f}" ${extra}/>`;
  const win = (a, c, e, d) => `<rect x="${a}" y="${c}" width="${e}" height="${d}" fill="${ctx.glassFill}" stroke="${p.line}" stroke-width="${p.lw * .8}"/><path d="M${a + e / 2} ${c}v${d}M${a} ${c + d / 2}h${e}" stroke="${p.line}" stroke-width=".7" opacity=".6"/>`;
  const wall = { off:p.wo, apt:p.wa, snack:p.ws, sgl:p.wh, dbl:p.wh, pent:p.wh, clean:p.wc, lobby:p.wl, vac:p.wv, cons:p.wv, bare:p.wb, stairs:p.wl }[type];
  s += rect(x, y, w, 56, wall);
  s += `<rect x="${x}" y="${b - 6}" width="${w}" height="6" fill="${p.line}" opacity=".16"/>`;
  const lit = (cx, cy, r) => ctx.glow ? `<circle cx="${cx}" cy="${cy}" r="${r}" fill="url(#glow)"/>` : '';
  if (type === 'off') {
    s += win(x + 10, y + 6, w - 20, 22);
    const n = 2;
    for (let k = 0; k < n; k++) {
      const dx = x + 10 + k * ((w - 20) / n) + 6;
      s += rect(dx, b - 18, 46, 4, p.f1) + rect(dx + 4, b - 14, 3, 8, p.f1) + rect(dx + 38, b - 14, 3, 8, p.f1);
      s += rect(dx + 8, b - 28, 14, 10, p.line) + rect(dx + 14, b - 20, 2, 3, p.line) + `<rect x="${dx + 10}" y="${b - 26}" width="10" height="6" fill="${p.lit}" opacity=".8"/>`;
      s += rect(dx + 28, b - 14, 10, 3, p.f2) + rect(dx + 31, b - 10, 4, 4, p.f2);
      if (hash(fi, k + x) > .35) s += person(dx + 33, b - 8 + 8 - 8, Math.floor(hash(k, fi + x) * 4), st, p, .95).replace('translate(' + (dx + 33) + ' ' + (b - 8) + ')', `translate(${dx + 33} ${b - 6})`);
    }
    s += lit(x + w / 2, y + 20, 40);
  } else if (type === 'apt') {
    s += win(x + 10, y + 6, 40, 24) + rect(x + 8, y + 5, 6, 26, p.f1) + rect(x + 46, y + 5, 6, 26, p.f1);
    s += rect(x + 64, b - 16, 60, 12, p.f2) + rect(x + 64, b - 26, 18, 10, p.wl) + rect(x + 100, b - 20, 40, 14, p.f3) + `<rect x="${x + 102}" y="${b - 24}" width="16" height="6" rx="2" fill="${p.f3}" stroke="${p.line}" stroke-width=".7"/>`;
    s += rect(x + w - 24, b - 10, 8, 10, p.f1) + `<circle cx="${x + w - 20}" cy="${b - 20}" r="9" fill="${p.leaf}"/>`;
    s += `<circle cx="${x + 140 > x + w - 40 ? x + w - 50 : x + 150}" cy="${y + 12}" r="5" fill="${p.lit}"/>` + lit(x + 70, y + 18, 50);
    s += person(x + 90, b - 4, 1, st, p, .95);
  } else if (type === 'snack') {
    for (let k = 0; k < w; k += 16) s += rect(x + k, y, 16, 9, k % 32 ? p.wl : p.f1);
    s += rect(x, y + 9, w, 3, p.line);
    s += rect(x + 8, b - 22, w - 16, 18, p.f1) + rect(x + 8, b - 24, w - 16, 3, p.wl);
    s += rect(x + 14, y + 16, 38, 12, p.line) + `<path d="M${x + 20} ${y + 22}h26M${x + 20} ${y + 26}h16" stroke="${p.lit}" stroke-width="1.6"/>`;
    for (let k = 0; k < 3; k++) s += `<path d="M${x + 70 + k * 16} ${b - 33}h8l-1 9h-6z" fill="${p.wl}" stroke="${p.line}" stroke-width=".8"/>`;
    for (let k = 0; k < 3; k++) s += `<rect x="${x + 24 + k * 50}" y="${b - 10}" width="3" height="10" fill="${p.line}"/><rect x="${x + 18 + k * 50}" y="${b - 12}" width="15" height="3" fill="${p.f2}"/>`;
    s += person(x + 40, b - 12, 0, st, p, .9) + person(x + 140, b - 12, 1, st, p, .9);
    s += lit(x + w / 2, y + 30, 50);
  } else if (type === 'sgl' || type === 'dbl' || type === 'pent') {
    if (type !== 'sgl') s += win(x + 8, y + 6, type === 'pent' ? 50 : 28, 22);
    const bw = type === 'sgl' ? w - 16 : type === 'dbl' ? 56 : 70;
    s += rect(x + 6, b - 14, bw, 9, p.f2) + rect(x + 6, b - 24, 5, 19, p.f1) + rect(x + 8, b - 20, 14, 6, p.wl);
    if (type !== 'sgl') s += rect(x + 40, b - 20, 14, 6, p.wl);
    s += `<rect x="${x + w - 12}" y="${b - 28}" width="4" height="28" fill="${p.f1}" opacity=".7"/>`;
    s += `<circle cx="${x + w - 26}" cy="${y + 18}" r="4" fill="${p.lit}"/>`;
    if (type === 'pent') s += `<path d="M${x + 110} ${y + 3}v10" stroke="${p.line}"/><path d="M${x + 100} ${y + 14}h20l-4 6h-12z" fill="${p.lit}" stroke="${p.line}" stroke-width=".8"/>` + rect(x + 100, b - 16, 40, 10, p.f3);
    if (type === 'sgl') s += `<rect x="${x + w - 20}" y="${y + 8}" width="8" height="5" fill="${p.wl}" stroke="${p.line}" stroke-width=".6"/>`;
    s += lit(x + w / 2, y + 22, 34);
  } else if (type === 'clean') {
    s += rect(x + 8, y + 10, 70, 3, p.line) + rect(x + 8, y + 28, 70, 3, p.line);
    for (let k = 0; k < 5; k++) s += rect(x + 12 + k * 13, y + 2 + (k % 2) * 0, 9, 8, [p.f2, p.f3, p.f1, p.wl, p.f2][k]) + rect(x + 12 + k * 13, y + 17, 9, 11, [p.wl, p.f1, p.f2, p.f3, p.wl][k]);
    s += rect(x + 110, b - 22, 40, 16, p.f2) + `<circle cx="${x + 118}" cy="${b - 3}" r="3.5" fill="${p.line}"/><circle cx="${x + 142}" cy="${b - 3}" r="3.5" fill="${p.line}"/><path d="M${x + 150} ${b - 22}l14-22" stroke="${p.line}" stroke-width="2"/>`;
    s += person(x + 190, b - 4, 0, st, p, .95) + rect(x + 190 - 14, b - 4 - 18, 2, 18, p.line);
  } else if (type === 'lobby') {
    s += rect(x, b - 4, w, 4, p.wb);
    for (let k = 0; k < w; k += 32) s += rect(x + k, b - 4, 16, 4, p.wl);
    s += rect(x, y, w, 6, p.line, '', '') .replace('/>', ' opacity=".18"/>');
    if (x < ctx.tx + 100) {
      s += win(x + 28, y + 10, 90, 38) + rect(x + 28, y + 48, 90, 4, p.line);
      s += `<path d="M${x + 40} ${y + 48}h66M${x + 73} ${y + 10}v38" stroke="${p.line}" stroke-width=".8"/>`;
      s += rect(x + 140, b - 22, 90, 18, p.f1) + rect(x + 140, b - 24, 90, 3, p.wl) + rect(x + 150, y + 10, 70, 12, p.line) + `<path d="M${x + 156} ${y + 16}h58" stroke="${p.lit}" stroke-width="2.4"/>`;
      s += `<circle cx="${x + 250}" cy="${b - 28}" r="13" fill="${p.leaf}"/>` + rect(x + 245, b - 15, 10, 11, p.f1);
      s += person(x + 190, b - 4, 0, st, p) + person(x + 290, b - 4, 1, st, p) + person(x + 330, b - 4, 2, st, p);
    } else {
      s += win(x + 20, y + 10, 70, 30) + win(x + 110, y + 10, 70, 30);
      s += rect(x + 220, y + 8, 100, 40, p.f2) + `<path d="M${x + 232} ${y + 18}h76M${x + 232} ${y + 26}h52M${x + 232} ${y + 34}h66" stroke="${p.lit}" stroke-width="2"/>`;
      s += rect(x + 330, y + 0, 4, 56, p.wb);
      s += `<circle cx="${x + 360}" cy="${b - 28}" r="13" fill="${p.leaf}"/>` + rect(x + 355, b - 15, 10, 11, p.f1);
      s += person(x + 120, b - 4, 1, st, p) + person(x + 150, b - 4, 0, st, p) + person(x + 270, b - 4, 3, st, p);
    }
    for (let k = 0; k < 4; k++) s += `<path d="M${x + 60 + k * 100} ${y}v8" stroke="${p.line}"/><circle cx="${x + 60 + k * 100}" cy="${y + 11}" r="3.5" fill="${p.lit}"/>`;
  } else if (type === 'vac') {
    s += `<path d="M${x + 6} ${b - 6}h${w - 12}" stroke="${p.line}" opacity=".25"/>`;
    const cx = x + w / 2;
    s += `<g transform="translate(${cx} ${y + 18})"><rect x="-27" y="-8" width="54" height="18" fill="${p.wl}" stroke="${p.line}" stroke-width="${p.lw}"/><text x="0" y="5" text-anchor="middle" font-size="9" font-family="Inter,sans-serif" font-weight="700" fill="${p.line}">FOR RENT</text></g>`;
  } else if (type === 'cons') {
    s += `<defs><pattern id="hz${x}" width="12" height="12" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><rect width="6" height="12" fill="${p.f3}"/></pattern></defs>`;
    s += rect(x, y, w, 5, `url(#hz${x})`) + rect(x, b - 5, w, 5, `url(#hz${x})`);
    for (let k = 0; k < 4; k++) s += `<path d="M${x + 10 + k * 46} ${y + 6}v${44}M${x + 10 + k * 46} ${y + 20}h46M${x + 10 + k * 46} ${y + 38}h46" stroke="${p.line}" stroke-width="2"/>`;
    s += rect(x + 30, b - 16, 30, 10, p.f3) + `<path d="M${x + 90} ${y + 8}l30 8" stroke="${p.line}" stroke-width="2"/>`;
    s += `<rect x="${x + 20}" y="${y + 24}" width="${w - 40}" height="8" rx="2" fill="${p.wl}" stroke="${p.line}"/><rect x="${x + 20}" y="${y + 24}" width="${(w - 40) * .6}" height="8" rx="2" fill="${p.f3}" stroke="${p.line}"/>`;
  } else if (type === 'bare') {
    s += `<path d="M${x} ${y + 8}h${w}M${x} ${y + 14}h${w}" stroke="${p.line}" stroke-width="3" opacity=".25"/>`;
    for (let k = 0; k < w; k += 96) s += rect(x + k, y, 6, 56, p.line).replace('/>', ' opacity=".2"/>');
    s += rect(x + 40, b - 14, 26, 14, p.f1) + rect(x + 70, b - 10, 20, 10, p.f1);
  } else if (type === 'stairs') {
    for (let k = 0; k < 6; k++) s += rect(x + 4 + k * 14, b - 8 - k * 8, 14, 8 + k * 8, p.wb) + `<rect x="${x + 4 + k * 14}" y="${b - 8 - k * 8}" width="14" height="2" fill="${p.line}" opacity=".5"/>`;
    s += `<path d="M${x + 4} ${b - 40}l84 -8" stroke="${p.line}" stroke-width="1.5"/>`;
  }
  return s;
}
function world(skin, o = {}) {
  seed = 7;
  const p = skin.world, st = skin.st;
  const { W = 1200, H = 856, tx = 168, gy = 792, ev = {}, fire = true, queue = true, sel = null, nb = null, lifts = true, dusk = false } = o;
  const ctx = { p, st, tx, glow: p.fx === 'diorama', glassFill: p.fx === 'gloss' ? 'url(#glassg)' : p.glass };
  const A = { good: skin.good, warn: skin.warn, alert: skin.alert, ink: skin.ink };
  const fy = f => gy - 56 - 64 * f;
  let s = `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}" class="world">`;
  s += `<defs>
  <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${p.sky1}"/><stop offset="1" stop-color="${p.sky2}"/></linearGradient>
  <linearGradient id="glassg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#EAF6FF"/><stop offset=".5" stop-color="${p.glass}"/><stop offset="1" stop-color="#7FB8E8"/></linearGradient>
  <radialGradient id="glow"><stop offset="0" stop-color="${p.lit}" stop-opacity=".55"/><stop offset="1" stop-color="${p.lit}" stop-opacity="0"/></radialGradient>
  <radialGradient id="vig" cx=".5" cy=".5" r=".75"><stop offset=".55" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#1a1230" stop-opacity=".5"/></radialGradient>
  <linearGradient id="mist" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${p.sky2}" stop-opacity="0"/><stop offset="1" stop-color="${p.sky2}" stop-opacity=".9"/></linearGradient>
  <pattern id="win" width="10" height="12" patternUnits="userSpaceOnUse"><rect x="2" y="3" width="4" height="5" fill="${p.lit}" opacity=".5"/></pattern>
  <pattern id="ht" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(30)"><circle cx="3" cy="3" r="1.3" fill="${p.line}" opacity=".35"/></pattern>
  <filter id="wob" x="-2%" y="-2%" width="104%" height="104%"><feTurbulence type="fractalNoise" baseFrequency=".03" numOctaves="2" seed="3"/><feDisplacementMap in="SourceGraphic" scale="4"/></filter>
  <filter id="grain"><feTurbulence type="fractalNoise" baseFrequency=".8" numOctaves="3" seed="5"/><feColorMatrix values="0 0 0 0 .3 0 0 0 0 .22 0 0 0 0 .15 0 0 0 .5 -.18"/></filter>
  <filter id="dshadow" x="-10%" y="-10%" width="130%" height="130%"><feDropShadow dx="10" dy="14" stdDeviation="8" flood-color="#10102a" flood-opacity=".45"/></filter>
  <clipPath id="vp"><rect width="${W}" height="${H}"/></clipPath></defs><g clip-path="url(#vp)">`;
  s += `<g ${p.fx === 'gouache' ? 'filter="url(#wob)"' : ''}>`;
  s += `<rect width="${W}" height="${H}" fill="${p.fx === 'mid' ? p.sky1 : 'url(#sky)'}"/>`;
  if (p.fx === 'mid') s += `<rect y="${gy - 360}" width="${W}" height="360" fill="${p.sky2}" opacity=".7"/><rect y="${gy - 200}" width="${W}" height="200" fill="${p.sky2}"/>`;
  // sun
  const sx = o.sunX ?? W - 190, sy = o.sunY ?? 130;
  s += `<circle cx="${sx}" cy="${sy}" r="${p.fx === 'ink' ? 46 : 38}" fill="${p.fx === 'ink' ? '#D9D4C6' : p.fx === 'diorama' ? '#F7C27A' : '#FFF3C4'}" opacity="${p.fx === 'ink' ? 1 : .9}"/>`;
  if (p.fx !== 'ink' && p.fx !== 'mid') s += `<circle cx="${sx}" cy="${sy}" r="80" fill="#fff" opacity=".18"/>`;
  // clouds
  for (const [cx, cy, k] of [[150, 90, 1], [520, 50, .8], [900, 150, 1.1], [W - 330, 70, .7]]) {
    s += `<g transform="translate(${cx} ${cy}) scale(${k})" fill="${p.fx === 'ink' ? '#fff' : '#fff'}" opacity="${p.fx === 'ink' ? .8 : .85}"><ellipse cx="0" cy="0" rx="46" ry="12"/><ellipse cx="20" cy="-10" rx="26" ry="14"/><ellipse cx="-22" cy="-6" rx="22" ry="11"/></g>`;
  }
  // skyline
  const sky = (col, minH, maxH, y0, op) => {
    let x = -20, t = '';
    while (x < W) { const w = 46 + rnd() * 52, h = minH + rnd() * (maxH - minH);
      t += `<rect x="${x}" y="${y0 - h}" width="${w}" height="${h + 4}" fill="${col}" opacity="${op}"/>` + (rnd() > .6 ? `<rect x="${x + w * .4}" y="${y0 - h - 22}" width="${w * .2}" height="24" fill="${col}" opacity="${op}"/>` : '');
      if (op > .9) t += `<rect x="${x}" y="${y0 - h}" width="${w}" height="${h}" fill="url(#win)"/>`;
      x += w + 3 + rnd() * 10; }
    return t;
  };
  s += sky(p.far1, 150, 330, gy, p.fx === 'ink' ? .8 : 1) + sky(p.far2, 80, 210, gy, 1);
  if (p.fx === 'ink') s += `<rect y="${gy - 380}" width="${W}" height="380" fill="url(#mist)"/>`;
  if (p.fx === 'mid') s += `<rect y="${gy - 330}" width="${W}" height="330" fill="url(#ht)"/>`;
  // ground and basement soil
  s += `<rect y="${gy - 2}" width="${W}" height="${H - gy + 2}" fill="${p.soil}"/>`;
  for (let k = 0; k < 14; k++) s += `<path d="M${rnd() * W} ${gy + 20 + rnd() * 150}q30 -8 70 0" stroke="${p.soil2}" stroke-width="3" fill="none" opacity=".6"/>`;
  s += `<rect y="${gy + 40}" width="${W}" height="${H}" fill="${p.soil2}" opacity=".35"/>`;
  s += `<rect y="${gy - 8}" width="${W}" height="8" fill="${p.ground}"/><rect y="${gy - 2}" width="${W}" height="3" fill="${p.street}"/>`;
  // trees / lamp / car
  for (const x of [tx - 130, tx - 60, tx + 880, tx + 960]) s += `<rect x="${x - 3}" y="${gy - 40}" width="6" height="34" fill="${p.f1}"/><circle cx="${x}" cy="${gy - 52}" r="24" fill="${p.leaf}"/><circle cx="${x + 12}" cy="${gy - 62}" r="14" fill="${p.leaf}" opacity=".85"/>`;
  s += `<g transform="translate(${tx - 100} ${gy})"><rect x="-4" y="-70" width="4" height="70" fill="${p.line}"/><path d="M-2 -70h22" stroke="${p.line}" stroke-width="3"/><circle cx="20" cy="-66" r="5" fill="${p.lit}"/></g>`;
  s += `<g transform="translate(${tx + 1010} ${gy - 8})"><rect x="0" y="-18" width="70" height="16" rx="5" fill="${p.f3}" stroke="${p.line}" stroke-width="${p.lw}"/><rect x="14" y="-30" width="38" height="14" rx="5" fill="${p.glass}" stroke="${p.line}" stroke-width="${p.lw}"/><circle cx="16" cy="-1" r="6" fill="${p.line}"/><circle cx="54" cy="-1" r="6" fill="${p.line}"/></g>`;
  // tower body
  s += `<g ${p.fx === 'diorama' ? 'filter="url(#dshadow)"' : ''}>`;
  const lx = tx + 24 * M, rx = tx + 28 * M;
  let idx = 0;
  const roomRects = {};
  for (let f = 9; f >= -1; f--) {
    const y = fy(f), [left, right] = FL[f];
    let x = tx;
    s += `<g>`;
    left.forEach(([t, w], i) => { s += room(t, x, y, w * M, ctx, f * 10 + i); roomRects[`${f}-L${i}`] = [x, y, w * M, 56, t]; x += w * M; });
    x = rx;
    right.forEach(([t, w], i) => { s += room(t, x, y, w * M, ctx, f * 10 + 5 + i); roomRects[`${f}-R${i}`] = [x, y, w * M, 56, t]; x += w * M; });
    // partitions
    let px = tx; for (const [, w] of left) { px += w * M; s += `<rect x="${px - 1}" y="${y}" width="2" height="56" fill="${p.line}" opacity=".55"/>`; }
    px = rx; for (const [, w] of right) { px += w * M; s += `<rect x="${px - 1}" y="${y}" width="2" height="56" fill="${p.line}" opacity=".55"/>`; }
    // lift doors and shaft
    s += `<rect x="${lx}" y="${y}" width="64" height="56" fill="${p.shaft}"/>`;
    s += `<rect x="${lx + 10}" y="${y + 12}" width="44" height="44" fill="${p.car}" opacity=".18"/><rect x="${lx + 31}" y="${y + 12}" width="2" height="44" fill="${p.line}"/>`;
    s += `<rect x="${lx + 26}" y="${y + 5}" width="12" height="4" rx="2" fill="${p.lit}"/>`;
    // slab
    s += `<rect x="${tx - 8}" y="${y + 56}" width="${832 + 16}" height="8" fill="${p.slab}"/>`;
    s += `<rect x="${tx - 8}" y="${y + 56}" width="${848}" height="2" fill="#fff" opacity=".14"/>`;
    s += `</g>`;
  }
  // walls
  s += `<rect x="${tx - 8}" y="${fy(9) - 8}" width="8" height="${gy - fy(9) + 8 + 64}" fill="${p.slab}"/><rect x="${tx + 832}" y="${fy(9) - 8}" width="8" height="${gy - fy(9) + 8 + 64}" fill="${p.slab}"/>`;
  // roof
  const ry = fy(9) - 8;
  s += `<rect x="${tx - 12}" y="${ry - 6}" width="${856}" height="14" fill="${p.slab}"/><rect x="${tx - 12}" y="${ry - 6}" width="856" height="3" fill="#fff" opacity=".18"/>`;
  s += `<g transform="translate(${tx + 700} ${ry - 6})"><rect x="0" y="-34" width="56" height="34" rx="3" fill="${p.wb}" stroke="${p.line}" stroke-width="${p.lw}"/><path d="M8 -34v34M20 -34v34M32 -34v34M44 -34v34" stroke="${p.line}" opacity=".3"/><rect x="66" y="-22" width="44" height="22" rx="2" fill="${p.wl}" stroke="${p.line}" stroke-width="${p.lw}"/><circle cx="88" cy="-11" r="8" fill="none" stroke="${p.line}" stroke-width="2"/></g>`;
  s += `<g transform="translate(${tx + 790} ${ry - 6})"><path d="M0 0V-96" stroke="${p.line}" stroke-width="3"/><path d="M-12 -30h24M-8 -50h16M-5 -70h10" stroke="${p.line}" stroke-width="2"/><circle cx="0" cy="-98" r="4" fill="${skin.alert}"/></g>`;
  s += `<g transform="translate(${tx + 30} ${ry - 6})"><rect x="0" y="-28" width="160" height="28" fill="${p.slab}"/><text x="80" y="-9" text-anchor="middle" font-family="Inter,sans-serif" font-weight="800" font-size="14" letter-spacing="2" fill="${p.lit}">MARLOW COURT</text></g>`;
  // lift cars + cables
  if (lifts) {
    const car = (f, n, lv) => { const y = fy(f) + 8; let t = `<rect x="${lx + 6}" y="${y}" width="52" height="48" rx="3" fill="${p.car}" stroke="${p.line}" stroke-width="${p.lw}"/><rect x="${lx + 31}" y="${y + 6}" width="2" height="42" fill="${p.line}" opacity=".4"/>`;
      for (let k = 0; k < n; k++) t += person(lx + 18 + k * 14, y + 46, lv[k % lv.length], st, p, .85);
      return t; };
    s += `<path d="M${lx + 20} ${ry}V${fy(5) + 8}M${lx + 44} ${ry}V${fy(1) + 8}" stroke="${p.line}" stroke-width="1.5"/>`;
    s += car(5, 2, [1, 2]) + car(1, 3, [0, 1, 1]);
    s += `<g transform="translate(${lx + 32} ${fy(5) + 3})"><path d="M-5 0l5 -5 5 5z" fill="${p.lit}"/></g>`;
  }
  s += `</g>`; // tower
  // queue at floor 8 (left of shaft)
  if (queue) {
    const y = fy(8) + 56;
    [3, 4, 3, 2, 3].forEach((l, k) => s += person(lx - 14 - k * 17, y - 5, l, st, p, .95));
    s += `<g transform="translate(${lx - 100} ${y - 56})"><rect x="-4" y="0" width="64" height="20" rx="3" fill="${skin.s1}" stroke="${p.line}" stroke-width="1"/><g transform="translate(5 3)">${[1,2,3,4,4].map((h, k) => `<rect x="${k * 4}" y="${14 - h * 3.2}" width="3" height="${h * 3.2}" fill="${skin.alert}"/>`).join('')}</g><text x="30" y="14" font-family="Inter,sans-serif" font-size="11" font-weight="700" fill="${skin.ink}">38 s</text></g>`;
  }
  // evaluation badges
  for (const [k, v] of Object.entries(ev)) { const r = roomRects[k]; if (r) s += badge(r[0] + 6, r[1] + 5, v, p, A); }
  // fire on floor 4 left apartment
  if (fire) {
    const r = roomRects['4-L0'];
    s += `<g><ellipse cx="${r[0] + 150}" cy="${r[1] + 12}" rx="46" ry="14" fill="#3b3a3c" opacity=".55"/>`;
    for (const [dx, sc] of [[100, 1.2], [128, 1.7], [160, 1.1], [182, .8]]) s += `<g transform="translate(${r[0] + dx} ${r[1] + 52}) scale(${sc})"><path d="M0 0c-9 0-12-8-8-16 2-5 4-8 3-14 6 4 12 10 11 18 2-2 3-4 3-7 4 7 3 19-9 19z" fill="#F08A24" stroke="${p.line}" stroke-width=".8"/><path d="M0 0c-4 0-6-4-4-8 3 2 4-3 4-7 4 4 6 10 3 13-1 1-2 2-3 2z" fill="#FFD84A"/></g>`;
    s += `<rect x="${r[0] + 1}" y="${r[1] + 1}" width="${r[2] - 2}" height="54" fill="none" stroke="${skin.alert}" stroke-width="3" stroke-dasharray="9 5"/>` + badge(r[0] + r[2] - 22, r[1] + 5, 'r', p, A) + `</g>`;
  }
  // selection and neighbour highlights
  if (nb) for (const [k, kind] of Object.entries(nb)) { const r = roomRects[k]; s += `<rect x="${r[0] + 2}" y="${r[1] + 2}" width="${r[2] - 4}" height="52" fill="${kind === 'like' ? skin.info : skin.alert}" fill-opacity=".14" stroke="${kind === 'like' ? skin.info : skin.alert}" stroke-width="3" stroke-dasharray="${kind === 'like' ? '0' : '10 5'}"/>`; }
  if (sel) { const r = roomRects[sel]; s += `<rect x="${r[0] - 1}" y="${r[1] - 1}" width="${r[2] + 2}" height="58" fill="none" stroke="${skin.amber}" stroke-width="4"/>`; }
  s += `</g>`; // wobble group
  // skin fx overlays
  if (p.fx === 'gouache') s += `<rect width="${W}" height="${H}" filter="url(#grain)" opacity=".5"/>`;
  if (p.fx === 'ink') s += `<rect width="${W}" height="${H}" filter="url(#grain)" opacity=".35"/>`;
  if (p.fx === 'diorama') s += `<rect width="${W}" height="${H}" fill="url(#vig)"/><rect width="${W}" height="${H}" fill="#FFB35A" opacity=".08"/>`;
  if (p.fx === 'gloss') s += `<path d="M0 0H${W * .55}L${W * .25} ${H}H0z" fill="#fff" opacity=".07"/>`;
  if (p.fx === 'mid') s += `<rect y="${gy}" width="${W}" height="${H - gy}" fill="url(#ht)"/>`;
  s += `</g></svg>`;
  return { svg: s, roomRects, fy: f => fy(f), lx, tx, gy };
}
module.exports = { world, FL, M };
