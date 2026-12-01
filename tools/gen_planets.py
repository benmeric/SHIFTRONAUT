"""Gerçek gezegenlerin pixel art görsellerini üretir -> asset/planets/*.png
Kullanım: python tools/gen_planets.py   (numpy, scipy, pillow gerekir)"""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "asset", "planets")
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
LEVELS = np.array([0.28, 0.5, 0.72, 0.9, 1.05])
LIGHT = np.array([-0.62, -0.5, 0.6]); LIGHT /= np.linalg.norm(LIGHT)


def noise(D, scale, seed):
    r = np.random.default_rng(seed).random((D, D))
    n = gaussian_filter(r, scale, mode="wrap")
    return (n - n.min()) / (n.max() - n.min() + 1e-9)


def sphere(D):
    c = (np.arange(D) + 0.5 - D / 2) / (D / 2)
    x, y = np.meshgrid(c, c)
    r2 = x * x + y * y
    inside = r2 <= 1.0
    z = np.sqrt(np.clip(1 - r2, 0, 1))
    return x, y, z, inside


def shade(base, x, y, z, inside, D, ambient=0.0):
    lam = np.clip(x * LIGHT[0] + y * LIGHT[1] + z * LIGHT[2], 0, 1) * 0.95 + 0.05 + ambient
    yy, xx = np.indices((D, D))
    th = BAYER[yy % 4, xx % 4] - 0.5
    idx = np.clip(np.searchsorted(LEVELS, lam + th * 0.18), 0, len(LEVELS) - 1)
    f = LEVELS[idx]
    rgb = np.clip(base * f[..., None], 0, 1)
    img = np.zeros((D, D, 4))
    img[..., :3] = rgb
    img[..., 3] = inside.astype(float)
    # koyu kenar çizgisi
    rim = inside & ((x * x + y * y) > (1 - 2.2 / D) ** 2)
    img[rim, :3] *= 0.55
    return img


def col(*c):
    return np.array(c, dtype=float)


def mix(a, b, t):
    return a * (1 - t[..., None]) + b * t[..., None]


def save(img, name):
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + ".png"))


def bands(y, x, seed, freq, warp):
    n = noise(len(y), 3, seed)
    return 0.5 + 0.5 * np.sin(y * freq + (n - 0.5) * warp + np.sin(x * 3.0 + seed) * 0.15)


def moon(D=40):
    x, y, z, ins = sphere(D)
    base = np.ones((D, D, 3)) * col(0.74, 0.74, 0.72)
    maria = noise(D, 4, 1) > 0.58
    base[maria] = col(0.52, 0.52, 0.53)
    rng = np.random.default_rng(3)
    for _ in range(9):
        cx, cy, r = rng.uniform(-0.7, 0.7), rng.uniform(-0.7, 0.7), rng.uniform(0.07, 0.17)
        d = np.sqrt((x - cx) ** 2 + (y - cy) ** 2)
        base[d < r] *= 0.78
        base[(d >= r) & (d < r * 1.25)] = np.minimum(base[(d >= r) & (d < r * 1.25)] * 1.12, 1)
    save(shade(base, x, y, z, ins, D), "moon")


def mars(D=48):
    x, y, z, ins = sphere(D)
    n = noise(D, 3, 7)
    base = mix(col(0.86, 0.42, 0.24)[None, None], col(0.58, 0.26, 0.15)[None, None], (n > 0.55).astype(float))
    base = mix(base, col(0.93, 0.6, 0.38)[None, None], (n < 0.3).astype(float) * 0.6)
    cap = (y < -0.82) | ((y > 0.9))
    base[cap] = col(0.96, 0.94, 0.94)
    save(shade(base, x, y, z, ins, D), "mars")


def jupiter(D=110):
    x, y, z, ins = sphere(D)
    b = bands(y, x, 11, 15.0, 1.8)
    pal = [col(0.93, 0.86, 0.72), col(0.82, 0.64, 0.46), col(0.66, 0.46, 0.33), col(0.88, 0.76, 0.6)]
    q = np.clip((b * 3.99).astype(int), 0, 3)
    base = np.zeros((D, D, 3))
    for i, p in enumerate(pal):
        base[q == i] = p
    # Büyük Kırmızı Leke
    spot = ((x - 0.3) / 0.22) ** 2 + ((y - 0.32) / 0.12) ** 2
    base[spot < 1] = col(0.78, 0.36, 0.26)
    base[(spot >= 1) & (spot < 1.5)] = col(0.94, 0.85, 0.72)
    save(shade(base, x, y, z, ins, D), "jupiter")


def ringed(name, D, planet_base_fn, ring_inner, ring_outer, ratio, tilt, ring_cols, ring_alpha):
    W = int(D * ring_outer * 1.05) + 4
    W += W % 2
    pad = (W - D) // 2
    x, y, z, ins = sphere(D)
    planet = shade(planet_base_fn(x, y), x, y, z, ins, D)
    canvas = np.zeros((W, W, 4))
    c = (np.arange(W) + 0.5 - W / 2) / (D / 2)
    X, Y = np.meshgrid(c, c)
    ct, st = np.cos(tilt), np.sin(tilt)
    u = X * ct + Y * st
    v = (-X * st + Y * ct) / ratio
    rr = np.sqrt(u * u + v * v)
    ring = (rr > ring_inner) & (rr < ring_outer)
    k = np.clip(((rr - ring_inner) / (ring_outer - ring_inner) * len(ring_cols)).astype(int), 0, len(ring_cols) - 1)
    ring_rgb = np.array(ring_cols)[k]
    gap = np.abs(rr - (ring_inner + (ring_outer - ring_inner) * 0.62)) < 0.03  # Cassini boşluğu
    back = ring & (v < 0) & ~gap
    front = ring & (v >= 0) & ~gap
    canvas[back, :3] = ring_rgb[back] * 0.85
    canvas[back, 3] = ring_alpha
    # gezegen
    sub = canvas[pad:pad + D, pad:pad + D]
    m = planet[..., 3] > 0
    sub[m] = planet[m]
    # ön halka gezegenin önünde
    canvas[front, :3] = ring_rgb[front]
    canvas[front, 3] = np.maximum(canvas[front, 3], ring_alpha)
    # kırp (boş satırları at)
    rows = np.where(canvas[..., 3].max(axis=1) > 0)[0]
    canvas = canvas[rows.min():rows.max() + 1]
    save(canvas, name)


def saturn():
    def base(x, y):
        b = bands(y, x, 21, 12.0, 0.9)
        return mix(col(0.93, 0.84, 0.6)[None, None], col(0.82, 0.68, 0.45)[None, None], (b > 0.6).astype(float))
    ringed("saturn", 80, base, 1.25, 2.15, 0.3, -0.22,
           [col(0.6, 0.52, 0.4), col(0.86, 0.78, 0.6), col(0.95, 0.88, 0.7), col(0.8, 0.72, 0.56), col(0.68, 0.6, 0.48)], 0.95)


def uranus():
    def base(x, y):
        b = bands(x, y, 31, 6.0, 0.3)  # eksen yatık: dikey bantlar
        return mix(col(0.64, 0.88, 0.9)[None, None], col(0.56, 0.8, 0.86)[None, None], (b > 0.7).astype(float))
    ringed("uranus", 64, base, 1.45, 1.75, 0.22, 1.45, [col(0.55, 0.7, 0.75), col(0.75, 0.88, 0.92)], 0.55)


def neptune(D=60):
    x, y, z, ins = sphere(D)
    b = bands(y, x, 41, 9.0, 1.0)
    base = mix(col(0.24, 0.42, 0.9)[None, None], col(0.33, 0.55, 0.97)[None, None], (b > 0.65).astype(float))
    spot = ((x + 0.25) / 0.2) ** 2 + ((y - 0.2) / 0.11) ** 2
    base[spot < 1] = col(0.13, 0.22, 0.55)
    streak = (np.abs(y - 0.02) < 0.04) & (x > -0.1) & (x < 0.5)
    base[streak] = col(0.85, 0.92, 1.0)
    save(shade(base, x, y, z, ins, D, ambient=0.05), "neptune")


def pluto(D=24):
    x, y, z, ins = sphere(D)
    base = np.ones((D, D, 3)) * col(0.72, 0.6, 0.5)
    heart = ((x - 0.15) / 0.38) ** 2 + ((y - 0.15) / 0.42) ** 2 < 1
    base[heart] = col(0.93, 0.88, 0.8)
    base[noise(D, 2, 5) > 0.68] = col(0.5, 0.38, 0.3)
    save(shade(base, x, y, z, ins, D), "pluto")


def earth(D=240):
    x, y, z, ins = sphere(D)
    n = noise(D, 9, 51) * 0.75 + noise(D, 3, 52) * 0.25
    land = n > 0.56
    base = np.ones((D, D, 3)) * col(0.16, 0.4, 0.78)
    base[n > 0.5] = col(0.24, 0.52, 0.86)  # sığ deniz
    base[land] = col(0.3, 0.6, 0.27)
    base[land & (noise(D, 5, 53) > 0.62)] = col(0.72, 0.62, 0.38)  # çöl
    base[np.abs(y) > 0.86] = col(0.95, 0.97, 1.0)  # kutuplar
    clouds = (noise(D, 4, 54) * 0.6 + noise(D, 2, 55) * 0.4) > 0.6
    base[clouds] = base[clouds] * 0.3 + col(1, 1, 1) * 0.7
    save(shade(base, x, y, z, ins, D, ambient=0.08), "earth")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for f in (moon, mars, jupiter, saturn, uranus, neptune, pluto, earth):
        f()
    print("ok")
