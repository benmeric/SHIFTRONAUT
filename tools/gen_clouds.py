"""Gerçekçi bulut sprite'ları üretir (prosedürel, CC0) -> asset/clouds/
cumulus_*.png : tek tek kümülüs bulutları
stratus_*.png : yatayda kesintisiz tekrarlanan bulut katmanları"""
import numpy as np, os
from PIL import Image
from scipy.ndimage import gaussian_filter, shift

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "asset", "clouds")


def fbm2(h, w, scales, weights, seed, wrap_x=False):
    r = np.random.default_rng(seed)
    out = np.zeros((h, w))
    for s, wt in zip(scales, weights):
        n = gaussian_filter(r.standard_normal((h, w)), s, mode=("wrap" if wrap_x else "reflect"))
        out += wt * n / (n.std() + 1e-9)
    return out / sum(weights)


def shade(d, sun_dy=6, sun_dx=-3):
    """d: yoğunluk 0..1 -> RGBA (üstten aydınlık, alt kısım gölgeli)"""
    h, w = d.shape
    occl = gaussian_filter(shift(d, (sun_dy, sun_dx), order=1, mode="nearest"), 3)
    light = np.clip(1.0 - 0.75 * occl + 0.25 * (d - occl), 0, 1)
    ygrad = np.linspace(1.0, 0.0, h)[:, None]
    light = np.clip(light * (0.75 + 0.35 * ygrad), 0, 1)
    dark = np.array([0.58, 0.63, 0.74])
    bright = np.array([1.0, 1.0, 1.0])
    rgb = dark * (1 - light[..., None]) + bright * light[..., None]
    a = np.clip((d - 0.12) / 0.35, 0, 1) ** 1.2
    rim = np.clip(1 - np.abs(a - 0.5) * 2, 0, 1)            # kenar parlaklığı (güneş saçılması)
    rgb = np.clip(rgb + rim[..., None] * 0.08, 0, 1)
    return np.concatenate([rgb, a[..., None]], -1)


def cumulus(seed, W=420, H=220):
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    base_y = H * 0.78
    d = np.zeros((H, W))
    n_blobs = rng.integers(7, 12)
    for i in range(n_blobs):
        cx = rng.uniform(0.18, 0.82) * W
        r = rng.uniform(0.12, 0.26) * H * (1.25 - abs(cx / W - 0.5))
        cy = base_y - r * rng.uniform(0.4, 1.3)
        d = np.maximum(d, np.clip(1 - ((xx - cx) ** 2 + ((yy - cy) * 1.1) ** 2) / (r * r), 0, 1))
    d *= np.clip((base_y + 6 - yy) / 14, 0, 1)                 # düz taban
    n = fbm2(H, W, [2, 5, 12], [0.4, 0.4, 0.3], seed + 1)
    near = np.clip(gaussian_filter(d, 6) * 6, 0, 1)
    d = np.clip(d * 1.3 + 0.28 * n * near - 0.1, 0, 1)
    d = gaussian_filter(d, 1.2)
    return shade(d)


def stratus(seed, W=1280, H=260):
    yy = np.linspace(-1, 1, H)[:, None]
    n = fbm2(H, W, [3, 8, 20, 45], [0.25, 0.35, 0.4, 0.5], seed, wrap_x=True)
    band = np.exp(-(yy / 0.55) ** 2)
    top = 0.5 + 0.5 * fbm2(1, W, [25], [1], seed + 3, wrap_x=True)[0]
    band = band * np.clip((yy + 0.35 + 0.35 * top[None, :]) / 0.25, 0, 1)
    d = np.clip(band * (0.75 + 0.6 * n), 0, 1)
    return shade(d, sun_dy=5, sun_dx=0)


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + ".png"))


if __name__ == "__main__":
    for i in range(6):
        save(cumulus(100 + i * 7), f"cumulus_{i + 1}")
    for i in range(2):
        save(stratus(500 + i * 11), f"stratus_{i + 1}")
    print("ok")
