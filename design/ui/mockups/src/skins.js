// Skin token tables. Neutral = visual-direction sections 1-9; others = section 10.
// Fonts are open/offline stand-ins for the suggested faces (see report).
const base = {
  name:'neutral', ink:'#1F2530', inv:'#F4EFE6', s1:'#E9E1D3', s2:'#DCD2C0', sd:'#3B4250', sd2:'#2F3541', frame:'#2A303B',
  amber:'#F2B33D', info:'#4F8FBF', good:'#3E8E5A', warn:'#D99A1E', alert:'#D9534F', lock:'#8A8F99', locktxt:'#5E636D',
  fpos:'#2F7D4F', fneg:'#B8332F', flow:'#C98512', r:8, fw:2, scrim:'rgba(30,42,63,.5)',
  st:['#4FA3A5','#7DB35A','#E3C13B','#E8862E','#D9534F'],
  fd:"'Inter Display','Inter',sans-serif", ft:"'Inter',sans-serif", dw:700, dtt:'none', dls:'0', lbl_up:false,
  shadow:'0 2px 0 rgba(0,0,0,.18)', shadow2:'0 6px 0 rgba(0,0,0,.2), 0 14px 40px rgba(0,0,0,.35)',
  icfill:'rgba(79,143,191,.22)', swm:1,
  dockOpacity:.92, tex:'none', css:'',
  world:{ sky1:'#9CC9E8', sky2:'#DCEEF7', far1:'#B7CBDB', far2:'#98B2C6', ground:'#7C8A74', street:'#4B5160', soil:'#8A6B52', soil2:'#6F5440',
    slab:'#3B4250', line:'#2A303B', lw:1.2, wo:'#D8E2EA', wa:'#F0E3CC', ws:'#E2B79B', wh:'#E7DEEF', wc:'#CFE0DC', wl:'#EFE8DA', wv:'#CFCBC2', wb:'#B8B3A9',
    f1:'#B5654A', f2:'#5E7A94', f3:'#F2B33D', leaf:'#5FA36A', glass:'#BFE0F2', lit:'#FFE9A8', shaft:'#2F3541', car:'#E9E1D3', skin:'#E8C4A0', fx:'' }
};
const S = {};
S.neutral = base;
const mk = (n, o) => (S[n] = Object.assign({}, base, o, { name:n, world:Object.assign({}, base.world, o.world || {}) }));

mk('gouache', {
  ink:'#3A2E2A', inv:'#F6EBD3', s1:'#EFE4CE', s2:'#E3D4B6', sd:'#3A4660', sd2:'#2E384F', frame:'#6B4E3D',
  amber:'#E3A92F', info:'#4E86B0', good:'#4E8A55', warn:'#D69A28', alert:'#D8503B', lock:'#9A9186', locktxt:'#6B5F52',
  fpos:'#4E8A55', fneg:'#B8402F', flow:'#B97B14', r:12, fw:3, scrim:'rgba(58,46,42,.45)',
  st:['#5C9C9A','#8DB064','#E0BE45','#E08A3C','#D8503B'],
  fd:"'Caladea','Liberation Serif',serif", ft:"'Carlito','Inter',sans-serif", dw:700, swm:1.15,
  shadow:'0 4px 6px rgba(80,50,30,.20)', shadow2:'0 8px 18px rgba(80,50,30,.30)', icfill:'rgba(227,169,47,.40)',
  tex:"url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='300' height='300'%3E%3Cfilter id='n'%3E%3CfeTurbulence type='fractalNoise' baseFrequency='.9' numOctaves='3' seed='4'/%3E%3CfeColorMatrix values='0 0 0 0 .35 0 0 0 0 .25 0 0 0 0 .15 0 0 0 .9 -.28'/%3E%3C/filter%3E%3Crect width='300' height='300' filter='url(%23n)'/%3E%3C/svg%3E\")",
  world:{ sky1:'#A9C9D8', sky2:'#F1E2C2', far1:'#B8C3C4', far2:'#9FAFB4', ground:'#7F9A6A', street:'#5B5560', soil:'#9A6E4E', soil2:'#7B5A40',
    slab:'#4A5470', line:'#5A4033', lw:2.2, wo:'#CBD9DA', wa:'#F2DCB8', ws:'#DDA886', wh:'#DCCFE0', wc:'#BCD3C2', wl:'#EBDDBD', wv:'#D4C9B4', wb:'#B9AB95',
    f1:'#B35A3F', f2:'#4E86B0', f3:'#E3A92F', leaf:'#6A9A58', glass:'#C4DEE2', lit:'#FBE3A0', shaft:'#3A4660', car:'#EFE4CE', skin:'#E6B793', fx:'gouache' }
});
mk('gloss', {
  ink:'#14202F', inv:'#F4F8FD', s1:'#EEF2F7', s2:'#DDE5EF', sd:'#2B3A55', sd2:'#1B2638', frame:'#16233A',
  amber:'#FFB81F', info:'#2F8BFF', good:'#2DB36B', warn:'#F5A312', alert:'#F0443B', lock:'#9AA6B8', locktxt:'#5B6678',
  fpos:'#1F9657', fneg:'#D3302A', flow:'#C47F00', r:10, fw:2, scrim:'rgba(20,32,47,.55)',
  st:['#38AFC0','#5CC070','#EDCB2F','#F58A25','#F0443B'], dockOpacity:.85,
  fd:"'Inter Display','Inter',sans-serif", ft:"'Inter',sans-serif", dw:700, shadow:'0 3px 8px rgba(10,20,40,.25)', shadow2:'0 10px 30px rgba(10,20,40,.4)',
  icfill:'rgba(47,139,255,.22)',
  world:{ sky1:'#4FA0F0', sky2:'#CDE8FF', far1:'#A9C6E6', far2:'#7FA8D6', ground:'#58B07E', street:'#2F3A4C', soil:'#7B6A5C', soil2:'#5E5046',
    slab:'#2B3A55', line:'#1B2638', lw:1.1, wo:'#DCE9F7', wa:'#FBEBD2', ws:'#F2B995', wh:'#E6E1FA', wc:'#CDEBE6', wl:'#F1F4F8', wv:'#D5DCE6', wb:'#B5BFCE',
    f1:'#E0684C', f2:'#2F8BFF', f3:'#FFB81F', leaf:'#3FBF7A', glass:'#BDE4FF', lit:'#FFF0B0', shaft:'#1B2638', car:'#EEF2F7', skin:'#F0C8A5', fx:'gloss' }
});
mk('diorama', {
  ink:'#2A2622', inv:'#F6EEDD', s1:'#E8DCC6', s2:'#D8CAAD', sd:'#4A4A66', sd2:'#3A3A52', frame:'#2A2622',
  amber:'#EDB040', info:'#4F7FA8', good:'#4F8F5C', warn:'#D9A030', alert:'#CF4B3E', lock:'#948C80', locktxt:'#5E574D',
  fpos:'#3E7B4A', fneg:'#A8382E', flow:'#B07814', r:6, fw:3, scrim:'rgba(40,36,60,.55)',
  st:['#5A9C9E','#7FAE5E','#E0BC3E','#DE8433','#CF4B3E'],
  fd:"'DejaVu Serif','Bitstream Charter',serif", ft:"'Carlito','Inter',sans-serif", dw:700, dls:'.01em',
  shadow:'3px 4px 0 rgba(30,26,50,.25), 5px 8px 10px rgba(30,26,50,.3)', shadow2:'6px 8px 0 rgba(30,26,50,.25), 12px 20px 30px rgba(20,16,40,.45)',
  icfill:'rgba(237,176,64,.35)',
  tex:"url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='200' height='200'%3E%3Cfilter id='n'%3E%3CfeTurbulence type='fractalNoise' baseFrequency='1.4' numOctaves='2' seed='9'/%3E%3CfeColorMatrix values='0 0 0 0 .2 0 0 0 0 .15 0 0 0 0 .1 0 0 0 .8 -.3'/%3E%3C/filter%3E%3Crect width='200' height='200' filter='url(%23n)'/%3E%3C/svg%3E\")",
  world:{ sky1:'#2D3E66', sky2:'#E9B77E', far1:'#4C5478', far2:'#3A4166', ground:'#4D6648', street:'#2C2B3A', soil:'#6D5642', soil2:'#4E3D30',
    slab:'#3A3A52', line:'#201C24', lw:1.6, wo:'#D0CFC4', wa:'#EFD3A6', ws:'#D89A72', wh:'#D8C6D4', wc:'#B7CBC2', wl:'#E6D6B4', wv:'#B5A98F', wb:'#8E8574',
    f1:'#B5654A', f2:'#4F7FA8', f3:'#EDB040', leaf:'#5E9A5A', glass:'#F7D58E', lit:'#FFD27A', shaft:'#26263A', car:'#E8DCC6', skin:'#E4B58E', fx:'diorama' }
});
mk('inkwash', {
  ink:'#1E1D1B', inv:'#F2EEE4', s1:'#F2EEE4', s2:'#E6E0D2', sd:'#34322F', sd2:'#262522', frame:'#1E1D1B',
  amber:'#C99A3A', info:'#3B4D6B', good:'#3F5E4E', warn:'#B98628', alert:'#C8372D', lock:'#9C9A94', locktxt:'#5A5A57',
  fpos:'#3F5E4E', fneg:'#C8372D', flow:'#9A6F12', r:2, fw:1.5, scrim:'rgba(30,29,27,.4)',
  st:['#9C9A94','#8A9A8E','#B5A57A','#B87A4A','#C8372D'], dockOpacity:.9,
  fd:"'Caladea','Liberation Serif',serif", ft:"'Bitstream Charter','Caladea',serif", dw:400, swm:.75,
  shadow:'none', shadow2:'0 14px 40px rgba(30,29,27,.25)', icfill:'rgba(30,29,27,.06)',
  tex:"url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='300' height='300'%3E%3Cfilter id='n'%3E%3CfeTurbulence type='fractalNoise' baseFrequency='.55' numOctaves='4' seed='2'/%3E%3CfeColorMatrix values='0 0 0 0 .3 0 0 0 0 .28 0 0 0 0 .22 0 0 0 .9 -.3'/%3E%3C/filter%3E%3Crect width='300' height='300' filter='url(%23n)'/%3E%3C/svg%3E\")",
  world:{ sky1:'#E4E0D4', sky2:'#F6F3EA', far1:'#D2CFC5', far2:'#B5B2A8', ground:'#CFCBBE', street:'#8F8D86', soil:'#C9C2B0', soil2:'#B0A892',
    slab:'#2B2A28', line:'#1E1D1B', lw:1.5, wo:'#ECE8DC', wa:'#EFE6D2', ws:'#E5D2B8', wh:'#E7E3DA', wc:'#E0E4DB', wl:'#F0EDE3', wv:'#E0DCD0', wb:'#CFC9BA',
    f1:'#5A5A57', f2:'#3B4D6B', f3:'#C99A3A', leaf:'#7A8C7A', glass:'#F8F6EF', lit:'#F2DFA6', shaft:'#4A4945', car:'#F2EEE4', skin:'#E6D5BE', fx:'ink' }
});
mk('midcentury', {
  ink:'#232A33', inv:'#F1E8D4', s1:'#F1E8D4', s2:'#E4D8BC', sd:'#2B7A78', sd2:'#1F5E5C', frame:'#232A33',
  amber:'#E0A82E', info:'#8FB8C9', good:'#7D8F3F', warn:'#E0A82E', alert:'#D9482F', lock:'#9B9684', locktxt:'#5F5A4A',
  fpos:'#5F7228', fneg:'#C23A22', flow:'#A87410', r:2, fw:3, scrim:'rgba(35,42,51,.55)', lbl_up:true,
  st:['#2B7A78','#7D8F3F','#E0A82E','#E27B2C','#D9482F'], dockOpacity:1,
  fd:"'Inter Display','Inter',sans-serif", ft:"'Liberation Sans','Inter',sans-serif", dw:800, dtt:'uppercase', dls:'.03em',
  shadow:'4px 4px 0 #232A33', shadow2:'8px 8px 0 #232A33', icfill:'rgba(224,168,46,.55)',
  world:{ sky1:'#8FB8C9', sky2:'#F1E8D4', far1:'#2B7A78', far2:'#1F5E5C', ground:'#7D8F3F', street:'#232A33', soil:'#C9873F', soil2:'#A86A2C',
    slab:'#232A33', line:'#232A33', lw:2.6, wo:'#C8DDE3', wa:'#F4D9A0', ws:'#E8A27E', wh:'#E5CDB0', wc:'#BBD6A8', wl:'#F1E8D4', wv:'#DDD3B6', wb:'#B8AD90',
    f1:'#D9482F', f2:'#2B7A78', f3:'#E0A82E', leaf:'#7D8F3F', glass:'#8FB8C9', lit:'#F6D77C', shaft:'#232A33', car:'#F1E8D4', skin:'#E8B88F', fx:'mid' }
});
module.exports = S;
