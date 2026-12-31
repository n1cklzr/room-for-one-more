#!/usr/bin/env python3
"""Generates the project's own wear, dirt, water and paper textures.

Run from the project root:  python3 tools/generate_textures.py [function names]
Everything is seeded, so the output never changes between runs.
Needs numpy, scipy and pillow.
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets/generated")
FONT_DIR = "/usr/share/fonts/truetype/dejavu/"
os.makedirs(OUT, exist_ok=True)


def rng(seed):
    return np.random.default_rng(seed)


def save(name, arr):
    arr = np.clip(arr, 0, 1)
    Image.fromarray((arr * 255 + 0.5).astype(np.uint8)).save(f"{OUT}/{name}.png", optimize=True)
    print(name, arr.shape)


def norm(a):
    return (a - a.min()) / (a.max() - a.min() + 1e-9)


def spectral(n, beta, seed, lo=1.0):
    """Tileable noise with a 1/f^beta spectrum."""
    f = np.hypot(np.fft.fftfreq(n)[:, None] * n, np.fft.rfftfreq(n)[None, :] * n)
    amp = np.where(f < lo, 0, 1.0 / np.maximum(f, 1) ** beta)
    phase = np.exp(2j * np.pi * rng(seed).random(f.shape))
    return norm(np.fft.irfft2(amp * phase, s=(n, n)))


def smooth(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def normal_from_height(h, strength, wrap=True):
    m = "wrap" if wrap else "nearest"
    dx = ndi.sobel(h, axis=1, mode=m) * strength
    dy = ndi.sobel(h, axis=0, mode=m) * strength
    n = np.dstack([-dx, dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def stamp(dst, src, x, y):
    """Add src into dst with wrap-around, centred on x, y."""
    n = dst.shape[0]
    s = src.shape[0]
    ix = (np.arange(s) + int(x) - s // 2) % n
    iy = (np.arange(s) + int(y) - s // 2) % n
    dst[np.ix_(iy, ix)] = np.maximum(dst[np.ix_(iy, ix)], src)


# ---------------------------------------------------------------- tiling masks

def macro_noise():
    """R broad blotches, G medium, B fine speckle. Breaks up every tiled surface."""
    save("macro_noise", np.dstack([spectral(1024, 1.9, 1), spectral(1024, 1.35, 2, 6), spectral(1024, 0.7, 3, 40)]))


def scratches():
    """R fine scratches, G heel scuffs, B rubbed patches."""
    n, k = 1024, 2
    r = rng(11)
    big = Image.new("F", (n * k, n * k), 0)
    d = ImageDraw.Draw(big)
    for _ in range(520):
        x, y = r.random(2) * n * k
        a = r.normal(0.3, 0.9)
        length = r.exponential(70) * k + 8
        w = 1 if r.random() < 0.88 else 2
        v = r.random() ** 2 * 0.9 + 0.1
        bend = r.normal(0, 0.25)
        pts = [(x + np.cos(a + bend * t) * length * t, y + np.sin(a + bend * t) * length * t) for t in np.linspace(0, 1, 8)]
        for ox in (-n * k, 0, n * k):
            for oy in (-n * k, 0, n * k):
                d.line([(px + ox, py + oy) for px, py in pts], fill=v, width=w)
    fine = np.asarray(big.resize((n, n), Image.LANCZOS))
    big = Image.new("F", (n, n), 0)
    d = ImageDraw.Draw(big)
    for _ in range(46):
        x, y = r.random(2) * n
        a = r.normal(0, 0.5)
        length = r.uniform(18, 95)
        for _ in range(r.integers(3, 9)):
            ox, oy = r.normal(0, 3.5, 2)
            d.line([(x + ox, y + oy), (x + ox + np.cos(a) * length * r.uniform(0.6, 1), y + oy + np.sin(a) * length)], fill=r.uniform(0.25, 1), width=int(r.integers(1, 4)))
    scuff = ndi.gaussian_filter(np.asarray(big), 0.9, mode="wrap") * smooth(spectral(n, 0.9, 12, 20), 0.35, 0.62)
    save("scratches", np.dstack([fine, scuff, smooth(spectral(n, 1.6, 13, 3), 0.48, 0.75)]))


def smears():
    """Glass dirt. R fingerprints and palm marks, G wipe arcs and drips, B dust."""
    n = 2048
    r = rng(21)
    prints = np.zeros((n, n))

    def fingerprint(s):
        yy, xx = np.mgrid[-1:1:s * 1j, -1:1:s * 1j]
        warp = ndi.gaussian_filter(r.normal(0, 1, (s, s)), s / 7) * 5
        cx, cy = r.normal(0, 0.18), r.normal(0.15, 0.15)
        rad = np.hypot((xx - cx) * 1.25, (yy - cy) * (1 + 0.35 * xx)) + warp * 0.35
        ridges = 0.5 + 0.5 * np.sin(rad * s * 0.62)
        body = smooth(1 - np.hypot(xx / 0.68, yy / 0.92), 0.0, 0.35)
        patch = smooth(ndi.gaussian_filter(r.random((s, s)), s / 14), 0.46, 0.53)
        return body * (0.30 + 0.70 * ridges) * (0.25 + 0.75 * patch)

    for _ in range(26):
        x, y = r.random(2) * n
        v = r.uniform(0.25, 1.0)
        ang = r.uniform(-35, 35)
        for f in range(r.integers(1, 5)):
            s = int(r.integers(44, 58))
            stamp(prints, ndi.rotate(fingerprint(s), ang + r.normal(0, 6), reshape=False) * v * r.uniform(0.5, 1), x + f * s * 1.02 + r.normal(0, 4), y - [0, 26, 32, 12][f] + r.normal(0, 5))
    prints = np.clip(prints, 0, 1)
    # greasy drags
    drag = np.zeros((n, n))
    for _ in range(9):
        x, y = r.random(2) * n
        im = Image.new("F", (420, 420), 0)
        d = ImageDraw.Draw(im)
        for _ in range(26):
            o = r.normal(0, 13)
            d.arc([40 + o, 120 + o, 380 + o, 520 + o], 210, 210 + r.uniform(40, 95), fill=r.uniform(0.15, 0.6), width=int(r.integers(1, 4)))
        stamp(drag, ndi.rotate(ndi.gaussian_filter(np.asarray(im), 1.3), r.uniform(0, 360), reshape=False), x, y)
    wipe = np.zeros((n, n))
    yy, xx = np.mgrid[0:n, 0:n]
    for _ in range(6):
        cx, cy, rad = r.random() * n, r.random() * n, r.uniform(260, 620)
        d = np.hypot((xx - cx + n / 2) % n - n / 2, (yy - cy + n / 2) % n - n / 2)
        ang = np.arctan2((yy - cy + n / 2) % n - n / 2, (xx - cx + n / 2) % n - n / 2)
        band = smooth(1 - np.abs(d - rad) / 85, 0, 0.6) * smooth(np.cos(ang - r.uniform(0, 6.28)), 0.1, 0.6)
        streak = 0.5 + 0.5 * np.interp(d, np.arange(1500), ndi.gaussian_filter1d(r.normal(0, 1, 1500), 1.2) * 1.4)
        wipe = np.maximum(wipe, band * np.clip(streak, 0, 1) * r.uniform(0.3, 0.8))
    dust = smooth(spectral(n, 0.35, 23, 80), 0.60, 0.9) * 0.8 + spectral(n, 1.5, 24, 3) * 0.35
    save("glass_smears", np.dstack([np.clip(prints + drag * 0.55, 0, 1), wipe, dust]))


def droplets():
    """Rain sitting on glass. RG normal, B coverage, A size class for sparkle."""
    n = 1024
    r = rng(31)
    h = np.zeros((n, n))
    cover = np.zeros((n, n))
    placed = []
    for rad_lo, rad_hi, count in ((8, 15, 46), (3.5, 8, 260), (1.5, 3.5, 1100)):
        for _ in range(count):
            rad = r.uniform(rad_lo, rad_hi)
            x, y = r.random(2) * n
            if rad > 4 and any(np.hypot((x - px + n / 2) % n - n / 2, (y - py + n / 2) % n - n / 2) < (rad + pr) * 0.95 for px, py, pr in placed):
                continue
            if rad > 4:
                placed.append((x, y, rad))
            s = int(rad * 3.4) | 1
            yy, xx = np.mgrid[-1.7:1.7:s * 1j, -1.7:1.7:s * 1j]
            th = np.arctan2(yy, xx)
            wob = 1 + 0.07 * np.sin(2 * th + r.uniform(0, 6)) + 0.05 * np.sin(3 * th + r.uniform(0, 6))
            q = np.hypot(xx, yy * (1 - 0.10 * (yy > 0))) / wob
            stamp(h, np.sqrt(np.clip(1 - q * q, 0, 1)) * rad / 17, x, y)
            stamp(cover, smooth(1.04 - q, 0, 0.12), x, y)
    h = ndi.gaussian_filter(h, 0.6, mode="wrap")
    nrm = normal_from_height(h, 3.0)
    save("droplets", np.dstack([nrm[..., 0], nrm[..., 1], cover, h]))


# ---------------------------------------------------------------- decals (RGBA)

def decal(name, rgb, alpha):
    a = np.clip(alpha, 0, 1)
    save(name, np.dstack([np.broadcast_to(np.asarray(rgb, float), a.shape + (3,)) if np.ndim(rgb) == 1 else rgb, a]))


def radial(n):
    yy, xx = np.mgrid[-1:1:n * 1j, -1:1:n * 1j]
    return xx, yy, np.hypot(xx, yy)


def water_stains():
    for i in range(2):
        n = 1024
        xx, yy, d = radial(n)
        warp = (spectral(n, 1.8, 40 + i, 2) - 0.5) * 0.9 + (spectral(n, 1.2, 50 + i, 8) - 0.5) * 0.16
        rings = np.zeros((n, n))
        fill = np.zeros((n, n))
        r = rng(60 + i)
        for rad in (0.70, 0.55, 0.43, 0.24):
            q = np.hypot(xx - r.normal(0, 0.06), yy - r.normal(0, 0.06)) + warp * 0.55
            rings += np.exp(-((q - rad) / 0.012) ** 2) * r.uniform(0.35, 0.8) + np.exp(-np.clip(rad - q, 0, 9) / 0.05) * (q < rad) * 0.30
            fill = np.maximum(fill, smooth(rad - q, 0, 0.10))
        a = (np.clip(rings, 0, 1) * 0.62 + fill * 0.20) * (0.65 + 0.35 * spectral(n, 1.0, 70 + i, 10)) * smooth(1 - d, 0.0, 0.16)
        t = np.clip(rings, 0, 1)[..., None]
        decal(f"water_stain_{i}", np.array([0.42, 0.29, 0.15]) * (1 - t) + np.array([0.26, 0.15, 0.06]) * t, a)


def drip_streaks():
    """Dirty water that ran down a wall from the top edge."""
    n = 1024
    r = rng(81)
    col = ndi.gaussian_filter1d(r.random(n) ** 5, 2.2, mode="wrap")
    col = norm(col) * 0.75 + norm(ndi.gaussian_filter1d(r.random(n), 28)) * 0.35
    length = np.clip(ndi.gaussian_filter1d(r.random(n), 5) * 1.5 - 0.25, 0.08, 1)
    y = np.linspace(0, 1, n)[:, None]
    a = col[None, :] * smooth(length[None, :] - y, 0, 0.35) * (0.55 + 0.45 * spectral(n, 1.0, 82, 6))
    x = np.linspace(0, 1, n)[None, :]
    a *= smooth(x, 0, 0.15) * smooth(1 - x, 0, 0.15)
    decal("drip_streaks", [0.25, 0.17, 0.09], a * 1.1)


def cup_rings():
    n = 512
    xx, yy, _ = radial(n)
    a = np.zeros((n, n))
    r = rng(91)
    for cx, cy, v in ((-0.12, 0.05, 1.0), (0.18, -0.16, 0.5), (0.02, 0.26, 0.32)):
        th = np.arctan2(yy - cy, xx - cx)
        d = np.hypot(xx - cx, yy - cy)
        gap = np.clip(0.55 + 0.6 * np.sin(th + r.uniform(0, 6)) + 0.3 * np.sin(3 * th + r.uniform(0, 6)), 0, 1)
        a = np.maximum(a, (np.exp(-((d - 0.56) / 0.013) ** 2) * 0.9 + np.exp(-((d - 0.53) / 0.035) ** 2) * 0.35) * gap * v)
    decal("cup_rings", [0.09, 0.045, 0.018], a * (0.5 + 0.5 * spectral(n, 1.1, 92, 5)))


def burns():
    """Cigarette burns: a long one from the edge and three dabs."""
    n = 512
    xx, yy, _ = radial(n)
    r = rng(101)
    core = np.zeros((n, n))
    halo = np.zeros((n, n))
    for cx, cy, ax, ay, rot in ((-0.45, -0.1, 0.33, 0.055, 0.12), (0.30, 0.35, 0.06, 0.055, 0), (0.52, 0.10, 0.05, 0.06, 0.4), (0.12, -0.5, 0.17, 0.05, -0.5)):
        u = (xx - cx) * np.cos(rot) + (yy - cy) * np.sin(rot)
        v = -(xx - cx) * np.sin(rot) + (yy - cy) * np.cos(rot)
        q = np.hypot(u / ax, v / ay) + (spectral(n, 1.2, int(r.integers(1e6)), 8) - 0.5) * 0.5
        core = np.maximum(core, smooth(1.15 - q, 0, 0.4))
        halo = np.maximum(halo, smooth(2.3 - q, 0, 1.4))
    rgb = np.array([0.20, 0.10, 0.04])[None, None] * (1 - core[..., None]) + np.array([0.012, 0.010, 0.009]) * core[..., None]
    decal("burns", rgb, np.maximum(core * 0.97, halo * 0.55))


def hand_grime():
    """Soft brown grease where hands touch every day."""
    n = 512
    _, _, d = radial(n)
    a = smooth(1 - d, 0, 0.9) * (0.35 + 0.9 * smooth(spectral(n, 1.4, 111, 4), 0.35, 0.75))
    decal("hand_grime", [0.11, 0.075, 0.045], a * 0.75)


def corner_dirt():
    """Dark line that collects where a floor meets a wall. Top edge is the wall."""
    n = 1024
    y = np.linspace(0, 1, 256)[:, None]
    w = 0.25 + 0.75 * norm(ndi.gaussian_filter1d(rng(121).random(n), 14, mode="wrap"))[None, :]
    a = np.exp(-y / (0.10 + 0.22 * w)) * (0.45 + 0.55 * spectral(1024, 0.9, 122, 12)[:256])
    decal("corner_dirt", [0.055, 0.042, 0.030], a * 0.95)


# ---------------------------------------------------------------- floor maps

def floor_maps():
    """Traffic wear for the lobby floor (4.2 x 3.0 m) and the desk side (4.2 x 2.6 m).
    R worn, G wet, B grime. Door is at the far right of the lobby."""
    def path(w, h, pts, width, seed):
        im = Image.new("F", (w, h), 0)
        d = ImageDraw.Draw(im)
        r = rng(seed)
        for _ in range(60):
            q = [(px * w + r.normal(0, width), py * h + r.normal(0, width * 0.6)) for px, py in pts]
            d.line(q, fill=1.0, width=int(width * 0.4))
        return ndi.gaussian_filter(np.asarray(im), width * 0.55)

    w, h = 1024, 736
    nz = spectral(1024, 1.3, 131, 4)[:h]
    worn = path(w, h, [(0.79, 0.03), (0.74, 0.35), (0.58, 0.72), (0.52, 0.98)], 60, 132)
    counter = path(w, h, [(0.2, 0.93), (0.8, 0.93)], 46, 133) * 0.8
    worn = np.clip(np.maximum(worn, counter) * (0.6 + 0.8 * nz), 0, 1)
    yy, xx = np.mgrid[0:h, 0:w]
    near_door = np.exp(-(((xx / w - 0.79) / 0.16) ** 2 + ((yy / h - 0.12) / 0.30) ** 2))
    wet = smooth(near_door * 1.25 + (nz - 0.5) * 0.9 + worn * 0.18, 0.42, 0.56)
    edge = np.minimum(np.minimum(xx / w * 4.2, (1 - xx / w) * 4.2), np.minimum(yy / h * 3.0, (1 - yy / h) * 3.0))
    grime = np.clip(np.exp(-edge / 0.10) * 0.9 + (1 - worn) * 0.25 * nz, 0, 1)
    save("lobby_floor_map", np.dstack([worn, wet, grime]))
    w, h = 1024, 634
    nz = spectral(1024, 1.3, 141, 4)[:h]
    worn = path(w, h, [(0.97, 0.62), (0.75, 0.55), (0.50, 0.34), (0.42, 0.36)], 70, 142)
    stand = path(w, h, [(0.40, 0.33), (0.60, 0.33)], 60, 143)
    worn = np.clip(np.maximum(worn, stand) * (0.55 + 0.8 * nz), 0, 1)
    yy, xx = np.mgrid[0:h, 0:w]
    edge = np.minimum(np.minimum(xx / w * 4.2, (1 - xx / w) * 4.2), (1 - yy / h) * 2.6)
    save("desk_floor_map", np.dstack([worn, np.zeros_like(worn), np.clip(np.exp(-edge / 0.12) * 0.8 + 0.25 * nz, 0, 1)]))


def puddles():
    """Standing water on the lot. Shallow depth field, thresholded in the shader."""
    n = 1024
    a = spectral(n, 1.75, 151, 2) * 0.72 + spectral(n, 1.1, 152, 10) * 0.28
    save("puddle_depth", np.dstack([norm(a)] * 3))


# ---------------------------------------------------------------- paper

def font(size, bold=False, mono=False):
    return ImageFont.truetype(FONT_DIR + ("DejaVuSansMono" if mono else "DejaVuSans") + ("-Bold" if bold else "") + ".ttf", size)


def paper(w, h, base, seed):
    m = max(w, h)
    m += m % 2
    fibre = spectral(m, 0.6, seed, 30)[:h, :w] * 0.05 + spectral(m, 1.7, seed + 1)[:h, :w] * 0.09
    return Image.fromarray(((np.asarray(base)[None, None] * (0.90 + fibre[..., None])).clip(0, 1) * 255).astype(np.uint8))


def aged(im, seed, amount=0.25):
    a = np.asarray(im).astype(float) / 255
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    e = np.minimum(np.minimum(xx, w - xx), np.minimum(yy, h - yy)) / min(w, h)
    m = max(w, h) + max(w, h) % 2
    k = np.exp(-e / 0.05) * 0.6 + smooth(spectral(m, 1.6, seed)[:h, :w], 0.55, 0.9) * 0.7
    a *= 1 - (k * amount)[..., None] * np.array([0.35, 0.6, 1.0])
    return a


def signs():
    # rate card on the wall
    im = paper(900, 1200, (0.93, 0.91, 0.84), 201)
    d = ImageDraw.Draw(im)
    ink = (38, 36, 40)
    d.text((450, 110), "ROOM RATES", font=font(84, True), fill=(130, 26, 22), anchor="mm")
    d.line((90, 180, 810, 180), fill=ink, width=5)
    y = 270
    for a, b in (("SINGLE", "$48"), ("WEEKLY", "$240"), ("EXTRA TOWELS", "$2"), ("LOST KEY", "$15")):
        d.text((100, y), a, font=font(54, True), fill=ink, anchor="lm")
        d.text((800, y), b, font=font(58, True), fill=ink, anchor="rm")
        y += 112
    d.line((90, 720, 810, 720), fill=ink, width=5)
    for i, t in enumerate(("CHECK OUT 11 AM", "PHOTO ID REQUIRED", "PAY BEFORE KEY", "NO REFUNDS AFTER MIDNIGHT")):
        d.text((450, 800 + i * 88), t, font=font(44, True), fill=ink, anchor="mm")
    save("sign_rates", aged(im, 202, 0.55))
    # small taped note on the security glass
    im = paper(700, 420, (0.94, 0.93, 0.88), 203)
    d = ImageDraw.Draw(im)
    d.text((350, 130), "RING BELL", font=font(92, True), fill=ink, anchor="mm")
    d.text((350, 255), "FOR NIGHT CLERK", font=font(56, True), fill=ink, anchor="mm")
    d.text((350, 340), "after 11 PM", font=font(44), fill=ink, anchor="mm")
    save("sign_bell", aged(im, 204, 0.45))
    # heater note
    im = paper(600, 380, (0.95, 0.90, 0.55), 205)
    d = ImageDraw.Draw(im)
    d.text((300, 140), "HEATER", font=font(92, True), fill=ink, anchor="mm")
    d.text((300, 255), "OUT OF ORDER", font=font(62, True), fill=ink, anchor="mm")
    save("sign_heater", aged(im, 206, 0.4))
    # office door lettering, white on clear, seen from inside it reads mirrored
    im = Image.new("L", (1024, 256), 0)
    ImageDraw.Draw(im).text((512, 128), "OFFICE", font=font(190, True), fill=255, anchor="mm")
    a = np.asarray(im) / 255.0
    wear = smooth(spectral(1024, 1.0, 207, 10)[:256], 0.30, 0.42)
    decal("door_lettering", [0.86, 0.84, 0.78], a * wear)


def registration_card():
    im = paper(1024, 640, (0.90, 0.92, 0.86), 211)
    d = ImageDraw.Draw(im)
    ink = (52, 78, 70)
    d.text((512, 52), "GUEST REGISTRATION", font=font(44, True), fill=ink, anchor="mm")
    d.line((40, 90, 984, 90), fill=ink, width=4)
    rows = ((("NAME", 40, 984),), (("HOME ADDRESS", 40, 984),), (("CITY", 40, 560), ("STATE", 600, 984)), (("CAR / MAKE", 40, 480), ("PLATE NO.", 520, 984)), (("ROOM", 40, 300), ("RATE", 340, 600), ("DATE", 640, 984)), (("SIGNATURE", 40, 984),))
    for i, row in enumerate(rows):
        y = 172 + i * 82
        for t, x0, x1 in row:
            d.line((x0, y, x1, y), fill=ink, width=2)
            d.text((x0, y - 46), t, font=font(17), fill=ink)
    save("registration_card", aged(im, 212, 0.3))


def hall_signs():
    im = Image.new("RGB", (600, 340), (28, 5, 4))
    d = ImageDraw.Draw(im)
    d.text((300, 168), "EXIT", font=font(205, True), fill=(255, 58, 34), anchor="mm")
    a = np.asarray(im).astype(float) / 255
    # one of the two bulbs behind the sign is weaker
    a *= (0.55 + 0.45 * np.linspace(1, 0.35, 600))[None, :, None]
    save("exit_sign", a * (0.88 + 0.2 * spectral(600, 1.4, 311, 3)[:340, :, None]))
    im = paper(800, 280, (0.80, 0.86, 0.90), 312)
    d = ImageDraw.Draw(im)
    d.text((400, 104), "ICE", font=font(150, True), fill=(28, 66, 118), anchor="mm")
    d.text((400, 222), "GUESTS ONLY", font=font(50, True), fill=(28, 66, 118), anchor="mm")
    save("ice_sign", aged(im, 313, 0.6))


def hall_floor_map():
    """Traffic wear for the hall, 13.2 x 1.5 m: one path down the middle, turning off at every door."""
    w, h = 2048, 236
    nz = spectral(2048, 1.3, 321, 4)[:h]
    yy, xx = np.mgrid[0:h, 0:w]
    y = yy / h * 1.52
    x = xx / w * 13.22
    line = 0.76 + 0.10 * np.sin(x * 0.9)
    worn = np.exp(-(((y - line) / 0.27) ** 2))
    for i in range(3):
        for cx, wall in ((2.44 + 3.9 * i, 0.0), (4.62 + 3.9 * i, 1.52)):
            worn = np.maximum(worn, np.exp(-(((x - cx) / 0.30) ** 2 + ((y - wall) / 0.55) ** 2)) * 0.9)
    worn = np.clip(worn * (0.55 + 0.8 * nz), 0, 1)
    edge = np.minimum(y, 1.52 - y)
    save("hall_floor_map", np.dstack([worn, np.zeros_like(worn), np.clip(np.exp(-edge / 0.09) * 0.9 + 0.25 * nz, 0, 1)]))


def key_tags():
    """Twelve diamond key tags, 4 x 3. The board uses as many as there are rooms."""
    s = 256
    sheet = np.zeros((s * 3, s * 4, 3))
    for i in range(12):
        im = Image.fromarray((np.full((s, s, 3), (0.42, 0.055, 0.045)) * 255).astype(np.uint8))
        d = ImageDraw.Draw(im)
        d.text((128, 118), str(i + 1), font=font(118 if i < 9 else 96, True), fill=(226, 208, 170), anchor="mm")
        d.text((128, 200), "MOTEL", font=font(22, True), fill=(226, 208, 170), anchor="mm")
        a = np.asarray(im) / 255.0
        a = a * (0.8 + 0.25 * spectral(s, 1.2, 220 + i, 3)[..., None])
        rub = smooth(spectral(s, 1.0, 240 + i, 8), 0.70, 0.85)[..., None]
        sheet[(i // 4) * s:(i // 4 + 1) * s, (i % 4) * s:(i % 4 + 1) * s] = a * (1 - rub * 0.35) + np.array([0.30, 0.10, 0.08]) * rub * 0.35
    save("key_tags", sheet)




def framed_print():
    """Sun-faded forest road for the lobby frame, cropped from the CC0 postcard set."""
    im = Image.open("assets/polyhaven/models/postcard_set_01/textures/postcard_set_01_diff_2k.jpg").convert("RGB")
    im = im.crop((1592, 50, 1996, 281)).resize((1010, 590), Image.BICUBIC)
    a = np.asarray(im) / 255.0
    grey = a.mean(axis=2, keepdims=True)
    a = (grey * 0.45 + a * 0.55) * 0.72 + 0.16
    a *= np.array([0.92, 1.0, 0.98])
    save("framed_print", a * (0.93 + 0.1 * spectral(1010, 1.6, 261)[:590, :, None]))


def grille():
    """Speak-through plate: a disc drilled with holes. Alpha is the metal."""
    n = 512
    xx, yy, d = radial(n)
    a = np.where(d < 0.97, 1.0, 0.0)
    for ring, count in ((0.0, 1), (0.20, 6), (0.40, 12), (0.60, 18), (0.80, 24)):
        for k in range(count):
            t = 2 * np.pi * k / count
            a = np.minimum(a, smooth(np.hypot(xx - ring * np.cos(t), yy - ring * np.sin(t)), 0.062, 0.074))
    save("grille", np.dstack([np.ones((n, n, 3)) * 0.8, a]))


def road_paint():
    """Worn paint: one white parking line and a double yellow road line."""
    n = 1024
    chip = smooth(spectral(n, 1.0, 271, 8), 0.40, 0.56) * 0.85 + smooth(spectral(n, 0.6, 272, 60), 0.5, 0.8) * 0.15
    x = np.linspace(-1, 1, 64)[None, :]
    a = chip[:, :64] * smooth(1 - np.abs(x), 0, 0.12)
    y = np.linspace(-1, 1, n)[:, None]
    decal("parking_line", [0.62, 0.60, 0.52], a * smooth(1 - np.abs(y), 0, 0.01))
    x = np.linspace(-1, 1, 128)[None, :]
    band = smooth(0.30 - np.abs(np.abs(x) - 0.62), 0, 0.05)
    decal("road_line", [0.62, 0.42, 0.06], chip[:, 100:228] * band)


def day_note():
    """The day clerk's typed notes on the clipboard."""
    im = paper(800, 1050, (0.92, 0.91, 0.86), 281)
    d = ImageDraw.Draw(im)
    ink = (40, 40, 48)
    lines = ["NIGHT DESK", "", "Rooms 2 and 5 are taken.", "2 pays weekly.  5 sleeps", "with the TV on.", "", "ID first. Cash before key.",
             "Rent is 144, envelope by 6.", "No excuses this week.", "", "Towels: closet out back.", "Breaker: wall next to it.", "Lobby heater still dead.", "",
             "If the phone rings and nobody", "talks, hang up."]
    for i, t in enumerate(lines):
        d.text((70 + (i % 3), 84 + i * 58), t, font=font(44 if i == 0 else 33, i == 0, True), fill=ink, anchor="lm")
    save("day_note", aged(im, 282, 0.3))


def smudge_rough():
    save("smudge_rough", np.dstack([0.55 + 0.45 * smooth(spectral(512, 1.3, 291, 4), 0.3, 0.8)] * 3))


def scribble(d, r, x, y, w, size, ink):
    """Handwriting seen from a normal distance: joined strokes, not letters."""
    while w > size:
        word = min(w, r.uniform(2.0, 5.5) * size)
        t = np.arange(0, word, 1.5)
        up = np.sin(t / size * 5.2 + r.uniform(0, 6)) * 0.30 + np.sin(t / size * 8.7 + r.uniform(0, 6)) * 0.16
        for _ in range(int(word / size)):
            c = r.uniform(0, word)
            up += np.exp(-((t - c) / (size * 0.13)) ** 2) * r.choice([0.55, 0.75, -0.6])
        d.line([(x + a + b * size * 0.22, y - b * size * 0.55) for a, b in zip(t, up)], fill=ink, width=3, joint="curve")
        x += word + size * 0.7
        w -= word + size * 0.7


def guest_page():
    """The open page of the guest book: name, room, time in."""
    r = rng(301)
    im = paper(790, 1130, (0.90, 0.88, 0.79), 302)
    d = ImageDraw.Draw(im)
    for k, (x, t) in enumerate(((40, "NAME"), (440, "ROOM"), (590, "IN"))):
        d.text((x, 58), t, font=font(26, True), fill=(90, 70, 60), anchor="lm")
    for i in range(20):
        y = 96 + i * 50
        d.line([(24, y), (770, y)], fill=(150, 165, 185), width=2)
    for x in (420, 570):
        d.line([(x, 34), (x, 1100)], fill=(190, 120, 110), width=2)
    for i in range(11):
        ink = [(35, 45, 110), (30, 30, 36), (35, 45, 110), (80, 30, 34)][r.integers(0, 4)]
        size = r.uniform(17, 25)
        y = 134 + i * 50
        scribble(d, r, 44 + r.uniform(0, 14), y, r.uniform(220, 340), size, ink)
        scribble(d, r, 470, y, size * 1.6, size * 0.8, ink)
        scribble(d, r, 606, y, 110, size * 0.8, ink)
    save("guest_page", aged(im, 303, 0.35))


def wall_papers():
    """Paper on the wall behind the desk."""
    import calendar as cal
    im = paper(840, 1200, (0.93, 0.92, 0.87), 311)
    d = ImageDraw.Draw(im)
    d.rectangle([0, 0, 840, 420], fill=(120, 60, 42))
    d.text((420, 170), "HOLLIS & SON", font=font(72, True), fill=(240, 225, 190), anchor="mm")
    d.text((420, 260), "PLUMBING  HEATING", font=font(44), fill=(240, 225, 190), anchor="mm")
    d.text((420, 330), "we answer nights", font=font(30), fill=(225, 205, 170), anchor="mm")
    d.text((420, 480), "NOVEMBER", font=font(60, True), fill=(120, 40, 32), anchor="mm")
    for c, t in enumerate("SMTWTFS"):
        d.text((90 + c * 110, 560), t, font=font(34, True), fill=(60, 56, 50), anchor="mm")
    cal.setfirstweekday(6)
    for row, week in enumerate(cal.monthcalendar(1997, 11)):
        for c, day in enumerate(week):
            if day:
                x, y = 90 + c * 110, 640 + row * 92
                d.text((x, y), str(day), font=font(44), fill=(50, 48, 46), anchor="mm")
                if day < 24:
                    d.line([(x - 34, y + 30), (x + 34, y - 30)], fill=(70, 40, 120), width=5)
    save("calendar", aged(im, 312, 0.4))

    im = paper(1188, 840, (0.92, 0.92, 0.88), 321)
    d = ImageDraw.Draw(im)
    ink = (40, 40, 44)
    d.text((594, 70), "IN CASE OF FIRE", font=font(56, True), fill=(165, 30, 24), anchor="mm")
    for i in range(6):
        x = 330 + i * 125
        d.rectangle([x, 190, x + 125, 400], outline=ink, width=5)
        d.text((x + 62, 290), str(i + 1), font=font(46, True), fill=ink, anchor="mm")
        d.rectangle([x + 40, 396, x + 85, 404], fill=(235, 235, 225))
    d.rectangle([110, 190, 330, 560], outline=ink, width=5)
    d.text((220, 370), "OFFICE", font=font(36, True), fill=ink, anchor="mm")
    d.rectangle([330, 400, 1080, 480], outline=ink, width=5)
    d.line([(400, 440), (1120, 440)], fill=(165, 30, 24), width=8)
    d.polygon([(1150, 440), (1110, 420), (1110, 460)], fill=(165, 30, 24))
    d.text((594, 640), "Leave by the nearest exit. Knock on every door.", font=font(32), fill=ink, anchor="mm")
    d.text((594, 700), "Count your guests in the parking lot.", font=font(32), fill=ink, anchor="mm")
    save("fire_plan", aged(im, 322, 0.35))

    im = paper(864, 1116, (0.93, 0.92, 0.86), 331)
    d = ImageDraw.Draw(im)
    for k in (28, 44):
        d.rectangle([k, k, 864 - k, 1116 - k], outline=(70, 96, 84), width=5 if k == 28 else 2)
    d.text((432, 170), "LODGING LICENSE", font=font(58, True), fill=(50, 74, 64), anchor="mm")
    for i, t in enumerate(["This establishment is licensed to let", "SIX (6) ROOMS", "to the travelling public."]):
        d.text((432, 330 + i * 80), t, font=font(48 if i == 1 else 32, i == 1), fill=ink, anchor="mm")
    r = rng(332)
    d.line([(150, 860), (430, 860)], fill=ink, width=2)
    scribble(d, r, 170, 846, 230, 34, (30, 40, 100))
    d.text((290, 890), "County clerk", font=font(24), fill=ink, anchor="mm")
    d.ellipse([560, 740, 760, 940], outline=(150, 50, 40), width=6)
    d.ellipse([585, 765, 735, 915], outline=(150, 50, 40), width=3)
    save("licence", aged(im, 333, 0.45))


def rent_envelope():
    im = paper(940, 420, (0.80, 0.72, 0.55), 341)
    d = ImageDraw.Draw(im)
    r = rng(342)
    d.line([(0, 6), (470, 190), (940, 6)], fill=(150, 130, 96), width=3)
    d.text((610, 270), "RENT", font=font(84, True), fill=(36, 36, 44), anchor="mm")
    scribble(d, r, 500, 356, 260, 32, (36, 36, 44))
    save("rent_envelope", aged(im, 343, 0.5))


def treeline():
    """A far row of trees against the night sky, only ever seen as a shape."""
    w, h = 4096, 256
    r = rng(351)
    x = np.arange(w)
    base = 34 + 40 * spectral(w, 1.9, 352, 2)[0] + 16 * np.interp(x, np.linspace(0, w, 60), r.random(60))
    im = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(im)
    d.polygon([(0, h)] + [(int(a), h - b) for a, b in zip(x, base)] + [(w, h)], fill=255)
    density = np.interp(np.arange(w), np.linspace(0, w, 24), r.random(24))
    for _ in range(620):
        cx = r.uniform(0, w)
        if r.random() > density[int(cx)] * 1.5:
            continue
        top = base[int(cx)] + r.uniform(20, 120) * density[int(cx)]
        half = r.uniform(5, 14)
        if r.random() < 0.7:  # fir
            for t in np.linspace(0, 1, 11):
                y = h - top * (1 - t)
                s = half * (0.12 + t) * r.uniform(0.75, 1.15)
                d.polygon([(cx - s, y + 9), (cx + s, y + 9), (cx + r.normal(0, 1), y - 9)], fill=255)
        else:  # bare crown
            for _ in range(40):
                a, q = r.uniform(0, 6.28), r.random() ** 0.5 * half * 1.7
                d.ellipse([cx + np.cos(a) * q - 3, h - top * 0.8 + np.sin(a) * q - 3, cx + np.cos(a) * q + 3, h - top * 0.8 + np.sin(a) * q + 3], fill=255)
            d.line([(cx, h), (cx, h - top * 0.8)], fill=255, width=3)
    save("treeline", np.dstack([np.broadcast_to([0.045, 0.050, 0.062], (h, w, 3)), np.asarray(im) / 255.0]))


def sign_glow():
    """The lit sign as a light source, so wet ground reflects letters, not a block."""
    w, h = 512, 256
    k = 4
    im = Image.new("L", (w * k, h * k), 0)
    d = ImageDraw.Draw(im)

    def text(t, cx, cy, tall, wide):
        f = font(400)
        box = f.getbbox(t)
        one = Image.new("L", (box[2] - box[0], box[3] - box[1]), 0)
        ImageDraw.Draw(one).text((-box[0], -box[1]), t, font=f, fill=255)
        # keep the outline only: the tubes are thin strokes
        one = one.resize((int(wide * w * k), int(tall * h * k)), Image.LANCZOS)
        im.paste(one, (int(cx * w * k) - one.width // 2, int(cy * h * k) - one.height // 2), one)

    text("MOTEL", 0.5, 0.33, 0.44, 0.84)
    text("VACANCY", 0.655, 0.83, 0.15, 0.50)
    d.rounded_rectangle([14, 14, w * k - 14, h * k - 14], 60, outline=130, width=10)
    a = np.asarray(im.resize((w, h), Image.LANCZOS)) / 255.0
    a = np.clip(ndi.gaussian_filter(a, 1.2) + ndi.gaussian_filter(a, 9) * 0.35, 0, 1)
    save("sign_glow", np.dstack([a] * 3))


ALL = [macro_noise, scratches, smears, droplets, water_stains, drip_streaks, cup_rings, burns, hand_grime,
       corner_dirt, floor_maps, puddles, signs, registration_card, key_tags, framed_print, grille, road_paint, day_note,
       smudge_rough, guest_page, wall_papers, rent_envelope, treeline, sign_glow, hall_signs, hall_floor_map]


def run(name):
    globals()[name]()


if __name__ == "__main__":
    wanted = sys.argv[1:] or [f.__name__ for f in ALL]
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(run, wanted))
