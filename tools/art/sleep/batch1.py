"""Run with no arguments for QA, or pass the built-in generator output folder to rebuild."""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
PEOPLE = ROOT / 'assets/sprites/glossy/people'
SOURCES = json.loads((HERE / 'sources.json').read_text())


def path(body, cw):
    return PEOPLE / f'char_body{body}_cw{cw}_sleep_sheet_160x64.png'


def rows(source):
    im = Image.open(source).convert('RGBA')
    for f in range(2):
        part = im.crop((0, im.height*f//2, im.width, im.height*(f+1)//2))
        yield part.crop(part.getchannel('A').point(lambda a: 255 if a >= 150 else 0).getbbox())


def navy(cell):
    r, g, b, a = np.asarray(cell, dtype=int).transpose(2, 0, 1)
    y, x = np.indices(a.shape)
    return (b-r > 9) & (b-g > 6) & (a > 12) & (x >= 60) & (x < 90) & (y >= 38)


def flatten_sleeve(cell, donor, cw):
    # Crop the generated garment to the navy silhouette. Resize scanlines
    # separately to register curved cuffs without replacing skin or bedding.
    mask = navy(cell)
    r, g, b, a = np.asarray(donor, dtype=int).transpose(2, 0, 1)
    keep = (g-r > 10) & (g-b > 7) if cw == 2 else (r-g > 12) & (b-g > 14)
    keep &= a > 200
    available = np.flatnonzero(keep.sum(axis=1) > 20)
    target = np.flatnonzero(mask.any(axis=1))
    out = cell.convert('RGB')
    for y, k in zip(target, np.linspace(0, len(available)-1, len(target)).round().astype(int)):
        sy = int(available[k])
        xs = np.flatnonzero(keep[sy])
        xs = max(np.split(xs, np.flatnonzero(np.diff(xs) > 1)+1), key=len)
        strip = donor.crop((int(xs[0]), sy, int(xs[-1])+1, sy+1))
        dest = np.flatnonzero(mask[y])
        left, right = int(dest[0]), int(dest[-1])+1
        clip = Image.fromarray(mask[y:y+1, left:right])
        out.paste(strip.resize((right-left, 1), Image.Resampling.LANCZOS).convert('RGB'),
                  (left, int(y)), clip)
    out.putalpha(cell.getchannel('A'))
    return out


def build(folder):
    profile = Image.open(path(1, 1)).info['icc_profile']
    for key, file in SOURCES.items():
        body, cw = map(int, key)
        sheet = Image.new('RGBA', (320, 64))
        for f, donor in enumerate(rows(folder / file)):
            x = f*160
            if cw == 1:
                height = {2: 32, 3: 35, 4: 29}[body]
                sheet.paste(donor.resize((112, height), Image.Resampling.LANCZOS),
                            (x+46, 64-height))
            else:
                base = Image.open(path(body, 1)).crop((x, 0, x+160, 64))
                sheet.paste(flatten_sleeve(base, donor, cw), (x, 0))
        sheet.save(path(body, cw), icc_profile=profile)


def check():
    board = Image.new('RGB', (1430, 12*150+50), '#81858A')
    draw = ImageDraw.Draw(board)
    font = ImageFont.load_default(size=18)
    for x, title in [(16, 'AR-023'), (180, '1x'), (580, '3x')]:
        draw.text((x, 14), title, font=font)
    for body in range(1, 5):
        for cw in range(1, 4):
            im = Image.open(path(body, cw))
            assert im.size == (320, 64) and im.mode == 'RGBA' and im.info.get('icc_profile')
            y = 44 + ((body-1)*3+cw-1)*150
            draw.text((16, y+60), f'Body {body}   cw{cw}', font=font)
            board.paste(im, (120, y+54), im)
            zoom = im.crop((0, 22, 320, 64)).resize((960, 126), Image.Resampling.NEAREST)
            board.paste(zoom, (440, y+4), zoom)
            tops = []
            for x in (0, 160):
                box = (x, 0, x+160, 64)
                cell = im.crop(box)
                base = Image.open(path(body, 1)).crop(box)
                a = np.asarray(cell)[:, :, 3]
                l, t, r, bottom = Image.fromarray(a >= 128).getbbox()
                assert bottom == 64 and 157 <= r <= 159 and 110 <= r-l <= 114
                assert not a[:24].any() and not a[:, :40].any() and not a[:, -1].any()
                assert np.array_equal(a, np.asarray(base)[:, :, 3])
                mask = navy(base)
                assert np.array_equal(np.asarray(cell)[~mask], np.asarray(base)[~mask])
                rgb = np.asarray(cell)[mask, :3].mean(axis=0)
                assert mask.sum() > 90
                assert (rgb.argmax() == 3-cw if cw < 3 else rgb[1] == rgb.min())
                tops.append(np.argmax(a[:, 86:101] >= 128, axis=0))
            print(body, cw, 'lift', (tops[0]-tops[1]).max(), 'shirt', rgb.round())
            assert (tops[0]-tops[1]).max() >= 1
    board.save(ROOT / 'production/qa/evidence/sleep_batch1_check.png')


if __name__ == '__main__':
    if len(sys.argv) == 2:
        build(Path(sys.argv[1]))
    check()
