"""Paints the surfaces every map, person and gun is covered in, from nothing but noise.

    python3 tools/make_surfaces.py

Writes textures/surfaces.png, one square per surface from top to bottom, in the order of `Looks`.
Red is how light the surface is (128 leaves the color alone), green and blue are its bumps, and
alpha is where the paint or the plaster has gone. Also draws textures/branch.png for the pines.
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N = 512
rng = np.random.default_rng(11)


def noise(scale, power=2.0, stretch=(1, 1), seed=None):
    """Seamless cloud noise from 0 to 1. `scale` is the size of the largest blobs, as a share of the tile."""
    r = np.random.default_rng(seed) if seed is not None else rng
    f = np.fft.fft2(r.standard_normal((N, N)))
    y = np.fft.fftfreq(N)[:, None] * N * stretch[0]
    x = np.fft.fftfreq(N)[None, :] * N * stretch[1]
    d = np.hypot(x, y)
    low = 1.0 / scale
    amp = np.where(d < 0.5, 0, 1.0 / np.maximum(d, low) ** power)
    out = np.real(np.fft.ifft2(f * amp))
    # Spread evenly, so thresholds mean a share of the area.
    order = np.argsort(out, axis=None)
    flat = np.empty(N * N)
    flat[order] = np.linspace(0, 1, N * N)
    return flat.reshape(N, N)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur(a, r):
    y = np.fft.fftfreq(N)[:, None]
    x = np.fft.fftfreq(N)[None, :]
    return np.real(np.fft.ifft2(np.fft.fft2(a) * np.exp(-2 * (np.pi * r) ** 2 * (x * x + y * y))))


def cracks(count, seed):
    """Thin wandering lines, wrapped round the edges."""
    r = np.random.default_rng(seed)
    out = np.zeros((N, N))
    for _ in range(count):
        x, y, a = r.random() * N, r.random() * N, r.random() * 6.28
        turn = a
        for _ in range(r.integers(120, 420)):
            a += r.normal() * 0.13 - 0.02 * np.sin(a - turn)
            x += np.cos(a)
            y += np.sin(a)
            out[int(y) % N, int(x) % N] = 1
    return out


def pack(light, height, wear, deep):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * deep
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * deep
    n = np.sqrt(dx * dx + dy * dy + 1)
    a = np.stack([light, 0.5 - dx / n * 0.5, 0.5 + dy / n * 0.5, wear], -1)
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), 'RGBA')


yy, xx = np.mgrid[0:N, 0:N] / N
grit = noise(0.01, 0.4)
fine = noise(0.03, 1.2)


def paint():
    h = noise(0.12, 1.6) * 0.4 + grit * 0.25
    scratch = step(0.985, 1.0, noise(0.3, 1.4, (0.12, 1.6)))
    return pack(0.46 + noise(0.4) * 0.07 + grit * 0.05 + scratch * 0.12, h, step(0.93, 0.96, noise(0.12, 1.5)), 1.5)


def plaster():
    gone = noise(0.35, 1.9)
    flake = step(0.86, 0.875, gone * 0.93 + fine * 0.07)
    lines = cracks(5, 3)
    soft = blur(lines, 1.0) * 2.2
    stain = noise(0.3, 1.8, (1.6, 0.25))
    light = 0.36 + noise(0.5) * 0.12 + stain * 0.1 + grit * 0.06 - soft * 0.22
    height = noise(0.08, 1.4) * 0.5 + grit * 0.25 - flake * 1.6 - soft * 1.5
    return pack(light, height, flake, 2.2)


def brick():
    rows, across = 20, 8
    row = np.floor(yy * rows)
    u = xx * across + (row % 2) * 0.5
    fx, fy = u % 1, (yy * rows) % 1
    wob = (noise(0.03, 1.5) - 0.5) * 0.05
    edge = np.minimum(np.minimum(fx, 1 - fx) * 2.5, np.minimum(fy, 1 - fy)) + wob
    body = step(0.05, 0.13, edge)
    ids = (row * 57 + np.floor(u) % across * 131).astype(int)
    each = np.random.default_rng(5).random(6000)[ids % 6000]
    light = body * (0.3 + each * 0.2 + fine * 0.1 + grit * 0.06) + (1 - body) * 0.5 * (0.7 + grit * 0.4)
    height = body * (1.5 + each * 0.4) + noise(0.05, 1.3) * 0.7 * body + grit * 0.3
    return pack(light - 0.08 * noise(0.5, 2, (1.2, 0.4)), height, 1 - body, 2.6)


def steel():
    rust = noise(0.25, 1.7)
    run = noise(0.3, 1.7, (1.8, 0.2))
    gone = step(0.77, 0.86, rust * 0.6 + run * 0.4 + (fine - 0.5) * 0.12)
    light = 0.42 + run * 0.1 + grit * 0.04 + gone * (fine - 0.6) * 0.35
    return pack(light, gone * (0.5 + fine * 1.4) + grit * 0.12 + noise(0.3) * 0.8, gone, 1.6)


def planks():
    boards = 8
    row = np.floor(yy * boards)
    fy = (yy * boards) % 1
    each = np.random.default_rng(8).random(boards)[row.astype(int)]
    grain = noise(0.5, 1.4, (0.12, 1.7))
    thin = noise(0.12, 1.0, (0.06, 1.0))
    gap = 1 - step(0.02, 0.07, np.minimum(fy, 1 - fy))
    butt = np.minimum(np.abs(xx - each), 1 - np.abs(xx - each))
    gap = np.maximum(gap, 1 - step(0.002, 0.005, butt))
    nails = np.zeros((N, N))
    light = 0.3 + each * 0.12 + grain * 0.16 + thin * 0.08 - gap * 0.3
    height = grain * 0.7 + thin * 0.5 - gap * 3 + nails
    return pack(light, height, step(0.8, 0.95, grain * 0.5 + noise(0.3) * 0.5), 1.7)


def cloth():
    folds = noise(0.22, 2.3, (1.2, 0.8))
    weave = 0.5 + 0.25 * np.sin(xx * N * np.pi / 2) + 0.25 * np.sin(yy * N * np.pi / 2)
    light = 0.36 + folds * 0.16 + weave * 0.05 + noise(0.25) * 0.08
    return pack(light, folds * 11 + weave * 0.35, step(0.8, 0.95, noise(0.2)), 1.5)


def dirt():
    lump = noise(0.12, 1.7)
    stones = step(0.8, 0.86, noise(0.028, 1.7))
    light = 0.3 + lump * 0.12 + fine * 0.12 + stones * (0.12 + grit * 0.1)
    return pack(light, lump * 3 + fine * 1.2 + stones * 1.3, stones, 1.8)


def turf():
    """Dead grass and needles lying every way."""
    img = Image.new('L', (N * 3, N * 3), 60)
    d = ImageDraw.Draw(img)
    r = np.random.default_rng(4)
    for i in range(5200):
        x, y, a, l = r.random() * N, r.random() * N, r.random() * 6.28, r.uniform(8, 30)
        s = int(r.uniform(50, 215) * (0.45 + 0.55 * i / 5200))
        for ox in (0, N, 2 * N):
            for oy in (0, N, 2 * N):
                d.line([x + ox, y + oy, x + ox + np.cos(a) * l, y + oy + np.sin(a) * l], fill=s, width=1 if i % 3 else 2)
    g = np.asarray(img.crop((N, N, 2 * N, 2 * N)), float) / 255
    return pack(0.2 + g * 0.36 + noise(0.3) * 0.1, blur(g, 0.7) * 3 + noise(0.2) * 3, step(0.6, 0.8, noise(0.25)), 1.7)


def paving():
    chips = noise(0.012, 0.9)
    lines = blur(cracks(7, 21), 0.8) * 1.8
    light = 0.37 + (chips - 0.5) * 0.16 + noise(0.5) * 0.12 - lines * 0.28 - step(0.8, 0.95, noise(0.3)) * 0.07
    return pack(light, chips * 1.1 + noise(0.3) * 1.5 - lines * 2, step(0.55, 0.75, noise(0.6, 2.4)), 1.5)


def sheet():
    wave = 0.5 + 0.5 * np.cos(xx * 2 * np.pi * 14)
    wave = step(0.1, 0.9, wave)
    run = noise(0.3, 1.8, (2.2, 0.15))
    gone = step(0.72, 0.84, run * 0.65 + noise(0.2) * 0.35 + (fine - 0.5) * 0.1)
    seam = 1 - step(0.004, 0.012, np.abs(yy - 0.5))
    light = 0.36 + wave * 0.1 + run * 0.07 - seam * 0.16 + gone * (fine - 0.6) * 0.3
    return pack(light, wave * 7 + gone * fine - seam * 2, gone, 1.0)


def bark():
    ridge = noise(0.07, 1.6, (1.7, 0.35))
    return pack(0.22 + ridge * 0.34 + grit * 0.06, ridge * 7, step(0.75, 0.9, noise(0.3)), 1.5)


def gunmetal():
    brushed = noise(0.2, 0.8, (0.08, 1.6))
    scratch = step(0.982, 0.997, noise(0.3, 1.2, (0.1, 1.5)))
    return pack(0.45 + noise(0.3) * 0.06 + brushed * 0.03 + scratch * 0.22, grit * 0.18 + brushed * 0.12, step(0.8, 0.95, noise(0.2)), 1.0)


def skin():
    pores = noise(0.015, 1.0)
    return pack(0.43 + noise(0.2) * 0.12 + pores * 0.05 - step(0.72, 0.95, noise(0.12)) * 0.1, pores * 0.5 + noise(0.06) * 1.2, step(0.7, 0.9, noise(0.15)), 1.2)


def branch():
    """One drooping pine bough seen from above, tip to the right."""
    big = 1024
    img = Image.new('RGBA', (big, big // 2), (38, 46, 32, 0))
    d = ImageDraw.Draw(img)
    r = np.random.default_rng(2)
    mid = big // 4

    def needles(x0, y0, x1, y1, long, thick):
        steps = int(np.hypot(x1 - x0, y1 - y0) / 2.6)
        way = np.arctan2(y1 - y0, x1 - x0)
        for i in range(steps):
            t = i / max(1, steps)
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            for side in (-1, 1):
                a = way + side * r.uniform(0.5, 1.0)
                l = long * r.uniform(0.6, 1.15) * (1 - 0.35 * t)
                s = r.uniform(0.55, 1.25)
                d.line([x, y, x + np.cos(a) * l, y + np.sin(a) * l], fill=(int(52 * s), int(64 * s), int(42 * s), 255), width=thick)
        d.line([x0, y0, x1, y1], fill=(62, 50, 38, 255), width=thick + 2)

    needles(0, mid, big * 0.97, mid, 34, 3)
    for i in range(13):
        x = big * (0.05 + i * 0.066)
        for side in (-1, 1):
            if r.random() < 0.1:
                continue
            a = side * r.uniform(0.62, 0.9)
            l = (mid - 30) * (1 - (i / 14) ** 1.4 * 0.8) * r.uniform(0.75, 1.0) * (0.55 + 0.45 * min(1, i / 2.5))
            x1, y1 = x + np.cos(a) * l * 1.15, mid + np.sin(a) * l * 1.15
            needles(x, mid, x1, y1, 26, 3)
            for k in (0.45, 0.7):
                b = a - side * 0.7
                sx, sy = x + (x1 - x) * k, mid + (y1 - mid) * k
                needles(sx, sy, sx + np.cos(b) * l * 0.34, sy + np.sin(b) * l * 0.34, 20, 3)
    a = np.asarray(img.resize((512, 256), Image.LANCZOS)).copy()
    # Fill the gaps with needle color, so small copies don't get a pale edge.
    a[a[..., 3] < 8, :3] = (44, 54, 36)
    Image.fromarray(a, 'RGBA').save('textures/branch.png')


if __name__ == '__main__':
    layers = [paint(), plaster(), brick(), steel(), planks(), cloth(), dirt(), turf(), paving(), sheet(), bark(), gunmetal(), skin()]
    strip = Image.new('RGBA', (N, N * len(layers)))
    for i, one in enumerate(layers):
        strip.paste(one, (0, i * N))
    strip.save('textures/surfaces.png')
    branch()
