// OpenTower mockup icon set: original single-ink drawings on a 64 grid.
// class t = tint fill, k = solid ink, a = accent fill. No star glyphs anywhere.
const P = {
  lobby:'<path class="t" d="M10 22h44l-4 10H14z"/><path d="M14 32v22h36V32M8 54h48"/><rect class="t" x="26" y="36" width="12" height="18"/>',
  floor:'<rect class="t" x="8" y="26" width="48" height="12" rx="2"/><path d="M14 44v8M32 44v8M50 44v8"/>',
  stairs:'<path class="t" d="M8 52V42h12V32h12V22h12V12h12v40z"/>',
  lift:'<rect x="12" y="8" width="40" height="48" rx="3"/><rect class="t" x="19" y="22" width="26" height="30" rx="2"/><path d="M32 22v30M26 14h12"/>',
  skylobby:'<path class="t" d="M12 54V30a20 20 0 0140 0v24z"/><path d="M26 54V36h12v18M6 54h52"/>',
  office:'<rect class="t" x="14" y="12" width="36" height="24" rx="2"/><path d="M32 36v10M22 46h20M8 54h48"/>',
  apartment:'<rect class="t" x="8" y="12" width="20" height="28" rx="2"/><rect class="t" x="34" y="12" width="20" height="28" rx="2"/><path d="M8 54h48M44 54V46"/><path class="t" d="M44 46c-7 0-8-7-8-7 7 0 8 7 8 7zM44 46c7 0 8-7 8-7-7 0-8 7-8 7z"/>',
  snack:'<path class="t" d="M16 18h22l-3 28H19z"/><path d="M38 26h6a5 5 0 010 12h-7M10 54h44M14 18h28"/>',
  hotel:'<path d="M8 50V14M8 40h48v10M8 50h48"/><rect class="t" x="14" y="28" width="14" height="10" rx="4"/><path class="t" d="M30 40v-7h18a8 8 0 018 8v-1z"/>',
  cleaning:'<path class="t" d="M16 28h28l-4 26H20z"/><path d="M12 28h36M44 28l8-16"/>',
  security:'<path class="t" d="M32 8l20 8v14c0 12-8 20-20 26-12-6-20-14-20-26V16z"/><path d="M23 31l6 6 12-14"/>',
  clinic:'<rect class="t" x="10" y="12" width="44" height="42" rx="5"/><path d="M32 22v22M21 33h22"/>',
  recycle:'<path class="t" d="M32 8l13 22H19z"/><path d="M12 40a22 22 0 0038 8M50 48l2-10M50 48l-10 0"/>',
  carpark:'<rect class="t" x="10" y="10" width="44" height="44" rx="7"/><path d="M26 44V20h10a8 8 0 010 17H26"/>',
  plantroom:'<path class="t" d="M38 6L16 36h14l-4 22 22-30H34z"/>',
  eventhall:'<path class="t" d="M10 10h44v9H10z"/><path d="M14 19c0 14-2 24-4 34M50 19c0 14 2 24 4 34M10 53h44"/>',
  cinema:'<rect class="t" x="8" y="16" width="48" height="32" rx="3"/><path d="M8 26h48M8 38h48M20 16v32M44 16v32"/>',
  transit:'<rect class="t" x="14" y="8" width="36" height="40" rx="9"/><path d="M20 22h24M20 56l5-8M44 56l-5-8"/><circle class="k" cx="24" cy="38" r="2.5"/><circle class="k" cx="40" cy="38" r="2.5"/>',
  skygarden:'<circle class="t" cx="32" cy="24" r="17"/><path d="M32 41v13M22 54h20M32 30l-7-6M32 34l8-8"/>',
  dig:'<path class="t" d="M8 16h48v10H8z"/><path d="M32 34v20M22 44l10 10 10-10"/>',
  crown:'<path class="t" d="M10 46l4-26 13 12 5-18 5 18 13-12 4 26z"/><path d="M10 54h44"/>',
  inspect:'<circle class="t" cx="27" cy="27" r="16"/><path d="M39 39l15 15"/>',
  bulldoze:'<path class="t" d="M8 46l30-26 12 12-22 22z"/><path d="M38 20l10-8M8 54h30"/>',
  pan:'<path d="M32 6v52M6 32h52M32 6l-7 7M32 6l7 7M32 58l-7-7M32 58l7-7M6 32l7-7M6 32l7 7M58 32l-7-7M58 32l-7 7"/>',
  overlays:'<path class="t" d="M32 8l24 12-24 12L8 20z"/><path d="M8 32l24 12 24-12M8 44l24 12 24-12"/>',
  undo:'<path d="M20 20h20a13 13 0 010 26H22M20 20l8-8M20 20l8 8"/>',
  redo:'<path d="M44 20H24a13 13 0 000 26h18M44 20l-8-8M44 20l-8 8"/>',
  fire:'<path class="t" d="M33 6c3 11 15 15 15 31a16 16 0 01-32 0c0-9 5-12 7-19 4 4 5 7 7 9 2-7 3-13 3-21z"/>',
  queue:'<circle class="t" cx="16" cy="20" r="6"/><circle class="t" cx="34" cy="20" r="6"/><circle class="t" cx="50" cy="20" r="6"/><path class="t" d="M6 50c0-14 4-20 10-20s10 6 10 20zM24 50c0-14 4-20 10-20s10 6 10 20z"/><path d="M42 50c0-10 3-16 8-16s8 6 8 16z"/>',
  leaving:'<rect class="t" x="8" y="8" width="26" height="46"/><path d="M28 31h28M47 22l9 9-9 9"/>',
  dirty:'<path class="t" d="M32 6c11 15 17 24 17 34a17 17 0 01-34 0c0-10 6-19 17-34z"/>',
  pest:'<ellipse class="t" cx="32" cy="36" rx="12" ry="17"/><path d="M32 19v34M10 28l12 6M54 28l-12 6M10 46l12-5M54 46l-12-5M26 20l-5-11M38 20l5-11"/>',
  alert:'<path class="t" d="M32 6l27 48H5z"/><path d="M32 24v15"/><circle class="k" cx="32" cy="46" r="3"/>',
  warn:'<path class="t" d="M32 4l28 28-28 28L4 32z"/><path d="M32 18v17"/><circle class="k" cx="32" cy="44" r="3"/>',
  ok:'<circle class="t" cx="32" cy="32" r="25"/><path d="M19 33l9 9 17-20"/>',
  lock:'<rect class="t" x="12" y="28" width="40" height="28" rx="5"/><path d="M21 28v-8a11 11 0 0122 0v8"/><circle class="k" cx="32" cy="42" r="3"/>',
  coinslash:'<circle class="t" cx="32" cy="32" r="23"/><path d="M32 18v28M24 26c0-6 16-6 16 0s-16 6-16 12 16 6 16 0M10 54L54 10"/>',
  up:'<path d="M32 54V12M17 27l15-15 15 15"/>', down:'<path d="M32 10v42M17 37l15 15 15-15"/>',
  close:'<path d="M14 14l36 36M50 14L14 50"/>', menu:'<path d="M10 18h44M10 32h44M10 46h44"/>',
  check:'<path d="M12 33l14 14 26-30"/>', cross:'<path d="M14 14l36 36M50 14L14 50"/>',
  jump:'<circle cx="32" cy="32" r="14"/><path d="M32 4v14M32 46v14M4 32h14M46 32h14"/>',
  snooze:'<path class="t" d="M14 48c5-5 5-11 5-18a13 13 0 0126 0c0 7 0 13 5 18zM27 54a5 5 0 0010 0"/>',
  pause:'<path d="M22 12v40M42 12v40"/>',
  chev1:'<path d="M24 12l20 20-20 20"/>', chev2:'<path d="M12 12l20 20-20 20M32 12l20 20-20 20"/>',
  chev3:'<path d="M6 12l14 20-14 20M26 12l14 20-14 20M46 12l14 20-14 20"/>',
  left:'<path d="M40 10L18 32l22 22"/>', right:'<path d="M24 10l22 22-22 22"/>', cdown:'<path d="M10 22l22 22 22-22"/>', cup:'<path d="M10 42l22-22 22 22"/>',
  sun:'<circle class="t" cx="32" cy="32" r="11"/><path d="M32 6v8M32 50v8M6 32h8M50 32h8M13 13l6 6M45 45l6 6M51 13l-6 6M19 45l-6 6"/>',
  moon:'<path class="t" d="M44 10a23 23 0 1010 34A19 19 0 0144 10z"/>',
  people:'<circle class="t" cx="24" cy="20" r="9"/><path class="t" d="M8 54c0-14 7-20 16-20s16 6 16 20z"/><circle class="t" cx="46" cy="24" r="6"/><path d="M42 54h14c0-10-4-16-10-16"/>',
  coin:'<circle class="t" cx="32" cy="32" r="23"/><path d="M32 18v28M24 26c0-6 16-6 16 0s-16 6-16 12 16 6 16 0"/>',
  plus:'<path d="M32 10v44M10 32h44"/>', minus:'<path d="M10 32h44"/>',
  gear:'<circle cx="32" cy="32" r="9"/><path d="M32 6v10M32 48v10M6 32h10M48 32h10M14 14l7 7M43 43l7 7M50 14l-7 7M21 43l-7 7"/>',
  clock:'<circle class="t" cx="32" cy="32" r="24"/><path d="M32 18v15l10 6"/>',
  eye:'<path class="t" d="M4 32C14 16 50 16 60 32 50 48 14 48 4 32z"/><circle class="k" cx="32" cy="32" r="6"/>',
  info:'<circle class="t" cx="32" cy="32" r="24"/><path d="M32 28v16"/><circle class="k" cx="32" cy="20" r="3"/>',
  plug:'<path d="M22 8v14M42 8v14M14 22h36v8a18 18 0 01-36 0zM32 48v10"/>',
  tag:'<path class="t" d="M8 8h24l24 24-24 24L8 32z"/><circle class="k" cx="20" cy="20" r="3"/>',
  wrench:'<path class="t" d="M44 8a12 12 0 00-12 16L8 48l8 8 24-24a12 12 0 0016-12l-8 8-8-2-2-8z"/>',
  move:'<path class="t" d="M10 10h22v22H10z"/><path d="M32 32l22 22M54 40v14H40"/>',
  rename:'<path class="t" d="M10 54l4-14L42 12l10 10-28 28z"/>',
};
function icon(name, size = 24, o = {}) {
  const sw = o.sw || Math.min(7, Math.max(3, 2.1 * 64 / size));
  return `<svg class="ic ${o.cls||''}" width="${size}" height="${size}" viewBox="0 0 64 64" style="--sw:${sw};${o.style||''}"><g>${P[name]||''}</g></svg>`;
}
// Tower-crown tier pip: stepped stack of n slabs (1-5), crown chip when landmark.
function pip(n, w = 40, landmark = false) {
  const h = Math.round(w * 0.8); let s = '';
  for (let i = 0; i < 5; i++) {
    const sw = w - i * 4, y = h - (i + 1) * (h / 6.4);
    const on = i < n;
    s += `<rect x="${(w - sw) / 2}" y="${y}" width="${sw}" height="${h / 7.2}" rx="1.5" class="${on ? 'pipOn' : 'pipOff'}"/>`;
  }
  if (landmark) s += `<path class="pipCrown" d="M${w*.3} ${h*.06}l${w*.05} -${h*.05} ${w*.15} ${h*.07} ${w*.15}-${h*.07} ${w*.05} ${h*.05}z"/>`;
  return `<svg class="pip" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}">${s}</svg>`;
}
// Stress mark: 0 empty, 1 dot, 2 half, 3 filled, 4 filled with ring.
function stressMark(l, size = 16, cls = '') {
  const c = `var(--st${l})`;
  const body = [`<circle cx="8" cy="8" r="5" fill="none" stroke="${c}" stroke-width="2"/>`,
    `<circle cx="8" cy="8" r="5" fill="none" stroke="${c}" stroke-width="2"/><circle cx="8" cy="8" r="1.8" fill="${c}"/>`,
    `<circle cx="8" cy="8" r="5" fill="none" stroke="${c}" stroke-width="2"/><path d="M8 3a5 5 0 010 10z" fill="${c}"/>`,
    `<circle cx="8" cy="8" r="5.5" fill="${c}"/>`,
    `<circle cx="8" cy="8" r="4" fill="${c}"/><circle cx="8" cy="8" r="6.6" fill="none" stroke="${c}" stroke-width="1.4"/>`][l];
  return `<svg class="sm ${cls}" width="${size}" height="${size}" viewBox="0 0 16 16">${body}</svg>`;
}
module.exports = { icon, pip, stressMark };
