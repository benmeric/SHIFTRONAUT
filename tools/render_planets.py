"""tools/textures_pd içindeki (gen_textures.py ile SIFIRDAN üretilmiş) yüzey haritalarını
ışıklandırmalı, dönen 3D küre sprite sheet'lerine render eder -> asset/planets/*.png
Kullanım: python tools/gen_textures.py && python tools/render_planets.py   (numpy + pillow + scipy)"""
import numpy as np, os, json
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HERE, "textures_pd")
OUT = os.path.join(HERE, "..", "asset", "planets")
LIGHT = np.array([-0.55, -0.35, 0.76]); LIGHT /= np.linalg.norm(LIGHT)
SS = 2  # süper örnekleme (kenar yumuşatma)


def load(name, mode="RGB"):
    return np.asarray(Image.open(os.path.join(TEX, name)).convert(mode), dtype=np.float32) / 255.0


def sample(tex, u, v):
    """bilinear, u: 0..1 (sarar), v: 0..1"""
    h, w = tex.shape[:2]
    x = (u % 1.0) * w - 0.5
    y = np.clip(v * h - 0.5, 0, h - 1)
    x0 = np.floor(x).astype(int); y0 = np.floor(y).astype(int)
    fx = x - x0; fy = y - y0
    x0 %= w; x1 = (x0 + 1) % w; y1 = np.clip(y0 + 1, 0, h - 1)
    if tex.ndim == 2:
        tex = tex[..., None]
    fx = fx[..., None]; fy = fy[..., None]
    c = (tex[y0, x0] * (1 - fx) * (1 - fy) + tex[y0, x1] * fx * (1 - fy) +
         tex[y1, x0] * (1 - fx) * fy + tex[y1, x1] * fx * fy)
    return c


def render_sphere(D, tex, phase, tilt=0.0, clouds=None, ambient=0.06, atmo=None):
    N = D * SS
    c = (np.arange(N) + 0.5 - N / 2) / (N / 2)
    X, Y = np.meshgrid(c, c)
    r2 = X * X + Y * Y
    ins = r2 <= 1
    Z = np.sqrt(np.clip(1 - r2, 0, 1))
    # eksen eğikliği (ekran düzleminde döndür)
    ct, st = np.cos(tilt), np.sin(tilt)
    xr = X * ct + Y * st
    yr = -X * st + Y * ct
    lon = np.arctan2(xr, Z) / (2 * np.pi) + phase
    lat = np.arcsin(np.clip(yr, -1, 1))
    u = lon; v = lat / np.pi + 0.5
    col = sample(tex, u, v)[..., :3]
    if col.shape[-1] == 1:
        col = np.repeat(col, 3, axis=-1)
    if clouds is not None:
        cc, ca = clouds
        a = sample(ca, u + phase * 0.15, v)[..., 0:1]
        col = col * (1 - a) + sample(cc, u + phase * 0.15, v)[..., :3] * a
    lam = np.clip(X * LIGHT[0] + Y * LIGHT[1] + Z * LIGHT[2], 0, 1)
    lit = ambient + (1 - ambient) * lam ** 0.85
    col = col * lit[..., None]
    if atmo is not None:
        rim = np.clip((r2 - 0.75) / 0.25, 0, 1) ** 2 * np.clip(lam * 1.5 + 0.2, 0, 1)
        col = col * (1 - rim[..., None] * 0.6) + np.array(atmo) * rim[..., None] * 0.6
    img = np.zeros((N, N, 4), np.float32)
    img[..., :3] = np.clip(col, 0, 1)
    img[..., 3] = ins
    return img


def ring_layer(N, R_px, inner, outer, ratio, tilt, rcol, ralpha, light=1.0):
    c = (np.arange(N[1]) + 0.5 - N[1] / 2) / R_px
    r = (np.arange(N[0]) + 0.5 - N[0] / 2) / R_px
    X, Y = np.meshgrid(c, r)
    ct, st = np.cos(tilt), np.sin(tilt)
    uu = X * ct + Y * st
    vv = (-X * st + Y * ct) / ratio
    rr = np.sqrt(uu * uu + vv * vv)
    t = (rr - inner) / (outer - inner)
    m = (t >= 0) & (t <= 1)
    tt = np.clip(t, 0, 1)
    colr = sample(rcol[None, ...] if rcol.ndim == 2 else rcol, tt, np.full_like(tt, 0.5))[..., :3]
    al = sample(ralpha[None, ...] if ralpha.ndim == 1 else ralpha, tt, np.full_like(tt, 0.5))[..., 0]
    img = np.zeros(X.shape + (4,), np.float32)
    img[..., :3] = colr * light
    img[..., 3] = al * m
    return img, vv


def over(dst, src):
    a = src[..., 3:4]
    dst[..., :3] = src[..., :3] * a + dst[..., :3] * (1 - a)
    dst[..., 3:4] = a + dst[..., 3:4] * (1 - a)
    return dst


def down(img):
    N = img.shape[0] // SS, img.shape[1] // SS
    im = img.reshape(N[0], SS, N[1], SS, 4)
    a = im[..., 3:4].mean(axis=(1, 3))
    rgb = (im[..., :3] * im[..., 3:4]).mean(axis=(1, 3)) / np.maximum(a, 1e-6)
    return np.concatenate([rgb, a], -1)


PIX = 2  # hafif pixel görünüm: her "piksel" 2x2


def pixelate(f, pix, soft_alpha=False):
    if pix <= 1:
        return f
    h, w = f.shape[:2]
    h2, w2 = h // pix, w // pix
    im = f[:h2 * pix, :w2 * pix].reshape(h2, pix, w2, pix, 4)
    a = im[..., 3:4].mean(axis=(1, 3))
    rgb = (im[..., :3] * im[..., 3:4]).mean(axis=(1, 3)) / np.maximum(a, 1e-6)
    rgb = np.round(rgb * 28) / 28                    # hafif renk sınırlama
    if not soft_alpha:
        a = (a > 0.45).astype(a.dtype)               # gezegen kenarı keskin piksel
    small = np.concatenate([rgb, a], -1)
    big = small.repeat(pix, 0).repeat(pix, 1)
    out = np.zeros_like(f)
    out[:big.shape[0], :big.shape[1]] = big
    return out


def sheet(frames, cols, name, pix=None, soft_alpha=False):
    pix = PIX if pix is None else pix
    frames = [pixelate(f, pix, soft_alpha) for f in frames]
    fh, fw = frames[0].shape[:2]
    rows = (len(frames) + cols - 1) // cols
    out = np.zeros((rows * fh, cols * fw, 4), np.float32)
    for i, f in enumerate(frames):
        out[(i // cols) * fh:(i // cols + 1) * fh, (i % cols) * fw:(i % cols + 1) * fw] = f
    Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + ".png"), optimize=True)
    return {"cols": cols, "frames": len(frames), "fw": fw, "fh": fh}


def simple(name, file, D, frames=24, tilt=0.0, mode="RGB", pix=None, **kw):
    tex = load(file, mode)
    fr = [down(render_sphere(D, tex, i / frames, tilt, **kw)) for i in range(frames)]
    return sheet(fr, 6 if frames == 24 else 4, name, pix)


def ringed(name, file, D, ring_c, ring_a, inner, outer, ratio, tilt, frames=24, ring_light=1.0, atmo=None):
    tex = load(file)
    rc = load(ring_c)[0] if True else None          # 1 satır yeterli (radyal)
    ra = load(ring_a, "L")[0]
    R = D * SS / 2
    W = int(np.ceil(outer * R * 2 * 1.02 / SS)) * SS
    H = int(np.ceil((outer * R * 2 * max(ratio * np.cos(tilt), abs(np.sin(tilt))) + D * SS * 0.2) / SS)) * SS
    H = max(H, D * SS + 2 * SS)
    out = []
    for i in range(frames):
        planet = render_sphere(D, tex, i / frames, tilt * 0.0 + (tilt if abs(tilt) > 1 else tilt), atmo=atmo)
        ring, vv = ring_layer((H, W), R, inner, outer, ratio, tilt, rc[None, :, :], ra[None, :], ring_light)
        canvas = np.zeros((H, W, 4), np.float32)
        back = ring.copy(); back[..., 3] *= (vv < 0)
        front = ring.copy(); front[..., 3] *= (vv >= 0)
        # gezegen gölgesi arka halkada
        over(canvas, back)
        py, px = (H - D * SS) // 2, (W - D * SS) // 2
        sub = canvas[py:py + D * SS, px:px + D * SS]
        over(sub, planet)
        over(canvas, front)
        out.append(down(canvas))
    return sheet(out, 6, name, soft_alpha=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    info = {}
    info["moon"] = simple("moon", "moon.png", 110, ambient=0.04)
    info["mars"] = simple("mars", "mars.png", 140, atmo=(0.9, 0.55, 0.4))
    info["jupiter"] = simple("jupiter", "jupiter.png", 300, tilt=0.05)
    info["saturn"] = ringed("saturn", "saturn.png", 190, "saturn_ring_color.png", "saturn_ring_alpha.png", 1.24, 2.27, 0.32, -0.22)
    info["uranus"] = ringed("uranus", "uranus.png", 140, "uranus_ring_color.png", "uranus_ring_alpha.png", 1.6, 2.0, 0.22, 1.45, atmo=(0.7, 0.95, 1.0))
    info["neptune"] = simple("neptune", "neptune.png", 150, atmo=(0.5, 0.7, 1.0))
    info["pluto"] = simple("pluto", "pluto.png", 60)
    ca = load("earth_clouds_alpha.png", "L")[..., None]
    info["earth"] = simple("earth", "earth.png", 512, frames=16, tilt=0.41,
                           clouds=(np.ones(ca.shape[:2] + (3,), np.float32), ca), atmo=(0.45, 0.7, 1.0), pix=1)
    for name, D in [("phobos", 50), ("ceres", 70), ("vesta", 60), ("io", 90), ("europa", 85), ("ganymede", 110),
                    ("callisto", 100), ("enceladus", 60), ("rhea", 75), ("titan", 110), ("iapetus", 75),
                    ("miranda", 55), ("triton", 85), ("charon", 55)]:
        info[name] = simple(name, name + ".png", D, atmo=(1.0, 0.7, 0.35) if name == "titan" else None)
    print(json.dumps(info))
