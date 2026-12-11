#!/usr/bin/env python3
"""
Generates the full-screen calming scenes used by the in-app "visual player".

Everything is procedural (numpy + Pillow) so the scenes are original artwork with no
licensing questions, and they ship inside the app, so no network is ever needed.

Usage:  python tools/generate_scenes.py [out_dir]
Output: 1290x2796 JPEGs (iPhone Pro Max class, plenty for any phone) in assets/scenes/.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 1290, 2796
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
    os.path.dirname(__file__), "..", "assets", "scenes")
os.makedirs(OUT, exist_ok=True)

yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)


def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255.0


def vgrad(stops):
    """Vertical gradient. stops = [(pos 0..1, '#hex'), ...]"""
    pos = [s[0] for s in stops]
    cols = [hexc(s[1]) for s in stops]
    t = np.linspace(0, 1, H)
    col = np.stack([np.interp(t, pos, [c[i] for c in cols]) for i in range(3)], 1)
    return np.broadcast_to(col[:, None, :], (H, W, 3)).astype(np.float32).copy()


def noise1d(n, octaves=5, seed=1, persistence=0.5, base_cells=3):
    r = np.random.default_rng(seed)
    out = np.zeros(n, np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        cells = base_cells * 2 ** o
        pts = r.random(cells + 3).astype(np.float32)
        x = np.linspace(0, cells, n, dtype=np.float32)
        i = np.floor(x).astype(int)
        f = x - i
        f = f * f * (3 - 2 * f)
        out += amp * (pts[i] * (1 - f) + pts[i + 1] * f)
        tot += amp
        amp *= persistence
    return out / tot


def screen(img, color, mask):
    c = np.asarray(color, np.float32)
    m = np.clip(mask, 0, 1)[..., None]
    return 1 - (1 - img) * (1 - c * m)


def mix(img, color, alpha):
    a = np.clip(alpha, 0, 1)[..., None]
    return img * (1 - a) + np.asarray(color, np.float32) * a


def glow(cx, cy, sigma, aspect=1.0):
    return np.exp(-(((xx - cx * W) ** 2) / aspect + (yy - cy * H) ** 2) / (2 * (sigma * W) ** 2))


def rays(cx, cy, angles, width, reach, seed=0):
    r = np.random.default_rng(seed)
    ang = np.arctan2(yy - cy * H, xx - cx * W)
    dist = np.hypot(yy - cy * H, xx - cx * W)
    out = np.zeros((H, W), np.float32)
    for a in angles:
        w = width * (0.6 + r.random() * 0.9)
        d = np.angle(np.exp(1j * (ang - a)))
        out += np.exp(-(d / w) ** 2) * (0.5 + 0.5 * r.random())
    return out * np.exp(-dist / (reach * H))


def layer(img, ridge, top, bottom, fade, alpha=1.0):
    """Fill below a ridge (array len W, pixel y) with a haze gradient top->bottom."""
    d = yy - ridge[None, :]
    a = np.clip(d / 2.0 + 0.5, 0, 1) * alpha
    t = np.clip((yy - float(ridge.min())) / fade, 0, 1)[..., None]
    col = np.asarray(top, np.float32) * (1 - t) + np.asarray(bottom, np.float32) * t
    return img * (1 - a[..., None]) + col * a[..., None]


def fog(img, y0, spread, color, strength, seed, wobble=0.04):
    n = noise1d(W, 4, seed) - 0.5
    yc = y0 * H + n * wobble * H * 2
    m = np.exp(-((yy - yc[None, :]) / (spread * H)) ** 2) * strength
    return mix(img, color, m)


def stars(img, count, ymax, seed, strength=1.0, tint=(1, 1, 1)):
    r = np.random.default_rng(seed)
    layer_ = np.zeros((H, W), np.float32)
    ys = (r.random(count) ** 1.4 * ymax * H).astype(int)
    xs = (r.random(count) * W).astype(int)
    b = r.random(count) ** 3 * 0.9 + 0.1
    layer_[ys, xs] = b
    im = Image.fromarray((layer_ * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.3))
    s = np.asarray(im, np.float32) / 255.0 * 6.0
    # a few big soft stars
    big = np.zeros((H, W), np.float32)
    for _ in range(count // 40):
        big[int(r.random() * ymax * H), int(r.random() * W)] = 1
    bim = Image.fromarray((big * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3.5))
    s += np.asarray(bim, np.float32) / 255.0 * 24.0
    return screen(img, np.array(tint, np.float32), np.clip(s * strength, 0, 1))


def pines(seed, base, height, count, width_range):
    r = np.random.default_rng(seed)
    out = np.full(W, float(H) * 2, np.float32)
    x = np.arange(W, dtype=np.float32)
    for _ in range(count):
        xc = r.random() * W
        w = r.uniform(*width_range)
        h = height * r.uniform(0.55, 1.0)
        dx = np.abs(x - xc) / (w / 2)
        prof = np.clip(1 - dx, 0, 1) ** 0.85
        saw = 0.86 + 0.14 * (np.abs(((x - xc) / 14.0) % 2 - 1))
        top = base - h * prof * saw
        top[dx > 1] = H * 2
        out = np.minimum(out, top)
    # fill gaps between trees with the base line
    out = np.minimum(out, base + 5)
    return out


def puffs(seed, base, rmin, rmax, count, squash=0.75):
    """Top edge of a bank of overlapping round cumulus puffs."""
    r = np.random.default_rng(seed)
    x = np.arange(W, dtype=np.float32)
    out = np.full(W, base + rmax, np.float32)
    for _ in range(count):
        xc = r.random() * (W + 200) - 100
        rad = r.uniform(rmin, rmax)
        dx = np.clip(1 - ((x - xc) / rad) ** 2, 0, None)
        top = base - rad * squash * np.sqrt(dx) + rad * 0.25
        out = np.minimum(out, np.where(dx > 0, top, out))
    return out


def finish(img, name, grain=0.0035):
    r = np.random.default_rng(123)
    img = img + r.normal(0, grain, img.shape).astype(np.float32)
    # gentle vignette keeps overlay text readable
    vig = 1 - 0.18 * (((xx / W - 0.5) * 1.6) ** 2 + ((yy / H - 0.5) * 1.0) ** 2)
    img = img * vig[..., None]
    out = (np.clip(img, 0, 1) * 255).astype(np.uint8)
    path = os.path.join(OUT, name)
    Image.fromarray(out).save(path, quality=88, subsampling=0, optimize=True, progressive=True)
    print("wrote", path, os.path.getsize(path) // 1024, "KB")


def water_reflection(img, horizon, darken, tint, blur=5, shimmer=0.0, seed=0):
    h0 = int(horizon * H)
    n = H - h0
    src = img[max(0, h0 - n):h0][::-1]
    if src.shape[0] < n:
        pad = np.repeat(src[-1:], n - src.shape[0], 0)
        src = np.concatenate([src, pad], 0)
    ref = src * darken + np.asarray(tint, np.float32) * (1 - darken)
    pil = Image.fromarray((np.clip(ref, 0, 1) * 255).astype(np.uint8))
    pil = pil.filter(ImageFilter.GaussianBlur(blur))
    ref = np.asarray(pil, np.float32) / 255.0
    if shimmer:
        r = np.random.default_rng(seed)
        rows = (np.sin(np.arange(n)[:, None] * 0.35 + r.random() * 6) * 0.5 + 0.5) * (np.arange(n)[:, None] / n)
        ref = ref * (1 - shimmer * rows[..., None] * 0.5) + shimmer * 0.12 * rows[..., None]
    out = img.copy()
    out[h0:] = ref
    # soft edge at the shoreline
    edge = np.clip(1 - np.abs(yy - h0) / 5.0, 0, 1)
    return mix(out, np.asarray(tint, np.float32) * 1.2, edge * 0.12)


# ------------------------------------------------------------------ scenes

def dawn_ridges():
    img = vgrad([(0, "#5fa9de"), (0.35, "#a9d8f1"), (0.62, "#e8f6f1"), (1, "#e8f6f1")])
    img = screen(img, hexc("#fff4cf"), glow(0.64, 0.53, 0.30) * 0.85)
    img = screen(img, hexc("#fffbe8"), glow(0.64, 0.53, 0.07) * 0.9)
    img = screen(img, hexc("#ffffff"), rays(0.64, 0.53, np.linspace(-3.0, -0.2, 9), 0.05, 0.9, 3) * 0.28)
    cols = [("#a9d6dd", "#d9f0ee"), ("#86bccb", "#cfe7ea"), ("#5f9bb0", "#b8d9de"),
            ("#3e7789", "#8fb9c3"), ("#25525f", "#5c8a96"), ("#1B3644", "#2b5563")]
    for i, (top, bot) in enumerate(cols):
        base = H * (0.52 + i * 0.065)
        n = noise1d(W, 6, 10 + i, 0.55, 3 + i)
        ridged = 1 - np.abs(2 * n - 1)
        ridge = base - (ridged * 0.5 + n * 0.5) * H * (0.07 + i * 0.012)
        img = layer(img, ridge, hexc(top), hexc(bot), H * 0.14)
        img = fog(img, (base / H) + 0.035, 0.03, hexc("#e8f6f1"), 0.35 - i * 0.04, 40 + i)
    return img


def ocean_sunrise():
    hz = 0.5
    img = vgrad([(0, "#2f78b8"), (0.25, "#6fb2e0"), (0.42, "#c9e6f3"), (hz, "#f6f3dc"), (hz, "#f6f3dc"), (1, "#f6f3dc")])
    img = screen(img, hexc("#fff0c4"), glow(0.5, hz - 0.01, 0.34, 0.9) * 0.8)
    img = screen(img, hexc("#fffdf0"), glow(0.5, hz - 0.015, 0.06) * 1.0)
    img = screen(img, hexc("#ffffff"), rays(0.5, hz - 0.01, np.linspace(-2.9, -0.25, 11), 0.045, 0.8, 5) * 0.22)
    for i in range(3):
        img = fog(img, 0.18 + i * 0.1, 0.035, hexc("#ffffff"), 0.22, 60 + i, 0.06)
    # sea
    sea = vgrad([(0, "#8cc6e0"), (hz, "#8cc6e0"), (0.62, "#4a95c0"), (0.8, "#1f5e8e"), (1, "#0f3a60")])
    a = np.clip((yy - hz * H) / 2 + 0.5, 0, 1)
    img = img * (1 - a[..., None]) + sea * a[..., None]
    # sun path on water
    d = np.clip((yy - hz * H) / (H * (1 - hz)), 0, 1)
    spread = 0.04 + d * 0.16
    path = np.exp(-(((xx / W - 0.5) / spread) ** 2)) * (1 - d) ** 0.7
    rows = np.sin(yy * (0.10 + 0.25 * d) + np.sin(yy * 0.021) * 3) * 0.5 + 0.5
    img = screen(img, hexc("#fff2c8"), path * (0.25 + 0.75 * rows) * 0.9 * (yy > hz * H))
    # wave streaks
    r = np.random.default_rng(9)
    streak = np.zeros((H, W), np.float32)
    for _ in range(260):
        y = hz * H + (r.random() ** 1.6) * (1 - hz) * H
        t = (y - hz * H) / ((1 - hz) * H)
        w = 30 + t * 380
        x0 = r.random() * W
        xs = slice(int(max(0, x0 - w)), int(min(W, x0 + w)))
        streak[int(y):int(y) + 2 + int(t * 3), xs] += r.uniform(0.04, 0.12)
    sp = Image.fromarray((np.clip(streak, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2.2))
    img = screen(img, hexc("#e8f8ff"), np.asarray(sp, np.float32) / 255.0 * 2.2)
    return img


def aurora_night():
    hz = 0.74
    img = vgrad([(0, "#040b1c"), (0.35, "#0b2247"), (0.62, "#16406a"), (hz, "#245a7a"), (1, "#245a7a")])
    img = stars(img, 1600, 0.6, 21)
    n1 = noise1d(W, 4, 31, 0.5, 2)
    n2 = noise1d(W, 6, 32, 0.6, 14)
    for k, (col, y0, amp, h) in enumerate([("#52e0a0", 0.30, 0.10, 0.12), ("#8bd54f", 0.38, 0.08, 0.10),
                                          ("#3fc9d0", 0.24, 0.09, 0.09)]):
        yc = (y0 + (np.roll(n1, k * 200) - 0.5) * amp * 2) * H
        rays_mod = 0.35 + 0.65 * np.roll(n2, k * 97) ** 1.5
        hh = h * H * (0.7 + 0.6 * np.roll(n1, k * 311))
        # curtain: sharp bottom edge, long soft fade upward
        dy = (yy - yc[None, :])
        up = np.exp(-np.clip(-dy, 0, None) / hh[None, :])
        dn = np.exp(-(np.clip(dy, 0, None) / (hh[None, :] * 0.5)) ** 2)
        a = up * dn * rays_mod[None, :]
        a = np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(7)), np.float32) / 255
        img = screen(img, hexc(col), a * 0.75)
    for i, (top, base, amp) in enumerate([("#0f3556", 0.72, 0.05), ("#0a2440", 0.745, 0.04), ("#06162b", 0.76, 0.03)]):
        n = noise1d(W, 6, 50 + i, 0.55, 3 + i)
        ridge = (base - (1 - np.abs(2 * n - 1)) * amp) * H
        img = layer(img, ridge, hexc(top), hexc(top), H, 1.0)
    img = water_reflection(img, hz + 0.02, 0.62, hexc("#0a2440"), 9, 0.5, 4)
    return img


def forest_mist():
    img = vgrad([(0, "#7cbfe3"), (0.3, "#bfe3ef"), (0.55, "#e6f5f1"), (1, "#e6f5f1")])
    img = screen(img, hexc("#fff6d6"), glow(0.74, 0.30, 0.28) * 0.7)
    img = screen(img, hexc("#ffffff"), glow(0.74, 0.30, 0.05) * 0.8)
    img = screen(img, hexc("#ffffff"), rays(0.74, 0.30, np.linspace(0.6, 2.7, 8), 0.05, 0.9, 7) * 0.30)
    spec = [("#b6dbd9", "#dff1ee", 0.58, 0.16, 60, (150, 240)),
            ("#8dbfc0", "#c7e3e2", 0.66, 0.20, 55, (170, 280)),
            ("#5f9ba3", "#9ccbcc", 0.75, 0.24, 48, (200, 330)),
            ("#376f7b", "#6ea2a8", 0.85, 0.28, 40, (240, 400)),
            ("#1B3644", "#2c5562", 0.97, 0.30, 34, (300, 480))]
    for i, (top, bot, base, hgt, cnt, wr) in enumerate(spec):
        ridge = pines(70 + i, base * H, hgt * H, cnt, wr)
        img = layer(img, ridge, hexc(top), hexc(bot), H * 0.18)
        if i < 4:
            img = fog(img, base + 0.02, 0.035, hexc("#eaf7f3"), 0.5 - i * 0.07, 80 + i, 0.03)
    return img


def lake_moon():
    hz = 0.66
    img = vgrad([(0, "#06142e"), (0.4, "#0f2f55"), (hz, "#2a6489"), (1, "#2a6489")])
    img = stars(img, 1200, 0.5, 91, 0.9)
    mx, my = 0.5, 0.30
    img = screen(img, hexc("#9fd0e8"), glow(mx, my, 0.30) * 0.35)
    img = screen(img, hexc("#d8eef5"), glow(mx, my, 0.09) * 0.5)
    disc = np.clip((0.095 * W - np.hypot(xx - mx * W, yy - my * H)) / 2.5, 0, 1)
    shade = 1 - 0.10 * np.clip(np.hypot(xx - (mx - 0.02) * W, yy - (my + 0.01) * H) / (0.08 * W), 0, 1.4)
    img = mix(img, hexc("#f4f8ee") * shade[..., None], disc)
    for i, (top, bot, base, amp) in enumerate([("#1d4d70", "#2a6489", 0.62, 0.07), ("#0f3556", "#1d5071", 0.65, 0.055),
                                              ("#0a2440", "#133a5a", 0.675, 0.04)]):
        n = noise1d(W, 6, 120 + i, 0.55, 3 + i)
        ridge = (base - (1 - np.abs(2 * n - 1)) * amp) * H
        img = layer(img, ridge, hexc(top), hexc(bot), H * 0.1)
    img = water_reflection(img, 0.678, 0.55, hexc("#0a2440"), 8, 0.6, 2)
    # moon path
    d = np.clip((yy - 0.678 * H) / (H * 0.322), 0, 1)
    path = np.exp(-(((xx / W - 0.5) / (0.02 + d * 0.07)) ** 2)) * (1 - d) ** 0.6
    rows = np.sin(yy * (0.12 + 0.3 * d) + np.sin(yy * 0.03) * 2) * 0.5 + 0.5
    img = screen(img, hexc("#dff2f7"), path * (0.2 + 0.8 * rows) * 0.8 * (yy > 0.678 * H))
    return img


def cloud_sea():
    img = vgrad([(0, "#3f92dc"), (0.35, "#7fc2ee"), (0.6, "#c6e8f6"), (1, "#e6f6f2")])
    img = screen(img, hexc("#e9fbff"), glow(0.86, 0.08, 0.36) * 0.9)
    img = screen(img, hexc("#ffffff"), glow(0.86, 0.08, 0.07) * 0.9)
    img = screen(img, hexc("#ffffff"), rays(0.86, 0.08, np.linspace(1.35, 2.7, 6), 0.05, 1.3, 11) * 0.5)
    spec = [("#f6fcfa", "#d6efec", 0.50, 90, 190, 26), ("#e4f5f2", "#bfe0e0", 0.58, 110, 230, 22),
            ("#bfe0e0", "#8fc0c6", 0.66, 130, 270, 20), ("#8fc0c8", "#5f9aa8", 0.75, 150, 300, 18),
            ("#5f98a6", "#3b7283", 0.85, 170, 340, 16), ("#356b7b", "#1B3644", 0.96, 190, 380, 14)]
    for i, (top, bot, base, rmin, rmax, cnt) in enumerate(spec):
        ridge = puffs(200 + i, base * H, rmin, rmax, cnt * 2)
        img = layer(img, ridge, hexc(top), hexc(bot), H * 0.12)
        rim = np.exp(-np.clip(yy - ridge[None, :], 0, None) / 22.0) * (yy > ridge[None, :])
        img = screen(img, hexc("#ffffff"), rim * 0.30)
    return img


def meadow_hills():
    img = vgrad([(0, "#6fb4e2"), (0.3, "#b2dcf0"), (0.5, "#e6f5ee"), (1, "#e6f5ee")])
    img = screen(img, hexc("#fff4cf"), glow(0.3, 0.42, 0.30) * 0.7)
    img = screen(img, hexc("#ffffff"), glow(0.3, 0.42, 0.055) * 0.9)
    img = screen(img, hexc("#ffffff"), rays(0.3, 0.42, np.linspace(0.2, 2.9, 8), 0.05, 0.9, 13) * 0.26)
    spec = [("#c5e5c9", "#e1f2e0", 0.50, 0.05), ("#9fd1a8", "#c5e5c9", 0.57, 0.07),
            ("#76bb8e", "#a3d3ad", 0.66, 0.08), ("#4f9c79", "#7fbf99", 0.76, 0.09),
            ("#2f7867", "#58a58b", 0.87, 0.10), ("#1f5a55", "#2f7867", 0.98, 0.11)]
    for i, (top, bot, base, amp) in enumerate(spec):
        n = noise1d(W, 3, 300 + i, 0.5, 2 + i % 2)
        ridge = (base - n * amp) * H
        img = layer(img, ridge, hexc(top), hexc(bot), H * 0.16)
        if i < 4:
            img = fog(img, base + 0.03, 0.03, hexc("#eaf7f1"), 0.4 - i * 0.07, 330 + i, 0.02)
    return img


def milky_way():
    img = vgrad([(0, "#030918"), (0.5, "#0a2140"), (0.8, "#14395d"), (1, "#1B3644")])
    # diagonal band
    ang = 0.45
    u = (xx - 0.5 * W) * np.sin(ang) + (yy - 0.38 * H) * np.cos(ang)
    v = -(xx - 0.5 * W) * np.cos(ang) + (yy - 0.38 * H) * np.sin(ang)
    r = np.random.default_rng(5)
    low = Image.fromarray((r.random((H // 24, W // 24)) * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)
    low = low.filter(ImageFilter.GaussianBlur(40))
    cloud = np.asarray(low, np.float32) / 255.0
    cloud = np.clip((cloud - 0.35) * 2.6, 0, 1)
    band = np.exp(-(u / (0.13 * W)) ** 2) * (0.35 + 0.9 * cloud)
    img = screen(img, hexc("#5b9fd0"), band * 0.55)
    img = screen(img, hexc("#6fd0c0"), np.exp(-((u - 80) / (0.07 * W)) ** 2) * cloud * 0.22)
    img = screen(img, hexc("#d6ecff"), np.exp(-(u / (0.04 * W)) ** 2) * cloud * 0.30)
    img = stars(img, 3200, 0.8, 55, 1.0)
    # extra star density inside the band
    dense = stars(np.zeros_like(img), 2600, 0.8, 56, 1.0, (0.85, 0.93, 1.0))
    img = screen(img, np.array([1, 1, 1], np.float32), np.clip(dense.mean(2) * (band > 0.25), 0, 1) * 0.8)
    n = noise1d(W, 5, 400, 0.5, 3)
    ridge = (0.88 - n * 0.06) * H
    img = layer(img, ridge, hexc("#06162b"), hexc("#06162b"), H, 1.0)
    n = noise1d(W, 5, 401, 0.5, 2)
    ridge = (0.94 - n * 0.04) * H
    img = layer(img, ridge, hexc("#030d1c"), hexc("#030d1c"), H, 1.0)
    return img


SCENES = [
    ("dawn_ridges.jpg", dawn_ridges),
    ("ocean_sunrise.jpg", ocean_sunrise),
    ("aurora_night.jpg", aurora_night),
    ("forest_mist.jpg", forest_mist),
    ("lake_moon.jpg", lake_moon),
    ("cloud_sea.jpg", cloud_sea),
    ("meadow_hills.jpg", meadow_hills),
    ("milky_way.jpg", milky_way),
]

if __name__ == "__main__":
    only = set(sys.argv[2:])
    for name, fn in SCENES:
        if only and name not in only:
            continue
        finish(fn(), name)
