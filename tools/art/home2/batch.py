"""From repo root: python tools/art/home2/batch.py [directory with 21.png etc generated grids]
Without an argument verify existing sheets and rebuild the grey contact sheet.
"""
from pathlib import Path
import sys
import numpy as np
from PIL import Image

people = Path("assets/sprites/glossy/people")
work = Path("tmp/home2")
keys = [b+c for b in "1234" for c in "123"]
seats = {6:80, 7:83, 18:86, 19:88}


def frame(im, i):
    return im.crop((96*i, 0, 96*i+96, 128))


def references():
    (work/"refs").mkdir(parents=True, exist_ok=True)
    for k in keys:
        name = f"char_body{k[0]}_cw{k[1]}"
        frame(Image.open(people/f"{name}_sheet_96x128.png"), 0).resize((288,384)).save(work/"refs"/f"{k}.png")
    pilot = Image.open(people/"char_body1_cw1_home2_sheet_96x128.png")
    grid = Image.new("RGBA", (768,1280))
    for i in range(20):
        grid.paste(frame(pilot,i).resize((192,256)), (i%4*192,i//4*256))
    grid.save(work/"grid.png")


def cuts(profile, count):
    step = len(profile)/count
    edges = [0]
    for i in range(1,count):
        gap = [j for j in range(round(step*(i-.2)),round(step*(i+.2))) if not profile[j]]
        assert gap, (count,i)
        edges.append(min(gap,key=lambda j:abs(j-i*step)))
    return edges+[len(profile)]


def pack(path, height, tv_row=None):
    im = Image.open(path)
    # Locate crop rectangles ignoring very faint alpha noise. Preserve original RGBA inside.
    solid = np.asarray(im.getchannel("A")) >= 16
    assert not (solid[[0,-1]].any() or solid[:,[0,-1]].any()), path
    out = Image.new("RGBA",(1920,128))
    ys = cuts(solid.any(axis=1),5 if tv_row is None else 3)
    for row,(t,b) in enumerate(zip(ys,ys[1:])):
        if tv_row is not None and row != tv_row:
            continue
        xs = cuts(solid[t:b].any(axis=0),4 if tv_row is None else 2)
        for col,(l,r) in enumerate(zip(xs,xs[1:])):
            i = (4*row if tv_row is None else 6)+col
            y,x = np.where(solid[t:b,l:r])
            sprite = im.crop((l+x.min(),t+y.min(),l+x.max()+1,t+y.max()+1))
            h = seats.get(i,height)
            w = min(90, round(sprite.width*h/sprite.height))
            assert 32 <= w <= 90, (path,i,w)
            out.paste(sprite.resize((w,h),Image.Resampling.LANCZOS),(96*i+(96-w)//2,124-h))
    return out


def check(sheet, height):
    assert sheet.size == (1920,128) and sheet.mode == "RGBA"
    for i in range(20):
        a = np.asarray(frame(sheet,i).getchannel("A"))
        l,t,r,b = frame(sheet,i).getbbox()
        assert l>0 and r<96 and t>0 and b==124 and a[123].max()>64, (i,l,t,r,b)
        assert abs(b-t-seats.get(i,height))<=2, (i,b-t)
        if i in seats:
            red,green,blue,alpha = np.asarray(frame(sheet,i),int)[123].T
            assert ((red>green+40)&(red>blue+40)&(alpha>50)).any(), i


if __name__ == "__main__":
    if sys.argv[1:] == ["refs"]:
        references()
        sys.exit()
    preview = Image.new("RGB",(1920,1536),"#888888")
    for row,k in enumerate(keys):
        name = f"char_body{k[0]}_cw{k[1]}"
        target = people/f"{name}_home2_sheet_96x128.png"
        _,top,_,base = frame(Image.open(people/f"{name}_sheet_96x128.png"),0).getbbox()
        if len(sys.argv)>1 and k!="11":
            sheet = pack(Path(sys.argv[1])/f"{k}.png",base-top)
            if k[0]=="4":
                tv = pack(Path(sys.argv[1])/"seats.png",base-top,int(k[1])-1)
                sheet.paste(tv.crop((576,0,768,128)),(576,0))
            check(sheet,base-top)
            sheet.save(target)
        sheet = Image.open(target)
        check(sheet,base-top)
        preview.paste(sheet,(0,row*128),sheet)
        print(name,base-top,"OK")
    preview.save("production/qa/evidence/home2_batch1_check.png")
