"""Gerçekçi, dikeyde kesintisiz tekrarlanan derin uzay dokusu üretir -> asset/space/deep_space.png
(toz bulutları + Samanyolu bandı + yıldız alanı). Kullanım: python tools/gen_space_bg.py"""
import numpy as np, os
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

W, H = 1280, 2048
rng = np.random.default_rng(2026)
OUT = os.path.join(os.path.dirname(__file__), "..", "asset", "space", "deep_space.png")


def fbm(scales, weights, seed):
    r = np.random.default_rng(seed)
    out = np.zeros((H, W))
    for s, w in zip(scales, weights):
        n = gaussian_filter(r.standard_normal((H, W)), s, mode="wrap")
        out += w * n / (n.std() + 1e-9)
    out = (out - out.min()) / (out.max() - out.min())
    return out


def warp(f, amt, seed):
    dx = fbm([60, 20], [1, 0.5], seed) - 0.5
    dy = fbm([60, 20], [1, 0.5], seed + 1) - 0.5
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    return map_coordinates(f, [(yy + dy * amt) % H, (xx + dx * amt) % W], order=1, mode="wrap")


img = np.zeros((H, W, 3))

# 1) Toz / bulutsu: çok soluk, ince yapılı
dust = warp(fbm([140, 60, 25, 10], [1, 0.6, 0.35, 0.15], 10), 160, 20)
dust = np.clip((dust - 0.45) / 0.55, 0, 1) ** 2.2
hue = fbm([220, 90], [1, 0.4], 30)
c1 = np.array([0.20, 0.28, 0.62])   # mavi
c2 = np.array([0.55, 0.22, 0.42])   # mor-pembe
c3 = np.array([0.62, 0.38, 0.22])   # turuncu toz
col = c1 * (1 - hue[..., None]) + c2 * hue[..., None]
col = col * 0.8 + c3 * (fbm([100, 30], [1, 0.5], 40)[..., None] > 0.7) * 0.25
img += col * dust[..., None] * 0.42

# 2) Samanyolu bandı (çapraz, dikeyde periyodik)
yy, xx = np.mgrid[0:H, 0:W].astype(float)
slope = -0.45
d = ((yy - 700 - slope * xx + H / 2) % H) - H / 2
band = np.exp(-(d / 230) ** 2)
core = np.exp(-(d / 90) ** 2)
mw = warp(fbm([50, 20, 8], [1, 0.6, 0.3], 50), 60, 60)
glow = band * (0.35 + 0.65 * mw) * 0.16 + core * mw * 0.12
img += np.array([0.95, 0.88, 0.78]) * glow[..., None]
lanes = np.clip((warp(fbm([35, 12], [1, 0.5], 70), 50, 80) - 0.55) / 0.3, 0, 1)
img *= 1 - (lanes * band * 0.75)[..., None]

# 3) Yıldızlar: güç yasası parlaklık, bantta daha yoğun
def add_stars(n, bmin, bmax, alpha_pow, density=None, sigma=0.0):
    ys = rng.random(n) * H; xs = rng.random(n) * W
    if density is not None:
        keep = rng.random(n) < density[ys.astype(int), xs.astype(int)]
        ys, xs = ys[keep], xs[keep]
    b = bmin + (bmax - bmin) * rng.random(len(ys)) ** alpha_pow
    t = rng.random(len(ys))
    tint = np.where(t[:, None] < 0.15, [0.75, 0.85, 1.0], np.where(t[:, None] > 0.9, [1.0, 0.85, 0.65], [1, 1, 1]))
    layer = np.zeros((H, W, 3))
    yi, xi = ys.astype(int) % H, xs.astype(int) % W
    np.add.at(layer, (yi, xi), tint * b[:, None])
    if sigma > 0:
        for ch in range(3):
            layer[..., ch] = gaussian_filter(layer[..., ch], sigma, mode="wrap") * (2 * np.pi * sigma * sigma) ** 0.5
    return layer

img += add_stars(60000, 0.05, 0.5, 4.0, density=0.35 + band * 0.65)          # sönük toz yıldızlar
img += add_stars(5000, 0.3, 1.0, 3.0)                                        # normal yıldızlar
big = add_stars(220, 0.8, 2.2, 2.0, sigma=1.1)                               # parlak, hafif yumuşak
img += big
halo = gaussian_filter(big.sum(-1), 6, mode="wrap")
img += np.array([0.6, 0.7, 1.0]) * halo[..., None] * 0.5

img = 1 - np.exp(-img * 1.6)            # tonemap: patlamasın
Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGB").save(OUT, optimize=True)
print("ok", OUT)
