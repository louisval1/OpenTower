"""AR-028: recolour hotel_double and penthouse glow masks to warm white-yellow.
Lamp light: ramp halo #FFD27A -> core #FFF4D6 by intensity (brightness kept).
Penthouse window pane: flat fill replaced by #FFF1D0 at ~30% with a soft vertical falloff.
Run from repo root: python -I tools/art/hotel_glow/recolour.py"""
import glob, numpy as np
from PIL import Image, ImageFilter
R = "assets/sprites/glossy/rooms/"
HALO = np.array([0xFF, 0xD2, 0x7A], float); CORE = np.array([0xFF, 0xF4, 0xD6], float)
PANE = np.array([0xFF, 0xF1, 0xD0], float)

def ramp(t):
    s = np.clip((t - 0.35) / 0.55, 0, 1); s = s * s * (3 - 2 * s)
    return (HALO + (CORE - HALO) * s[..., None]) * t[..., None]

def recolour(path, pane):
    im = Image.open(path); mode = im.mode
    a = np.array(im).astype(float); rgb = a[..., :3]
    t = rgb.max(2) / 255.0
    out = ramp(t)
    if pane:
        core = Image.fromarray((t > 0.5).astype(np.uint8) * 255).filter(ImageFilter.MinFilter(21))
        core = np.array(core) > 0
        yy, xx = np.where(core)  # bbox of the big pane core (sconces and shelves are too small to survive)
        m = np.zeros(t.shape, bool)
        m[yy.min():yy.max() + 1, xx.min() - 10:xx.max() + 11] = True
        m[max(0, yy.min() - 10):yy.max() + 11, xx.min() - 10:xx.max() + 11] = True
        m &= t > 0.2
        ys = np.where(m.any(1))[0]
        if len(ys):
            y0, y1 = ys.min(), ys.max()
            g = 1.0 - 0.55 * (np.arange(a.shape[0]) - y0) / max(1, y1 - y0)
            g = np.clip(g, 0.35, 1.0)[:, None]
            cov = np.clip(t / t[m].max(), 0, 1)
            pane_c = PANE[None, None, :] * (0.30 * g * cov)[..., None]
            out = np.where(m[..., None], pane_c, out)
    a[..., :3] = np.clip(out, 0, 255)
    Image.fromarray(a.round().astype(np.uint8), mode).save(path)

for f in sorted(glob.glob(R + "env_hotel_double_l2p*_384*_glow*.png")):
    recolour(f, False)
for f in sorted(glob.glob(R + "env_penthouse_l3p*_640*_glow.png")):
    recolour(f, True)
