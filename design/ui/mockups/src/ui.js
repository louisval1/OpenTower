const { icon, pip, stressMark } = require('./icons');
const { world, FL, M } = require('./world');
const esc = s => s;
const hexA = (h, a) => { const n = parseInt(h.slice(1), 16); return `rgba(${n >> 16},${n >> 8 & 255},${n & 255},${a})`; };

function css(k) {
  const v = Object.entries({ ink:k.ink, inv:k.inv, s1:k.s1, s2:k.s2, sd:k.sd, sd2:k.sd2, frame:k.frame, amber:k.amber, info:k.info, good:k.good, warn:k.warn, alert:k.alert, lock:k.lock, locktxt:k.locktxt, fpos:k.fpos, fneg:k.fneg, flow:k.flow, icfill:k.icfill, swm:k.swm, tex:k.tex, fd:k.fd, ft:k.ft, dw:k.dw, dtt:k.dtt, dls:k.dls, shadow:k.shadow, shadow2:k.shadow2, scrim:k.scrim,
    r:k.r + 'px', fw:k.fw + 'px', dock:hexA(k.s1, k.dockOpacity), st0:k.st[0], st1:k.st[1], st2:k.st[2], st3:k.st[3], st4:k.st[4] }).map(([a, b]) => `--${a}:${b};`).join('');
  return `
*{box-sizing:border-box;margin:0;padding:0}
html,body{width:1920px;height:1080px;background:#111}
#app{${v}position:relative;width:1920px;height:1080px;overflow:hidden;font-family:var(--ft);color:var(--ink);font-size:16px;line-height:20px;font-variant-numeric:tabular-nums;-webkit-font-smoothing:antialiased}
.a{position:absolute!important}.row{display:flex;align-items:center}.col{display:flex;flex-direction:column}.g4{gap:4px}.g8{gap:8px}.g12{gap:12px}.g16{gap:16px}.grow{flex:1}.c{justify-content:center}.sb{justify-content:space-between}
.ic{display:block;flex:none;color:inherit}.ic g{fill:none;stroke:currentColor;stroke-width:calc(var(--sw)*var(--swm));stroke-linecap:round;stroke-linejoin:round}.ic .t{fill:var(--icfill)}.ic .k{fill:currentColor;stroke:none}
.pip .pipOn{fill:var(--amber);stroke:var(--frame);stroke-width:1}.pip .pipOff{fill:none;stroke:currentColor;stroke-width:1;opacity:.5}.pip .pipCrown{fill:var(--amber);stroke:var(--frame)}
.tx{position:relative}.tx::before{content:'';position:absolute;inset:0;background-image:var(--tex);opacity:var(--texo,.0);pointer-events:none;border-radius:inherit}
.fd{font-family:var(--fd);font-weight:var(--dw);text-transform:var(--dtt);letter-spacing:var(--dls)}
.title{font-size:22px;line-height:28px;font-weight:600}.numL{font-size:28px;line-height:32px;font-weight:600;font-family:var(--fd)}.numM{font-size:20px;line-height:24px;font-weight:500}.cap{font-size:14px;line-height:18px}.lbl{font-size:16px;line-height:20px;font-weight:500}.dl{font-size:28px;line-height:36px}
.mut{opacity:.72}.b{font-weight:700}.sbd{font-weight:600}
.pnl{background:var(--s1);border:var(--fw) solid var(--frame);border-radius:var(--r);box-shadow:var(--shadow)}
.card{background:var(--s2);border:1.5px solid color-mix(in srgb,var(--frame) 55%,transparent);border-radius:var(--r)}
.bar{background:var(--sd);color:var(--inv)}
.dock{background:var(--dock);}
.btn{height:40px;min-width:64px;padding:0 16px;display:inline-flex;align-items:center;justify-content:center;gap:8px;background:var(--s2);color:var(--ink);border:var(--fw) solid var(--frame);border-radius:var(--r);font-size:16px;font-weight:600;white-space:nowrap;box-shadow:var(--shadow);position:relative}
.btn.s{height:32px;min-width:32px;padding:0 12px;font-size:14px}.btn.l{height:56px;min-width:120px;padding:0 24px;font-size:20px}
.btn.pri{background:var(--amber);color:var(--ink)}.btn.dis{opacity:.4;box-shadow:none}.btn.focus{outline:3px solid var(--amber);outline-offset:2px}.btn.hov{filter:brightness(1.06)}
.btn.dng{border-color:var(--alert)}
.seg{display:inline-flex;border:var(--fw) solid var(--frame);border-radius:var(--r);overflow:hidden;height:40px;background:var(--s2)}
.seg>div{display:flex;align-items:center;justify-content:center;gap:6px;padding:0 14px;font-size:15px;font-weight:600;border-left:1.5px solid color-mix(in srgb,var(--frame) 50%,transparent);white-space:nowrap}.seg>div:first-child{border-left:0}
.seg>div.on{background:var(--sd);color:var(--inv)}
.tog{width:56px;height:28px;border-radius:14px;border:var(--fw) solid var(--frame);background:var(--s2);position:relative;flex:none}.tog i{position:absolute;top:2px;left:3px;width:20px;height:20px;border-radius:50%;background:var(--frame)}
.tog.on{background:var(--good)}.tog.on i{left:31px;background:#fff}.tog em{position:absolute;top:0;font-style:normal;font-size:14px;line-height:24px;font-weight:700}.tog.on em{left:8px;color:#fff}.tog:not(.on) em{right:8px}
.chip{display:inline-flex;align-items:center;gap:4px;height:24px;padding:0 8px;border-radius:calc(var(--r) + 4px);background:var(--s2);border:1.5px solid color-mix(in srgb,var(--frame) 50%,transparent);font-size:14px;line-height:18px;font-weight:600;white-space:nowrap}
.chip.al{background:var(--alert);color:#fff;border-color:var(--frame)}.chip.am{background:var(--amber)}.chip.lk{background:var(--lock);color:var(--ink)}.chip.dk{background:var(--sd);color:var(--inv)}
.hatch{background-image:repeating-linear-gradient(135deg,var(--alert) 0 4px,transparent 4px 9px)}
.bartrack{height:12px;border-radius:6px;border:1.5px solid var(--frame);background:color-mix(in srgb,var(--s2) 70%,transparent);position:relative;overflow:hidden}.bartrack i{position:absolute;left:0;top:0;bottom:0;background:var(--amber)}
.sep{height:1.5px;background:color-mix(in srgb,var(--frame) 35%,transparent)}
.lite{--gl:#8FDDA8;--rl:#FF9A90}
.tabsel{background:var(--s1)!important;color:var(--ink)!important}
.scrim{position:absolute;inset:0;background:var(--scrim)}
.win{position:absolute;background:var(--s1);border:var(--fw) solid var(--frame);border-radius:var(--r);box-shadow:var(--shadow2);overflow:hidden}
.wtitle{height:48px;background:var(--sd);color:var(--inv);display:flex;align-items:center;gap:12px;padding:0 8px 0 20px;flex:none}
.xbtn{width:40px;height:40px;display:flex;align-items:center;justify-content:center;border:var(--fw) solid var(--inv);border-radius:var(--r);margin-left:auto;color:var(--inv)}
.hdr{height:30px;display:flex;align-items:center;padding:0 12px;font-size:14px;font-weight:700;letter-spacing:.04em;text-transform:uppercase;background:color-mix(in srgb,var(--s2) 80%,transparent);border-bottom:1.5px solid color-mix(in srgb,var(--frame) 40%,transparent)}
.lockfx{filter:grayscale(1);opacity:.7}
.tab{display:flex;align-items:center;gap:8px;padding:0 14px;height:44px;font-size:16px;font-weight:600;color:var(--inv);position:relative;white-space:nowrap}
.dotc{width:8px;height:8px;border-radius:50%;background:var(--amber);flex:none}
${skinCss(k)}
`;
}
function skinCss(k) {
  switch (k.name) {
    case 'gouache': return `#app{--texo:.16;--r:12px}
.pnl,.card,.btn,.win,.chip{border-radius:14px 11px 13px 12px/12px 14px 11px 13px}
.btn,.seg{border-width:2.5px}.pnl{border-width:3px;border-color:#6B4E3D}
.bar{background:var(--sd);border-bottom:4px solid #2A3350;box-shadow:0 4px 8px rgba(80,50,30,.25)}.bar::before{content:'';position:absolute;inset:0;background-image:var(--tex);opacity:.2;pointer-events:none}
.dock{background:var(--s1);border:0}.dock::before{content:'';position:absolute;inset:0;background-image:var(--tex);opacity:.2;pointer-events:none}
.tab.on::after{content:'';position:absolute;left:12px;right:12px;bottom:3px;height:6px;border-radius:50% 40% 60% 50%;background:var(--amber)}
.fd{font-style:italic}.btn{box-shadow:0 3px 0 rgba(80,50,30,.35)}
.win::after{content:'';position:absolute;right:6px;bottom:6px;width:10px;height:10px;border-radius:50%;background:var(--alert);opacity:.8}
.hdr{font-family:var(--fd);text-transform:none;font-size:17px;letter-spacing:0;font-style:italic}
.numL,.numM{font-family:var(--ft)}`;
    case 'gloss': return `#app{--texo:0}
.bar{background:linear-gradient(180deg,#34476A,#1B2638);box-shadow:0 4px 14px rgba(10,20,40,.5)}.bar::after{content:'';position:absolute;left:0;right:0;top:0;height:38%;background:linear-gradient(180deg,rgba(255,255,255,.4),rgba(255,255,255,0));pointer-events:none}
.dock{background:linear-gradient(180deg,rgba(247,250,254,.88),rgba(228,235,245,.84));backdrop-filter:blur(8px);border-color:rgba(255,255,255,.7)}
.pnl,.win{background:linear-gradient(180deg,#F8FAFD,#E8EEF6);box-shadow:inset 0 1px 0 #fff,var(--shadow)}
.card{background:linear-gradient(180deg,#F4F7FB,#DFE7F1);box-shadow:inset 0 1px 0 #fff}
.btn{background:linear-gradient(180deg,#FFFFFF,#DAE3EF);box-shadow:inset 0 1px 0 #fff,0 2px 4px rgba(10,20,40,.25);border-color:#2B3A55;overflow:hidden}.btn::after{content:'';position:absolute;left:0;right:0;top:0;height:45%;background:linear-gradient(180deg,rgba(255,255,255,.7),rgba(255,255,255,0))}
.btn.pri{background:linear-gradient(180deg,#FFD66B,#FFAA00)}.tog.on{background:linear-gradient(180deg,#52D88F,#1F9657)}
.seg>div.on,.chip.dk{background:linear-gradient(180deg,#3E5580,#1B2638)}.wtitle{background:linear-gradient(180deg,#34476A,#1B2638)}
.tab.on::after{content:'';position:absolute;left:10px;right:10px;bottom:2px;height:3px;border-radius:2px;background:var(--amber);box-shadow:0 0 10px 2px rgba(255,184,31,.8)}
.tabsel{background:linear-gradient(180deg,#fff,#E4EBF4)!important}
.bartrack i{background:linear-gradient(180deg,#FFD66B,#FFAA00)}.bartrack{box-shadow:inset 0 2px 3px rgba(0,0,0,.2)}
.hdr{background:linear-gradient(180deg,#DDE6F1,#CBD7E6)}.fd{letter-spacing:.01em}`;
    case 'diorama': return `#app{--texo:.14}
.pnl,.win,.card{border-radius:6px;border-width:3px;border-bottom-width:8px;box-shadow:var(--shadow),inset 0 2px 0 rgba(255,255,255,.55),inset 0 0 40px rgba(74,74,102,.12)}
.card{border-bottom-width:5px}
.pnl::after,.win::after{content:'';position:absolute;left:6px;top:6px;width:6px;height:6px;border-radius:50%;background:radial-gradient(circle at 35% 35%,#fff,#8E8574 60%,#4C463B);box-shadow:calc(100% - 0px) 0 0 transparent}
.bar{background:linear-gradient(180deg,#56567A,#3A3A52);border-bottom:8px solid #26263A;box-shadow:0 6px 0 rgba(20,16,40,.4)}.bar::before{content:'';position:absolute;inset:0;background-image:var(--tex);opacity:.2;pointer-events:none}
.dock{background:linear-gradient(90deg,#E8DCC6,#DCCDAF);border:0}
.btn{border-bottom-width:6px;box-shadow:2px 3px 0 rgba(30,26,50,.3);background:linear-gradient(180deg,#F1E7D2,#DCCDAF)}.btn.pri{background:linear-gradient(180deg,#F6C45C,#E2A22B);box-shadow:0 0 14px 2px rgba(237,176,64,.55),2px 3px 0 rgba(30,26,50,.3)}
.tab.on::after{content:'';position:absolute;left:10px;right:10px;bottom:2px;height:5px;background:var(--amber);box-shadow:0 0 12px 3px rgba(237,176,64,.7)}
.seg{border-bottom-width:5px}.chip{box-shadow:0 1px 0 rgba(255,255,255,.7)}.wtitle{background:linear-gradient(180deg,#56567A,#3A3A52)}
.hdr{font-family:var(--fd);text-transform:none;letter-spacing:.02em;font-size:15px;text-shadow:0 1px 0 rgba(255,255,255,.7)}.numL{text-shadow:0 0 10px rgba(237,176,64,.55)}
.numL,.numM{font-family:var(--fd)}.tog.on{box-shadow:0 0 10px rgba(79,143,92,.7)}`;
    case 'inkwash': return `#app{--texo:.2}
.pnl,.card,.win,.btn,.chip,.seg,.tog{box-shadow:none;border-radius:2px}
.pnl{border:0;border-left:1.5px solid #1E1D1B;border-bottom:1.5px solid #1E1D1B;background:rgba(246,243,235,.9)}
.card{border:0;border-bottom:1px solid rgba(30,29,27,.5);background:rgba(230,224,210,.55)}
.win{border:0;border-top:2px solid #1E1D1B;border-left:1.5px solid #1E1D1B;background:#F4F1E8}
.bar{background:rgba(244,240,230,.94);color:var(--ink);border-bottom:1.5px solid #1E1D1B}.bar .ic{color:var(--ink)}.bar .lite{--gl:#3F5E4E;--rl:#C8372D}
.dock{background:rgba(244,240,230,.9);border:0}
.btn{background:transparent;border:0;border-bottom:1.5px solid #1E1D1B;font-weight:400;font-size:17px}.btn.pri{background:rgba(30,29,27,.08)}
.seg{border:0;border-bottom:1.5px solid #1E1D1B;background:transparent}.seg>div{border-left:0;font-weight:400}.seg>div.on{background:transparent;color:var(--ink);border-bottom:3px solid #C8372D;font-weight:700}
.tab{color:var(--ink);font-weight:400}.tab.on::after{content:'';position:absolute;left:14px;right:14px;bottom:3px;height:3px;background:#C8372D;border-radius:2px;transform:rotate(-.5deg)}
.tabsel{background:transparent!important}
.wtitle{background:transparent;color:var(--ink);border-bottom:1.5px solid #1E1D1B}.xbtn{border:0;color:var(--ink)}
.hdr{background:transparent;font-family:var(--fd);text-transform:none;letter-spacing:.02em;font-size:17px;font-weight:700;border-bottom:1.5px solid #1E1D1B}
.pip .pipOn{fill:#C8372D;stroke:none}.chip{border:0;border-bottom:1px solid #5A5A57;background:transparent}.chip.dk{background:#1E1D1B;color:#F2EEE4}
.bartrack{border:1px solid #1E1D1B;background:transparent;border-radius:0}.bartrack i{background:#3B4D6B;opacity:.7}
.tog{background:transparent}.tog.on{background:#3F5E4E}.title{font-weight:700}.numL{font-family:var(--ft)}
.btn.focus{outline-color:#C99A3A}.sep{background:#1E1D1B;opacity:.35;clip-path:polygon(0 0,100% 40%,100% 60%,0 100%);height:3px}`;
    case 'midcentury': return `#app{--texo:0}
.pnl,.card,.win,.btn,.chip,.seg{border-radius:2px}.pnl,.win{border:3px solid #232A33;box-shadow:var(--shadow)}.win{box-shadow:var(--shadow2)}
.card{border:2.5px solid #232A33;box-shadow:3px 3px 0 #232A33}
.bar{background:#2B7A78;border-bottom:4px solid #232A33}.dock{background:var(--s1);border:0}
.btn{border-width:3px;box-shadow:3px 3px 0 #232A33;text-transform:uppercase;letter-spacing:.06em;font-size:14px;background:#F1E8D4}.btn.pri{background:#E0A82E}.btn.s{font-size:13px}
.seg{border-width:3px;box-shadow:3px 3px 0 #232A33}.seg>div{text-transform:uppercase;letter-spacing:.05em;font-size:13px}.seg>div.on{background:#232A33}
.hdr{background:#232A33;color:#F1E8D4;font-family:var(--fd);letter-spacing:.08em;font-size:13px}
.tab{text-transform:uppercase;letter-spacing:.01em;font-size:13px}.tab.on::after{content:'';position:absolute;left:50%;bottom:0;margin-left:-9px;border:9px solid transparent;border-bottom-color:#E0A82E;border-top:0}
.tabsel{background:#F1E8D4!important}.wtitle{background:#E0A82E;color:#232A33;border-bottom:3px solid #232A33}.wtitle .xbtn{border-color:#232A33;color:#232A33;background:#F1E8D4}
.chip{border:2px solid #232A33;text-transform:uppercase;letter-spacing:.05em;font-size:12px}.chip.dk{background:#232A33}.chip.am{background:#E0A82E}
.bartrack{border:2.5px solid #232A33;border-radius:0}.bartrack i{background:#D9482F}.tog{border-radius:2px}.tog i{border-radius:0}.tog.on{background:#7D8F3F}.tog.on i{background:#F1E8D4}
.sep{background:#232A33;height:3px;box-shadow:0 5px 0 #232A33;margin-bottom:5px;opacity:1}.numL{font-weight:800}.title{text-transform:uppercase;letter-spacing:.04em;font-size:19px;font-weight:800;font-family:var(--fd)}
.pnl::before,.win::before{content:'';position:absolute;inset:0;background:radial-gradient(circle,rgba(35,42,51,.15) 1.2px,transparent 1.4px) 0 0/7px 7px;opacity:0;pointer-events:none}`;
  }
  return '';
}

const money = n => '$' + n.toLocaleString('en-US');
// ---------- top bar ----------
function topbar(k, o = {}) {
  const dark = k.name !== 'inkwash';
  const gl = dark ? '#8FDDA8' : '#3F5E4E', rl = dark ? '#FF9A90' : '#C8372D';
  const cw = [270, 364, 346, 297, 259, 384];
  const cl = (w, inner, extra = '') => `<div class="row" style="width:${w}px;height:56px;padding:0 16px;gap:10px;${extra}">${inner}</div>`;
  const speed = [['pause', '', 'Paused'], ['chev1', '1x', ''], ['chev2', '3x', ''], ['chev3', '10x', '']];
  const cur = o.speed ?? 1;
  const sp = speed.map(([ic, t], i) => `<div class="row c g4" style="width:80px;height:40px;position:relative;${i === cur ? `background:var(--amber);color:#1F2530;border-radius:var(--r);` : 'color:inherit;'}">${icon(ic, 20)}<b style="font-size:16px">${t}</b>${i === cur ? `<span class="a" style="left:10px;right:10px;bottom:3px;height:3px;background:#1F2530"></span>` : ''}</div>`).join('');
  return `<div class="a bar tx" style="left:0;top:0;width:1920px;height:56px;z-index:5"><div class="row" style="height:56px">
  ${cl(cw[0], `<div class="col"><span class="fd" style="font-size:20px;line-height:24px;white-space:nowrap">Marlow Court</span><span class="cap mut" style="white-space:nowrap">Tower name</span></div><div class="row c" style="margin-left:auto;width:40px;height:40px;border:2px solid currentColor;border-radius:var(--r)">${icon('menu', 22)}</div>`)}
  ${cl(cw[1], `${icon('sun', 28)}<div class="col" style="gap:0"><span class="numM" style="line-height:22px">Wednesday  10:42</span><span class="cap" style="opacity:.85">Day 2 of 4 · Quarter 4, Year 1</span></div>`, 'position:relative;border-left:1.5px solid rgba(255,255,255,.18)')}
  ${cl(cw[2], `<div class="row" style="gap:0;border:2px solid currentColor;border-radius:var(--r);padding:0">${sp}</div>`, 'border-left:1.5px solid rgba(255,255,255,.18);padding:0 8px')}
  ${cl(cw[3], `<div class="col" style="gap:0"><span class="numL lite" style="line-height:30px">${money(31400)}</span><span class="cap row g4" style="color:${gl};font-weight:700">${icon('up', 14, { sw: 8 })}+${money(12850)} this quarter</span></div>`, 'border-left:1.5px solid rgba(255,255,255,.18)')}
  ${cl(cw[4], `${icon('people', 30)}<div class="col" style="gap:0"><span class="numL" style="line-height:30px">640</span><span class="cap" style="opacity:.85">people</span></div>`, 'border-left:1.5px solid rgba(255,255,255,.18)')}
  ${cl(cw[5], `${pip(2, 40)}<div class="col grow" style="gap:3px"><div class="row sb"><span class="lbl fd" style="font-size:17px">Prestige II</span><span class="cap">640 / 1,200</span></div><div class="bartrack" style="height:12px;background:rgba(255,255,255,.15);border-color:currentColor"><i style="width:53%"></i><span class="a" style="left:50%;top:0;bottom:0;width:2px;background:currentColor;opacity:.5"></span></div></div><div class="row g4"><div class="row c" style="width:30px;height:30px;border:2px solid ${rl};border-radius:50%;color:${rl}" title="Security Post">${icon('security', 18)}</div></div>`, 'border-left:1.5px solid rgba(255,255,255,.18)')}
  </div><div class="a" style="left:270px;top:52px;width:364px;height:4px;background:rgba(255,255,255,.2)"><i class="a" style="left:0;top:0;bottom:0;width:44%;background:var(--amber)"></i></div></div>`;
}
// ---------- left dock ----------
function feed(k) {
  const row = (ic, head, chip, age, sev, jumpd) => `<div class="card row" style="min-height:64px;padding:4px 6px 4px 10px;gap:8px;position:relative;overflow:hidden;background:var(--s1)">${sev === 'u' ? `<span class="a hatch" style="left:0;top:0;bottom:0;width:6px"></span>` : ''}
    <div class="row c" style="width:30px;color:${sev === 'u' ? 'var(--alert)' : 'var(--ink)'}">${icon(ic, 28)}</div>
    <div class="col grow" style="gap:2px;min-width:0"><span class="b" style="font-size:15px;line-height:17px;font-weight:700">${head}</span><div class="row g4"><span class="chip" style="height:20px;font-size:13px;padding:0 6px">${chip}</span><span class="cap mut">${age}</span></div></div>
    <div class="col g4"><div class="btn s" style="min-width:34px;height:28px;padding:0;border-width:1.5px;box-shadow:none">${icon('jump', 18)}</div><div class="btn s" style="min-width:34px;height:28px;padding:0;border-width:1.5px;box-shadow:none">${icon('snooze', 16)}</div></div></div>`;
  const gh = (t, n, ic) => `<div class="row g8" style="height:26px;margin-top:6px"><span class="b" style="font-size:14px;letter-spacing:.06em;text-transform:uppercase">${t}</span><span class="chip" style="height:20px;padding:0 6px">${n}</span></div>`;
  return `<div class="a dock tx" style="left:0;top:56px;width:256px;height:1024px;border-right:var(--fw) solid var(--frame);padding:12px 8px;overflow:hidden">
  <div class="row sb" style="height:36px;padding:0 4px"><div class="row g8"><span class="title fd" style="font-size:22px">Attention</span><span class="chip al">${icon('alert', 14, { sw: 6 })}7</span></div><div class="row c" style="width:32px;height:32px;border:var(--fw) solid var(--frame);border-radius:var(--r)">${icon('left', 16, { sw: 7 })}</div></div>
  <div class="row g4" style="margin:8px 0 2px;flex-wrap:wrap">${['All', 'Urgent', 'Lifts', 'Tenants', 'Services'].map((t, i) => `<span class="chip ${i === 0 ? 'dk' : ''}" style="height:28px;padding:0 10px;font-size:14px">${t}</span>`).join('')}</div>
  ${gh('Urgent', 2)}<div class="col g4">${row('fire', 'Fire on floor 4: apartment', 'Floor 4', '0:42', 'u')}${row('alert', 'Security scare: package on floor 2', 'Floor 2', '3:10', 'u')}</div>
  ${gh('Warning', 4)}<div class="col g4">${row('queue', 'Long queue at floor 8: 38 s wait', 'Floor 8', '2 h', 'w')}${row('leaving', 'Office floor 6: tenants unhappy', 'Floor 6', '1 d', 'w')}${row('dirty', 'Hotel rooms dirty x6', 'Floors 7-9', '4 h', 'w')}${row('pest', 'Pests spreading near floor 9', 'Floor 9', '5 h', 'w')}</div>
  ${gh('Info', 2)}<div class="col g4">${row('crown', 'Prestige II reached: new facilities', 'Tower', '1 d', 'i')}${row('coin', 'Time capsule found: +$5,000', 'Floor B1', '2 d', 'i')}</div>
  <div class="row sb" style="margin-top:12px;padding:0 4px"><span class="cap mut">2 snoozed until tomorrow</span><span class="cap b">Show</span></div></div>`;
}
// ---------- viewport extras ----------
function toolstrip(sel = 0) {
  const t = [['inspect', 'Inspect (Q)'], ['bulldoze', 'Bulldoze (X)'], ['pan', 'Pan (H)'], ['overlays', 'Overlays (O)'], ['undo', 'Undo (Ctrl+Z)'], ['redo', 'Redo (Ctrl+Y)']];
  return `<div class="a pnl tx" style="left:8px;top:16px;width:56px;padding:4px;z-index:3;background:var(--s1)"><div class="col g8">${t.map(([ic], i) => {
    const on = i === sel, dis = i === 5;
    return `${i === 4 ? '<div class="sep"></div>' : ''}<div class="row c ${dis ? 'dis' : ''}" style="width:48px;height:48px;position:relative;border-radius:var(--r);${on ? 'background:var(--sd);color:var(--inv)' : 'background:var(--s2)'};${dis ? 'opacity:.4' : ''}">${on ? '<span class="a" style="left:0;top:6px;bottom:6px;width:4px;background:var(--amber)"></span>' : ''}${dis ? icon('minus', 24) : icon(ic, 26)}${i === 4 ? '<span class="a chip dk" style="right:-2px;bottom:-4px;height:18px;padding:0 5px;font-size:12px;border-radius:9px">3</span>' : ''}</div>`;
  }).join('')}</div></div>`;
}
function floornav(wr) {
  const labels = [[9, '9'], [8, '8'], [7, '7'], [6, '6'], [5, '5'], [4, '4'], [3, '3'], [2, '2'], [1, '1'], [0, 'G'], [-1, 'B1']];
  return `<div class="a pnl tx" style="left:1208px;top:8px;width:48px;height:840px;z-index:3;overflow:hidden;padding:0">
  <div class="row c b" style="height:32px;font-size:14px;border-bottom:1.5px solid var(--frame);background:var(--s2)">${icon('jump', 14, { sw: 8 })}G</div>
  <div class="a" style="left:0;width:48px;top:${wr.fy(9) - 8 + 0 - 8}px;height:${64 * 11 + 8}px;background:color-mix(in srgb,var(--amber) 28%,transparent);border-top:2px solid var(--amber);border-bottom:2px solid var(--amber)"></div>
  ${labels.map(([f, t]) => `<div class="a row c b" style="left:0;width:48px;top:${wr.fy(f) + 28 - 8 - 10}px;height:20px;font-size:${t.length > 1 ? 14 : 16}px">${t}</div>`).join('')}
  <div class="a" style="left:5px;top:${wr.fy(8) + 20 - 8}px;width:12px;height:12px">${svgPip('d', 'alert')}</div>
  <div class="a" style="left:5px;top:${wr.fy(4) + 20 - 8}px;width:12px;height:12px">${svgPip('t', 'alert')}</div>
  <div class="a" style="left:5px;top:${wr.fy(6) + 20 - 8}px;width:12px;height:12px">${svgPip('d', 'warn')}</div>
  <div class="a" style="left:5px;top:${wr.fy(0) + 20 - 8}px;width:12px;height:12px"></div></div>`;
}
function svgPip(kind, col) { const c = `var(--${col})`; return kind === 't' ? `<svg width="12" height="12" viewBox="0 0 12 12"><path d="M6 0l6 11H0z" fill="${c}" stroke="var(--frame)" stroke-width=".8"/></svg>` : `<svg width="12" height="12" viewBox="0 0 12 12"><path d="M6 0l6 6-6 6-6-6z" fill="${c}" stroke="var(--frame)" stroke-width=".8"/></svg>`; }
function toast(ic, text, urgent, btns) {
  return `<div class="pnl tx row g8" style="width:480px;height:64px;padding:0 10px 0 12px;position:relative;overflow:hidden;box-shadow:var(--shadow2);${urgent ? 'border-color:var(--alert);' : ''}">${urgent ? '<span class="a hatch" style="left:0;top:0;bottom:0;width:6px"></span>' : ''}<span style="color:${urgent ? 'var(--alert)' : 'var(--ink)'};margin-left:4px">${icon(ic, 32)}</span><span class="grow b" style="font-size:16px;line-height:19px">${text}</span>${btns.map(b => `<span class="btn s ${b[1] || ''}">${b[0]}</span>`).join('')}</div>`;
}
// ---------- minimap ----------
function minimap(wr, k) {
  const tc = { off:'#5A8FC0', apt:'#E3A25A', snack:'#B5654A', sgl:'#9A82C8', dbl:'#9A82C8', pent:'#7A5FB0', clean:'#4FA3A5', lobby:'#E9E1D3', vac:'#B8B3A9', cons:'#F2B33D', bare:'#8A6B52', stairs:'#CFC6B2' };
  const sx = 376 / 120, fh = 15; const x0 = 12 + 34 * sx, yG = 24 + 8 + 14 * fh - 0;
  let s = `<svg width="400" height="216" viewBox="0 0 400 216"><defs><pattern id="mp1" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)"><path d="M0 0v6" stroke="#000" stroke-opacity=".35" stroke-width="2"/></pattern><pattern id="mp2" width="5" height="5" patternUnits="userSpaceOnUse"><circle cx="2.5" cy="2.5" r="1" fill="#000" fill-opacity=".4"/></pattern><pattern id="mp3" width="5" height="4" patternUnits="userSpaceOnUse"><path d="M0 2h5" stroke="#000" stroke-opacity=".35"/></pattern></defs>
  <rect width="400" height="216" fill="${k.world.sky2}"/><rect y="168" width="400" height="48" fill="${k.world.soil}"/><rect y="164" width="400" height="5" fill="${k.world.ground}"/>`;
  const pat = { off:'mp1', apt:'mp2', snack:'mp1', sgl:'mp3', dbl:'mp3', pent:'mp3', clean:'mp2', cons:'mp1' };
  for (let f = 9; f >= -1; f--) {
    const y = 164 - (f + 1) * 14 + 0, [l, r] = FL[f]; let x = 12 + 34 * sx;
    for (const [t, w] of [...l, ['lift', 4], ...r]) { const ww = w * sx; if (t === 'lift') s += `<rect x="${x}" y="${y}" width="${ww}" height="13" fill="#2F3541"/>`; else s += `<rect x="${x}" y="${y}" width="${ww}" height="13" fill="${tc[t]}" stroke="#2A303B" stroke-width=".6"/>` + (pat[t] ? `<rect x="${x}" y="${y}" width="${ww}" height="13" fill="url(#${pat[t]})"/>` : ''); x += ww; }
  }
  s += `<rect x="${12 + 23.5 * sx}" y="12" width="${75 * sx}" height="${13.4 * 14}" fill="none" stroke="#F2B33D" stroke-width="2.5"/><rect x="${12 + 23.5 * sx}" y="12" width="${75 * sx}" height="${13.4 * 14}" fill="#F2B33D" fill-opacity=".08"/>`;
  s += `<path d="M${x0 + 50} ${164 - 5 * 14 - 2}l5 9h-10z" fill="#D9534F" stroke="#2A303B" stroke-width=".8" transform="translate(-20 0)"/><path d="M${x0 + 120} ${164 - 9 * 14 + 2}l5 5-5 5-5-5z" fill="#D9534F" stroke="#2A303B" stroke-width=".8" transform="translate(-4 4)"/>`;
  return s + '</svg>';
}
function minimapPanel(wr, k) {
  return `<div class="a pnl tx" style="left:1520px;top:840px;width:400px;height:240px;overflow:hidden;padding:0;z-index:2"><div class="row sb" style="height:24px;padding:0 8px;background:var(--sd);color:var(--inv)"><span class="b" style="font-size:14px;letter-spacing:.04em;text-transform:uppercase">Overview</span><span class="row g8 cap">${icon('overlays', 14, { sw: 8 })}None ${icon('cdown', 12, { sw: 9 })}</span></div><div style="width:396px;height:212px;overflow:hidden">${minimap(wr, k)}</div></div>`;
}
module.exports = { css, topbar, feed, toolstrip, floornav, toast, minimapPanel, money, hexA };
