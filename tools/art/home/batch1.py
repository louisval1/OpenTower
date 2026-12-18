"""Run from repo root. Pass the imagegen session directory to repack, omit to verify."""
from pathlib import Path
import sys
import numpy as np
from PIL import Image

sources = {"12":"3e0735f7","13":"be704285","21":"2002f6ed","22":"556f0174","23":"b01d84c1","31":"7f0321af","32":"84805f4b","33":"fe33dcae","41":"a98b5931","42":"5e117833","43":"1bdedcce"}
people = Path("assets/sprites/glossy/people")
preview = Image.new("RGB", (1152, 1536), "#909090")


def pack(key, path):
    raw = Image.open(next(Path(sys.argv[1]).glob(f"exec-{sources[key]}*.png")))
    assert raw.mode == "RGBA" and raw.size == (1254, 1254)
    sheet = Image.new("RGBA", (1152, 128))
    for i in range(12):
        row, col = divmod(i, 4)
        # Leave extra space at the right of the pouring and sweeping poses.
        xs = [0, 330, 627, 962, 1254]
        ys = [0, 430, 850, 1254]
        crop = raw.crop((xs[col], ys[row], xs[col+1], ys[row+1]))
        # Locate the silhouette without letting faint background noise set the bounds.
        box = crop.getchannel("A").point(lambda a: 255 if a >= 16 else 0).getbbox()
        l, t, r, b = box
        assert 0 < l < r < crop.width and 0 < t < b < crop.height, (key, i, box)
        width = min(92, round(112*(r-l)/(b-t)))
        sprite = crop.crop(box).resize((width, 112), Image.Resampling.LANCZOS)
        pixels = np.asarray(sprite)[97:108].astype(int)
        shoes = (pixels[:,:,3] > 140) & (pixels[:,:,:3].max(2) < 130) & (np.ptp(pixels[:,:,:3],2) < 35)
        center = np.where(shoes)[1].mean()
        target = (29 if key[0] == "2" else 37) if row == 1 else 48
        x = max(2, min(94-width, round(target-center)))
        sheet.paste(sprite, (96*i+x, 12))
    sheet.save(path)


for n, key in enumerate(sorted(["11", *sources])):
    stem = f"char_body{key[0]}_cw{key[1]}"
    path = people / f"{stem}_home_sheet_96x128.png"
    if key != "11" and len(sys.argv) > 1:
        pack(key, path)
    ref = Image.open(people / f"{stem}_sheet_96x128.png").crop((0,0,96,128))
    _, top, _, base = ref.getbbox()
    sheet = Image.open(path)
    assert sheet.size == (1152,128) and sheet.mode == "RGBA"
    heights = []
    for i in range(12):
        cell = sheet.crop((96*i,0,96*i+96,128))
        l,t,r,b = cell.getbbox()
        assert 0 < l < r < 96 and t > 0 and b == 124, (key,i,cell.getbbox())
        assert abs(b-t-(base-top)) <= 2, (key,i,ref.getbbox())
        heights.append(b-t)
    print(key, base-top, min(heights), max(heights), "baseline 124, clear edges")
    preview.paste(sheet,(0,n*128),sheet)
preview.save("production/qa/evidence/home_batch1_check.png")
