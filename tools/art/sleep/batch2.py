"""QA by default. Pass the generator folder to assemble the fourteen sheets."""
from batch1 import HERE, ROOT, PEOPLE, Image, ImageDraw, ImageFont, np, path, rows
import sys
from pathlib import Path

names = [f'var{i:02}' for i in range(1,13)] + ['guest_luggage1','guest_luggage2']
heights = [32,31,33,34,36,34,31,34,32,38,34,31,32,34]
profile = Image.open(path(1,1)).info['icc_profile']
board = Image.new('RGB',(1470,14*150+50),'#81858A')
draw = ImageDraw.Draw(board)
font = ImageFont.load_default(size=17)
for x,title in [(12,'AR-023'),(130,'Reference'),(300,'1x'),(670,'3x')]:
    draw.text((x,12),title,font=font)
for i,(name,h) in enumerate(zip(names,heights)):
    dest = PEOPLE/f'char_{name}_sleep_sheet_160x64.png'
    if len(sys.argv)>1:
        file = (HERE/'batch2_sources.txt').read_text().splitlines()[i]
        if file=='pending':
            continue
        sheet = Image.new('RGBA',(320,64))
        for f,part in enumerate(rows(Path(sys.argv[1])/file)):
            sprite = part.resize((112,h),Image.Resampling.LANCZOS)
            sheet.paste(sprite,(160*f+46,64-h))
        sheet.save(dest,icc_profile=profile)
    im = Image.open(dest)
    assert im.size==(320,64) and im.mode=='RGBA' and im.info['icc_profile']==profile
    y = 44+i*150
    draw.text((10,y+60),name,font=font)
    ref = Image.open(PEOPLE/f'char_{name}_sheet_96x128.png').crop((0,0,96,128))
    board.paste(ref,(125,y+5),ref)
    board.paste(im,(190,y+68),im)
    zoom = im.crop((0,20,320,64)).resize((960,132),Image.Resampling.NEAREST)
    board.paste(zoom,(510,y),zoom)
    tops = []
    for x in (0,160):
        a = np.asarray(im)[:,x:x+160,3]
        l,t,r,b = Image.fromarray(a>=128).getbbox()
        assert b==64 and 157<=r<=158 and 110<=r-l<=112, (name,l,t,r,b)
        assert not a[:24].any() and not a[:,:46].any() and not a[:,158:].any()
        tops.append(np.argmax(a[:,84:105]>=128,axis=0))
    lift = tops[0]-tops[1]
    print(name,l,t,r,b,'lift',lift.max(), 'mean',round(lift.mean(),2))
    if len(sys.argv)==1:
        assert 1<=lift.max()<=5 and lift.mean()>0
board.save(ROOT/'production/qa/evidence/sleep_batch2_check.png')
