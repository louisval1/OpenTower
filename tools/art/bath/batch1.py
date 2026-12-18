"""Run with generated image directory to pack, without arguments to check only."""
import sys
from pathlib import Path
import shutil
import numpy as np
from PIL import Image, PngImagePlugin

root = Path(__file__).resolve().parents[3]
people = root / 'assets/sprites/glossy/people'
profile = PngImagePlugin.PngInfo()
profile.add(b'sRGB', bytes([0]))


def path(b, c):
    return people / f'char_body{b}_cw{c}_bath_sheet_96x128.png'


def pack(b, prefix, crowns):
    source = Image.open(next(Path(sys.argv[1]).glob('exec-' + prefix + '*.png')))
    assert source.size == (1536, 1024) and source.mode == 'RGBA'
    out = Image.new('RGBA', (768, 128))
    for n, crown in enumerate(crowns):
        x, y = n % 4 * 384, n // 4 * 512
        raw = source.crop((x, y, x + 384, y + 512))
        a = np.asarray(raw)[:, :, 3] >= 128
        bottom = np.where(a)[0].max().item() + 1
        feet = np.where(a[bottom-35:bottom])[1]
        center = int((feet.min() + feet.max()) / 2)
        scale = 112 / (bottom - crown)
        half = round(46 / scale)
        top = bottom - round(123 / scale)
        crop = raw.crop((center-half, top, center+half, bottom))
        frame = crop.resize((92, 123), Image.Resampling.LANCZOS)
        out.paste(frame, (96*n+2, 1))
    out.save(path(b, 1), pnginfo=profile)


if len(sys.argv) > 1:
    # Hairline at the crown, excluding water, head towel and comb.
    pack(2, 'cbf1ddfb', [84,84,89,90,59,59,59,61])
    pack(3, '9e8383a8', [42,41,41,42,29,29,29,29])
    pack(4, '7322d4b5', [55,55,57,59,55,55,55,53])
    for body in range(1, 5):
        for cw in (2, 3):
            shutil.copyfile(path(body, 1), path(body, cw))

# Body-major, then cw1..3. Each row shows native and 3x side by side.
proof = Image.new('RGB', (3136, 12*400), '#808080')
for row in range(12):
    b, c = row//3+1, row%3+1
    f = path(b, c)
    assert f.read_bytes() == path(b, 1).read_bytes()
    sheet = Image.open(f)
    assert sheet.size == (768, 128) and sheet.mode == 'RGBA'
    heights = []
    for n, cell in enumerate(np.split(np.asarray(sheet), 8, axis=1)):
        r, g, blue, alpha = cell.astype(int).transpose(2, 0, 1)
        assert not alpha[:, [0,-1]].any() and not alpha[[0,-1]].any()
        solid = alpha >= 128
        assert np.where(solid)[0].max()+1 == 124
        # Ignore cyan comb and water, allow specular and white fabric.
        figure = solid & (blue <= r+10)
        h = 124-int(np.where(figure)[0].min())
        assert 110 <= h <= 114, (b,c,n,h)
        heights.append(h)
        assert (solid & (blue > r+35))[:22].any() == (n < 2 or n == 7)
    print(f.name, heights)
    for x, zoom in [(16,1),(816,3)]:
        tile = sheet.resize((768*zoom,128*zoom), Image.Resampling.NEAREST)
        proof.paste(tile,(x,row*400+200-64*zoom),tile)
proof.save(root/'production/qa/evidence/bath_batch1_check.png', pnginfo=profile)
