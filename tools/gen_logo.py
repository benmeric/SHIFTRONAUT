"""SHIFTRONAUT logosu (pixel art, düşük çözünürlük; oyunda x4 büyütülür) -> asset/logo/
logo_up_1/2.png (tuş yukarıda, 2 alev karesi), logo_down_1/2.png (tuş basılı)"""
import numpy as np, os
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import binary_dilation

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "asset", "logo")
FONT = os.path.join(HERE, "..", "asset", "fonts", "PixelifySans.ttf")
W, H = 172, 60

NAVY = (22, 24, 52)
def hexc(h): return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def rounded_mask(x0, y0, x1, y1, r):
    m = np.zeros((H, W), bool)
    yy, xx = np.mgrid[0:H, 0:W]
    m[(xx >= x0) & (xx <= x1) & (yy >= y0) & (yy <= y1)] = True
    for cx, cy in [(x0 + r, y0 + r), (x1 - r, y0 + r), (x0 + r, y1 - r), (x1 - r, y1 - r)]:
        corner = ((xx < x0 + r) | (xx > x1 - r)) & ((yy < y0 + r) | (yy > y1 - r))
        far = (xx - cx) ** 2 + (yy - cy) ** 2 > r * r + 0.5
        near_corner = (np.abs(xx - cx) <= r) & (np.abs(yy - cy) <= r)
        m[corner & far & near_corner] = False
    return m


def paint(img, mask, color):
    img[mask] = list(color) + [255]


def outline(img, mask, color=NAVY):
    ring = binary_dilation(mask) & ~mask
    paint(img, ring, color)


def rocket_icon(flame_frame):
    """22x34 roket-ok simgesi (RGBA)"""
    w, h = 22, 34
    im = np.zeros((h, w, 4), np.uint8)
    yy, xx = np.mgrid[0:h, 0:w]
    # ok ucu = burun konisi (geniş üçgen)
    head = (yy >= 1) & (yy <= 10) & (np.abs(xx - 10.5) <= (yy - 0.5) * 1.0)
    # gövde = okun sapı
    body = (xx >= 7) & (xx <= 14) & (yy >= 10) & (yy <= 25)
    # kanatçıklar
    finl = (yy >= 19) & (yy <= 26) & (xx >= 3) & (xx <= 6) & (xx >= 7 - (yy - 18) * 0.6)
    finr = (yy >= 19) & (yy <= 26) & (xx >= 15) & (xx <= 18) & (xx <= 14 + (yy - 18) * 0.6)
    nozzle = (xx >= 9) & (xx <= 12) & (yy >= 26) & (yy <= 27)
    shape = head | body | finl | finr | nozzle
    paint(im, head, hexc("#E8383D"))
    paint(im, head & (xx >= 11), hexc("#B8222E"))                  # gölge tarafı
    paint(im, head & (yy == 10), hexc("#8E1A26"))
    paint(im, body, hexc("#F4F7FF"))
    paint(im, body & (xx >= 12), hexc("#C9D2EA"))
    paint(im, body & (xx == 8), hexc("#FFFFFF"))
    paint(im, body & ((yy == 22) | (yy == 23)), hexc("#E8383D"))   # şerit
    paint(im, finl | finr, hexc("#E8383D"))
    paint(im, finr, hexc("#B8222E"))
    paint(im, nozzle, hexc("#4A5068"))
    win = (xx - 10.5) ** 2 + (yy - 15.5) ** 2 <= 5.2
    paint(im, win, hexc("#2F6BDB"))
    paint(im, win & (xx <= 10) & (yy <= 15), hexc("#7FC8FF"))
    paint(im, (xx == 9) & (yy == 14), hexc("#FFFFFF"))
    # alev (2 kare)
    L = 6 if flame_frame == 0 else 4
    fo = (yy >= 28) & (yy <= 28 + L) & (np.abs(xx - 10.5) <= 2.5 - (yy - 28) * (2.5 / (L + 1)))
    fi = (yy >= 28) & (yy <= 28 + L - 2) & (np.abs(xx - 10.5) <= 1.2 - (yy - 28) * (1.2 / L))
    paint(im, fo, hexc("#FF7A1A"))
    paint(im, fi, hexc("#FFE45C"))
    outline(im, shape)
    return im


def text_layer(txt, size):
    f = ImageFont.truetype(FONT, size)
    tmp = Image.new("L", (W * 2, H), 0)
    d = ImageDraw.Draw(tmp)
    d.fontmode = "1"
    d.text((2, 2), txt, font=f, fill=255)
    m = np.array(tmp) > 127
    ys, xs = np.where(m)
    m = m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    return m


def compose(pressed, flame_frame):
    img = np.zeros((H, W, 4), np.uint8)
    dz = 3 if pressed else 0                        # basılınca üst kısım aşağı
    # tuşun tabanı (yanlar + alt duvar)
    base = rounded_mask(2, 6, W - 3, H - 3, 5)
    paint(img, base, hexc("#7C88B0"))
    paint(img, base & (np.mgrid[0:H, 0:W][0] >= H - 9), hexc("#5D6890"))
    outline(img, base)
    # üst kapak (perspektif: tabandan daha dar)
    top = rounded_mask(6, 2 + dz, W - 7, H - 12 + dz, 5)
    paint(img, top, hexc("#C7D0EA"))
    face = rounded_mask(9, 4 + dz, W - 10, H - 15 + dz, 4)
    yy = np.mgrid[0:H, 0:W][0]
    bands = ["#FFFFFF", "#F6F8FE", "#EDF1FB", "#E3E9F7"]
    fh = (H - 15 + dz) - (4 + dz)
    for i, c in enumerate(bands):
        y0 = 4 + dz + int(fh * i / len(bands))
        paint(img, face & (yy >= y0), hexc(c))
    paint(img, face & (yy == 5 + dz), hexc("#FFFFFF"))
    outline(img, top)
    # roket ok
    ic = rocket_icon(flame_frame)
    ix, iy = 16, 8 + dz
    ih, iw = ic.shape[:2]
    reg = img[iy:iy + ih, ix:ix + iw]
    a = ic[..., 3:4] > 0
    np.copyto(reg, ic, where=a)
    # SHIFTRONAUT yazısı: 3D mor gölge + koyu çerçeve + sarı->turuncu degrade
    m = text_layer("SHIFTRONAUT", 18)
    th, tw = m.shape
    tx = 43
    ty = 4 + dz + (fh - th) // 2 + 1
    big = np.zeros((H, W), bool)
    big[ty:ty + th, tx:tx + tw] = m[:, :min(tw, W - tx)]
    for k in (3, 2, 1):
        sh = np.zeros_like(big)
        sh[k:, k:] = big[:-k, :-k]
        paint(img, binary_dilation(sh) & ~big, hexc("#5B2A86") if k > 1 else hexc("#7A3BAF"))
    ring = binary_dilation(big) & ~big
    paint(img, ring, NAVY)
    grad = [hexc("#FFF2A6"), hexc("#FFD447"), hexc("#FFB52E"), hexc("#FF8A1F"), hexc("#F25F1C")]
    for r in range(ty, ty + th):
        c = grad[min(len(grad) - 1, int((r - ty) / th * len(grad)))]
        row = big[r]
        img[r, row] = list(c) + [255]
    hl = big & np.roll(~big, 1, axis=0)             # harflerin üst kenarı parlak
    paint(img, hl, hexc("#FFFBE0"))
    return img


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for pressed, name in [(False, "up"), (True, "down")]:
        for fr in (0, 1):
            Image.fromarray(compose(pressed, fr), "RGBA").save(os.path.join(OUT, f"logo_{name}_{fr + 1}.png"))
    print("ok", W, H)
