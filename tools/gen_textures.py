"""Gök cisimleri için equirectangular yüzey haritalarını SIFIRDAN üretir (prosedürel).
Hiçbir üçüncü taraf görsel kullanılmaz. Dünya'nın kıtaları NOAA GLOBE kara/deniz
maskesinden gelir (ABD hükümeti verisi, kamu malı; `pip install global-land-mask`).
Çıktı: tools/textures_pd/*.png  ->  sonra: python tools/render_planets.py"""
import numpy as np, os
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "textures_pd")
G = 96


def grid(W, H):
    lon = (np.arange(W) + 0.5) / W * 2 * np.pi - np.pi
    lat = np.pi / 2 - (np.arange(H) + 0.5) / H * np.pi
    LON, LAT = np.meshgrid(lon, lat)
    xyz = np.stack([np.cos(LAT) * np.cos(LON), np.sin(LAT), np.cos(LAT) * np.sin(LON)])
    return LON, LAT, xyz


_grids = {}
def _g(seed):
    if seed not in _grids:
        r = np.random.default_rng(seed).standard_normal((G, G, G))
        r = gaussian_filter(r, 1.6, mode="wrap")
        _grids[seed] = (r - r.mean()) / r.std()
    return _grids[seed]


def noise(xyz, freq, seed, stretch=(1, 1, 1)):
    p = [(xyz[i] * freq * stretch[i] + 37.0 + seed * 3.1) % G for i in range(3)]
    return map_coordinates(_g(seed % 7), p, order=1, mode="wrap")


def fbm(xyz, freq, seed, octaves=5, gain=0.5, stretch=(1, 1, 1)):
    s, a, f, norm = 0.0, 1.0, freq, 0.0
    for o in range(octaves):
        s = s + a * noise(xyz, f, seed + o * 13, stretch)
        norm += a; a *= gain; f *= 2.0
    s = s / norm
    return 0.5 + 0.5 * np.tanh(s * 1.2)


def ramp(t, stops):
    t = np.clip(t, 0, 1)
    xs = [s[0] for s in stops]
    return np.stack([np.interp(t, xs, [s[1][c] for s in stops]) for c in range(3)], -1)


def craters(img, xyz, n, rmin, rmax, seed, depth=0.25, rim=0.18, rays=0):
    rng = np.random.default_rng(seed)
    h = np.zeros(xyz.shape[1:])
    for i in range(n):
        u = rng.standard_normal(3); u /= np.linalg.norm(u)
        r = rmin * (rmax / rmin) ** (rng.random() ** 2.2)
        d = np.arccos(np.clip(xyz[0] * u[0] + xyz[1] * u[1] + xyz[2] * u[2], -1, 1))
        q = d / r
        m = q < 2.5
        if not m.any():
            continue
        prof = np.where(q < 1, -depth * (1 - q ** 2) * 0.8, 0) + rim * np.exp(-((q - 1) / 0.18) ** 2) \
            + 0.05 * np.exp(-((q - 1.6) / 0.5) ** 2)
        h[m] += prof[m]
        if i < rays:
            ang = np.arctan2(np.cross(u, [0, 1, 0]) @ xyz.reshape(3, -1), xyz.reshape(3, -1).T @ np.cross(u, np.cross(u, [0, 1, 0]))).reshape(d.shape)
            ray = (0.5 + 0.5 * np.cos(ang * rng.integers(9, 15))) ** 6 * np.exp(-q / 6) * (q > 1)
            h += ray * 0.25
    return np.clip(img * (1 + h[..., None]), 0, 1)


def save(img, name):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))
    print("  ", name)


# ------------------------------------------------------------------ kayalık cisimler
def moon():
    LON, LAT, X = grid(1024, 512)
    mar = fbm(X, 2.2, 1, 4)
    hi = fbm(X, 8, 2, 4)
    t = 0.55 + 0.25 * (hi - 0.5) - 0.32 * np.clip((mar - 0.55) / 0.12, 0, 1)
    img = ramp(t, [(0, (0.18, 0.18, 0.19)), (0.5, (0.5, 0.5, 0.5)), (1, (0.82, 0.81, 0.79))])
    img = craters(img, X, 420, 0.008, 0.12, 3)
    save(img, "moon")


def mars():
    LON, LAT, X = grid(1024, 512)
    n = fbm(X, 2.0, 11, 6)
    d = fbm(X, 5, 12, 4)
    img = ramp(n * 0.8 + d * 0.2, [(0, (0.22, 0.12, 0.08)), (0.42, (0.45, 0.24, 0.14)), (0.55, (0.72, 0.4, 0.24)),
                                   (0.75, (0.84, 0.55, 0.36)), (1, (0.9, 0.68, 0.5))])
    canyon = np.exp(-((LAT + 0.12 + 0.05 * np.sin(LON * 3)) / 0.03) ** 2) * (np.abs(LON + 1.3) < 0.6)
    img *= (1 - 0.35 * canyon)[..., None]
    img = craters(img, X, 160, 0.006, 0.07, 13, depth=0.18, rim=0.1)
    cap = np.clip((np.abs(LAT) - 1.18 - 0.08 * (fbm(X, 6, 14, 3) - 0.5)) / 0.06, 0, 1)
    img = img * (1 - cap[..., None]) + np.array([0.95, 0.94, 0.93]) * cap[..., None]
    save(img, "mars")


def rocky(name, base_stops, seed, n_cr, rmax, extra=None, W=512):
    LON, LAT, X = grid(W, W // 2)
    t = fbm(X, 3, seed, 5)
    img = ramp(t, base_stops)
    if extra:
        img = extra(img, LON, LAT, X)
    img = craters(img, X, n_cr, 0.012, rmax, seed + 1)
    save(img, name)


def io():
    LON, LAT, X = grid(512, 256)
    t = fbm(X, 3, 21, 5)
    img = ramp(t, [(0, (0.75, 0.55, 0.25)), (0.4, (0.92, 0.82, 0.42)), (0.6, (0.95, 0.9, 0.6)), (1, (0.98, 0.96, 0.85))])
    rng = np.random.default_rng(22)
    for i in range(70):
        u = rng.standard_normal(3); u /= np.linalg.norm(u)
        d = np.arccos(np.clip(np.tensordot(u, X, 1), -1, 1))
        r = rng.uniform(0.008, 0.025)
        dot = np.exp(-(d / (r * 0.6)) ** 2)[..., None] * 0.7
        img = img * (1 - dot) + np.array([0.25, 0.15, 0.08]) * dot
        if i < 6:
            ring = np.exp(-((d - r * 4) / (r * 1.2)) ** 2)[..., None] * 0.6
            img = img * (1 - ring) + np.array([0.8, 0.35, 0.15]) * ring
    pole = np.clip((np.abs(LAT) - 1.0) / 0.4, 0, 1)[..., None]
    img = img * (1 - pole * 0.4) + np.array([0.6, 0.45, 0.3]) * pole * 0.4
    save(img, "io")


def europa():
    LON, LAT, X = grid(512, 256)
    img = ramp(fbm(X, 3, 31, 5), [(0, (0.68, 0.6, 0.5)), (0.5, (0.86, 0.82, 0.74)), (1, (0.95, 0.94, 0.9))])
    for s in range(4):
        n = fbm(X, 2.5 + s, 40 + s * 5, 4)
        line = np.exp(-((n - 0.5) / 0.008) ** 2)
        img = img * (1 - line[..., None] * 0.55) + np.array([0.55, 0.32, 0.2]) * line[..., None] * 0.55
    save(img, "europa")


def ganymede():
    LON, LAT, X = grid(512, 256)
    dark = fbm(X, 2.5, 51, 5) > 0.55
    gro = 0.5 + 0.5 * np.sin(fbm(X, 4, 52, 3) * 90)
    light = np.array([0.66, 0.63, 0.58]) * (0.9 + 0.1 * gro[..., None])
    img = np.where(dark[..., None], np.array([0.36, 0.32, 0.28]), light)
    img *= (0.9 + 0.2 * fbm(X, 10, 53, 3))[..., None]
    img = craters(img, X, 160, 0.01, 0.06, 54, depth=-0.3, rim=0.25)
    pole = np.clip((np.abs(LAT) - 1.05) / 0.4, 0, 1)[..., None] * 0.35
    img = img * (1 - pole) + 0.8 * pole
    save(img, "ganymede")


def enceladus():
    def ex(img, LON, LAT, X):
        for k in range(4):
            c = -1.15 + k * 0.07 + 0.03 * np.sin(LON * 2 + k)
            line = np.exp(-((LAT - c) / 0.012) ** 2) * (np.abs(np.sin(LON * 0.5 + k)) > 0.2)
            img = img * (1 - line[..., None] * 0.5) + np.array([0.55, 0.7, 0.8]) * line[..., None] * 0.5
        return img
    rocky("enceladus", [(0, (0.82, 0.85, 0.88)), (1, (0.98, 0.99, 1.0))], 61, 60, 0.07, ex)


def titan():
    LON, LAT, X = grid(512, 256)
    img = ramp(fbm(X, 2, 71, 4) * 0.4 + 0.3 + 0.15 * np.cos(LAT * 2)[...], [(0, (0.55, 0.35, 0.15)), (0.5, (0.8, 0.55, 0.25)), (1, (0.92, 0.7, 0.38))])
    save(img, "titan")


def iapetus():
    def ex(img, LON, LAT, X):
        lead = np.clip(0.5 + 0.5 * np.cos(LON) * np.cos(LAT) * 1.6 + 0.15 * (fbm(X, 5, 82, 3) - 0.5), 0, 1)
        dark = np.array([0.2, 0.13, 0.09])
        return img * (1 - lead[..., None]) + dark * lead[..., None]
    rocky("iapetus", [(0, (0.68, 0.66, 0.6)), (1, (0.86, 0.84, 0.8))], 81, 120, 0.1, ex)


def miranda():
    def ex(img, LON, LAT, X):
        for c, s in [((0.6, -0.2), 0), ((-1.2, -0.5), 1), ((2.2, 0.3), 2)]:
            d = np.sqrt(((LON - c[0]) * np.cos(LAT)) ** 2 + (LAT - c[1]) ** 2)
            m = d < 0.55
            stripes = 0.5 + 0.5 * np.sin(d * 60 + s)
            img[m] = img[m] * (0.92 + 0.12 * stripes[m][..., None])
        return img
    rocky("miranda", [(0, (0.45, 0.45, 0.46)), (1, (0.78, 0.78, 0.78))], 91, 70, 0.07, ex)


def triton():
    def ex(img, LON, LAT, X):
        cell = np.abs(np.sin(fbm(X, 6, 102, 3) * 40)) ** 0.5
        img = img * (0.85 + 0.15 * cell[..., None])
        cap = np.clip((-LAT - 0.2) / 0.3, 0, 1)[..., None]
        img = img * (1 - cap) + np.array([0.95, 0.85, 0.82]) * cap
        pass
        return img
    rocky("triton", [(0, (0.62, 0.55, 0.52)), (1, (0.85, 0.78, 0.74))], 101, 25, 0.04, ex)


def pluto():
    def ex(img, LON, LAT, X):
        heart = (np.sqrt(((LON - 0.1) * np.cos(LAT)) ** 2 + (LAT - 0.35) ** 2) < 0.42) | \
                (np.sqrt(((LON + 0.35) * np.cos(LAT)) ** 2 + (LAT - 0.15) ** 2) < 0.38)
        n = fbm(X, 6, 112, 3)
        hw = gaussian_filter(heart.astype(float), 3)[..., None]
        img = img * (1 - hw) + np.array([0.93, 0.88, 0.82]) * hw
        dw = np.clip((0.3 - np.abs(LAT + 0.1) + 0.25 * (n - 0.5)) / 0.18, 0, 1) * np.clip((np.cos(LON + 1.6) + 0.1) / 0.6, 0, 1) * (~heart) * 0.8
        img = img * (1 - dw[..., None]) + np.array([0.32, 0.17, 0.11]) * (0.9 + 0.2 * n[..., None]) * dw[..., None]
        return img
    rocky("pluto", [(0, (0.55, 0.42, 0.32)), (1, (0.85, 0.72, 0.58))], 111, 40, 0.06, ex)


def charon():
    def ex(img, LON, LAT, X):
        cap = np.clip((LAT - 0.95 - 0.1 * (fbm(X, 5, 122, 3) - 0.5)) / 0.15, 0, 1)[..., None]
        return img * (1 - cap) + np.array([0.42, 0.25, 0.18]) * cap
    rocky("charon", [(0, (0.5, 0.49, 0.48)), (1, (0.72, 0.7, 0.68))], 121, 90, 0.08, ex)


# ------------------------------------------------------------------ gaz devleri
def gas(name, stops, seed, warp, W=1024, extra=None, stretch=7.0, detail=0.08):
    LON, LAT, X = grid(W, W // 2)
    w = fbm(X, 2.5, seed, 5, stretch=(1, stretch, 1))
    s = np.sin(LAT) + warp * (w - 0.5)
    img = ramp(s * 0.5 + 0.5, stops)
    fine = fbm(X, 6, seed + 5, 4, stretch=(1, stretch * 1.5, 1))
    img *= (1 + detail * (fine - 0.5) * 2)[..., None]
    if extra:
        img = extra(img, LON, LAT, X)
    save(img, name)


def jupiter():
    C = [(0.93, 0.9, 0.82), (0.8, 0.62, 0.45), (0.62, 0.45, 0.33), (0.88, 0.8, 0.68), (0.72, 0.52, 0.38)]
    stops = [(0.0, (0.55, 0.5, 0.48)), (0.12, C[4]), (0.2, C[3]), (0.27, C[1]), (0.33, C[0]), (0.38, C[2]),
             (0.43, C[1]), (0.48, C[0]), (0.53, C[3]), (0.57, C[2]), (0.62, C[1]), (0.67, C[0]),
             (0.73, C[1]), (0.8, C[3]), (0.88, C[4]), (1.0, (0.55, 0.5, 0.48))]

    def ex(img, LON, LAT, X):
        dl, db = (LON - 0.6) * np.cos(LAT), LAT + 0.38
        e = (dl / 0.16) ** 2 + (db / 0.075) ** 2
        img = np.where((e < 1)[..., None], np.array([0.78, 0.4, 0.26]) * (0.85 + 0.15 * e[..., None]), img)
        img = np.where(((e >= 1) & (e < 1.6))[..., None], np.array([0.93, 0.86, 0.74]), img)
        return img
    gas("jupiter", stops, 201, 0.12, extra=ex)


def saturn():
    stops = [(0, (0.6, 0.58, 0.55)), (0.18, (0.8, 0.72, 0.55)), (0.3, (0.88, 0.8, 0.6)), (0.4, (0.84, 0.74, 0.54)),
             (0.48, (0.93, 0.86, 0.66)), (0.55, (0.86, 0.77, 0.56)), (0.65, (0.92, 0.84, 0.64)), (0.78, (0.82, 0.73, 0.55)),
             (0.9, (0.7, 0.68, 0.62)), (1, (0.55, 0.6, 0.65))]
    gas("saturn", stops, 211, 0.05, detail=0.05)


def uranus():
    stops = [(0, (0.55, 0.78, 0.82)), (0.3, (0.62, 0.86, 0.9)), (0.5, (0.66, 0.88, 0.91)), (0.7, (0.6, 0.85, 0.89)), (1, (0.7, 0.9, 0.92))]
    gas("uranus", stops, 221, 0.03, W=512, detail=0.03)


def neptune():
    stops = [(0, (0.2, 0.32, 0.75)), (0.25, (0.26, 0.42, 0.88)), (0.4, (0.2, 0.33, 0.78)), (0.5, (0.3, 0.48, 0.93)),
             (0.65, (0.24, 0.4, 0.86)), (0.8, (0.3, 0.46, 0.92)), (1, (0.22, 0.36, 0.8))]

    def ex(img, LON, LAT, X):
        e = (((LON + 0.5) * np.cos(LAT)) / 0.2) ** 2 + ((LAT + 0.35) / 0.09) ** 2
        img[e < 1] = [0.1, 0.16, 0.45]
        cw = np.clip((fbm(X, 4, 233, 4, stretch=(1, 12, 1)) - 0.8) / 0.06, 0, 1) * (np.abs(LAT + 0.1) < 0.6) * 0.7
        img = img * (1 - cw[..., None] * 0.6) + np.array([0.95, 0.97, 1.0]) * cw[..., None] * 0.6
        return img
    gas("neptune", stops, 231, 0.08, W=512, extra=ex)


# ------------------------------------------------------------------ Dünya
def earth():
    from global_land_mask import globe
    W, H = 2048, 1024
    LON, LAT, X = grid(W, H)
    lat_d, lon_d = np.degrees(LAT), np.degrees(LON)
    land = globe.is_land(np.clip(lat_d, -89.9, 89.9), np.clip(lon_d, -179.9, 179.9)).astype(float)
    coast = gaussian_filter(land, 6, mode="wrap")
    n = fbm(X, 6, 301, 6)
    a = np.abs(lat_d)
    # iklim: yağmur ormanı / çöl / ılıman / tayga / tundra
    desert = np.clip(1 - np.abs(a - 24) / 10, 0, 1) * np.clip((n - 0.35) * 3, 0, 1)
    green = np.array([0.13, 0.3, 0.1]) * (a < 15)[..., None] + np.array([0.28, 0.36, 0.17]) * ((a >= 15) & (a < 55))[..., None] \
        + np.array([0.17, 0.24, 0.14]) * ((a >= 55) & (a < 68))[..., None] + np.array([0.55, 0.52, 0.45]) * (a >= 68)[..., None]
    green = gaussian_filter(green, (8, 8, 0))
    landc = green * (1 - desert[..., None]) + np.array([0.78, 0.66, 0.46]) * desert[..., None]
    landc *= (0.85 + 0.3 * (n - 0.5))[..., None]
    ocean = np.array([0.02, 0.09, 0.27]) * (1 - coast[..., None] * 0.6) + np.array([0.06, 0.3, 0.45]) * (coast[..., None] * 0.6)
    img = landc * land[..., None] + ocean * (1 - land[..., None])
    ice = ((lat_d < -64) | ((lat_d > 60) & (lon_d > -75) & (lon_d < -10) & (land > 0)) | (a > 82)).astype(float)
    ice = gaussian_filter(ice, 2)
    img = img * (1 - ice[..., None]) + np.array([0.93, 0.95, 0.98]) * ice[..., None]
    save(img, "earth")
    # bulutlar (renk + alfa ayrı)
    c = fbm(X, 3, 311, 6, stretch=(1, 2.5, 1))
    band = 0.15 * np.exp(-(lat_d / 8) ** 2) + 0.18 * np.exp(-((a - 55) / 12) ** 2) - 0.12 * np.exp(-((a - 25) / 8) ** 2)
    alpha = np.clip((c + band - 0.52) / 0.2, 0, 1) ** 1.3 * 0.9
    Image.fromarray((alpha * 255).astype(np.uint8)).save(os.path.join(OUT, "earth_clouds_alpha.png"))
    print("   earth_clouds_alpha")


# ------------------------------------------------------------------ halkalar (1 boyutlu radyal profil)
def rings():
    x = np.linspace(0, 1, 512)
    rng = np.random.default_rng(401)
    fine = gaussian_filter(rng.random(512), 1.5)
    b = 0.55 + 0.35 * np.clip((x - 0.05) / 0.2, 0, 1) - 0.25 * np.clip((x - 0.75) / 0.25, 0, 1) + 0.25 * (fine - 0.5)
    alpha = np.clip(0.25 + 0.7 * np.clip((x - 0.08) / 0.25, 0, 1) * (1 - 0.55 * np.clip((x - 0.66) / 0.1, 0, 1)) + 0.2 * (fine - 0.5), 0, 1)
    alpha[(x > 0.6) & (x < 0.655)] *= 0.08      # Cassini boşluğu
    alpha[(x > 0.93) & (x < 0.945)] *= 0.2      # Encke boşluğu
    alpha[x < 0.03] = 0; alpha[x > 0.99] = 0
    col = np.stack([0.82 * b + 0.1, 0.74 * b + 0.08, 0.6 * b + 0.05], -1)
    Image.fromarray((np.clip(col[None], 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "saturn_ring_color.png"))
    Image.fromarray((alpha[None] * 255).astype(np.uint8)).save(os.path.join(OUT, "saturn_ring_alpha.png"))
    ua = np.zeros(512)
    for p in [0.1, 0.25, 0.4, 0.55, 0.7, 0.9]:
        ua += np.exp(-((x - p) / 0.008) ** 2) * (0.5 if p < 0.85 else 0.9)
    Image.fromarray((np.full((1, 512, 3), [150, 175, 185])).astype(np.uint8)).save(os.path.join(OUT, "uranus_ring_color.png"))
    Image.fromarray((np.clip(ua, 0, 1)[None] * 255).astype(np.uint8)).save(os.path.join(OUT, "uranus_ring_alpha.png"))
    print("   rings")


if __name__ == "__main__":
    import sys
    jobs = {f.__name__: f for f in [moon, mars, io, europa, ganymede, enceladus, titan, iapetus, miranda, triton,
                                     pluto, charon, jupiter, saturn, uranus, neptune, earth, rings]}
    jobs["phobos"] = lambda: rocky("phobos", [(0, (0.3, 0.27, 0.24)), (1, (0.5, 0.45, 0.4))], 131, 90, 0.2)
    jobs["ceres"] = lambda: rocky("ceres", [(0, (0.28, 0.27, 0.26)), (1, (0.45, 0.44, 0.42))], 141, 110, 0.09,
                                  lambda img, LON, LAT, X: img + 0.35 * np.exp(-((((LON - 0.4) * np.cos(LAT)) ** 2 + (LAT - 0.35) ** 2) / 0.0006))[..., None])
    jobs["vesta"] = lambda: rocky("vesta", [(0, (0.42, 0.38, 0.34)), (1, (0.66, 0.6, 0.53))], 151, 120, 0.12,
                                  lambda img, LON, LAT, X: img * (1 - 0.25 * np.clip((-LAT - 0.7) / 0.5, 0, 1))[..., None])
    jobs["callisto"] = lambda: rocky("callisto", [(0, (0.22, 0.2, 0.18)), (1, (0.42, 0.38, 0.33))], 161, 400, 0.05)
    jobs["rhea"] = lambda: rocky("rhea", [(0, (0.62, 0.61, 0.6)), (1, (0.84, 0.83, 0.82))], 171, 260, 0.08)
    for k in (sys.argv[1:] or jobs):
        jobs[k]()
