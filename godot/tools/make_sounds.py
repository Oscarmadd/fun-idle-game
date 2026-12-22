"""Makes every sound in the game from noise and tones. Needs numpy: python3 make_sounds.py"""
import wave
from pathlib import Path

import numpy as np

RATE = 32000
OUT = Path(__file__).resolve().parent.parent / "sounds"
rng = np.random.default_rng(5)


def span(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(seconds, low=20, high=16000, slope=0.0):
    """Noise between two pitches. A higher slope is duller."""
    n = int(RATE * seconds)
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / RATE)
    keep = 1 / (1 + (f / high) ** 6) * (1 - 1 / (1 + (f / max(low, 1)) ** 6))
    spec *= keep * (np.maximum(f, 20) / 1000) ** -slope
    out = np.fft.irfft(spec, n)
    return out / (np.abs(out).max() + 1e-9)


def fade(t, length, rise=0.0005):
    return np.exp(-t / length) * np.minimum(1, t / rise)


def tone(t, start, end, drop):
    f = end + (start - end) * np.exp(-t / drop)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def mix(total, *parts):
    """Each part is (start time, samples)."""
    out = np.zeros(int(RATE * total))
    for at, s in parts:
        i = int(at * RATE)
        s = s[: len(out) - i]
        out[i : i + len(s)] += s
    return out


def save(name, s, peak=0.9):
    tail = min(len(s), 200)
    s = s.copy()
    s[-tail:] *= np.linspace(1, 0, tail)
    s = s / np.abs(s).max() * peak
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((s * 32767).astype("<i2").tobytes())


def click(pitch, length=0.02, gain=1.0):
    t = span(length * 6)
    ring = np.sin(2 * np.pi * pitch * t) * 0.5 + np.sin(2 * np.pi * pitch * 2.63 * t) * 0.35
    return gain * (ring * fade(t, length) + noise(length * 6, pitch, 9000) * fade(t, length * 0.4) * 0.8)


def loud(s):
    """Loudness the way an ear hears it, over the busiest 50 ms."""
    f = np.fft.rfftfreq(len(s), 1 / RATE)
    a = (12194**2 * f**4) / ((f**2 + 20.6**2) * np.sqrt((f**2 + 107.7**2) * (f**2 + 737.9**2)) * (f**2 + 12194**2))
    x = np.fft.irfft(np.fft.rfft(s) * a, len(s)) ** 2
    n = int(RATE * 0.05)
    return np.sqrt(np.convolve(x, np.ones(n) / n, "valid").max())


def old_shot(total=1.1):
    """The first version, kept only so the new one can be matched to its loudness."""
    t = span(total)
    s = noise(total, 900, 15000) * fade(t, 0.012) * 1.1
    s += noise(total, 60, 3800, 0.5) * fade(t, 0.055) * 1.5 + tone(t, 170, 48, 0.03) * fade(t, 0.07) * 1.25
    s = np.tanh(s * 1.7)
    return s / np.abs(s).max() * 0.9


def punch(name, pitch):
    """Punch comes from contrast: a hard snap, a short dip, then a low thump that drops fast, with little hiss."""
    total = 0.75
    t = span(total)
    snap = noise(total, 1600, 9000) * fade(t, 0.0035, 0.0001) * 1.5
    knock = noise(total, 220, 1500, 0.3) * fade(t, 0.02, 0.0004) * 1.35
    thump = tone(t, 210 * pitch, 52 * pitch, 0.022) * fade(t, 0.085, 0.001) * 1.7
    chest = tone(t, 105 * pitch, 60 * pitch, 0.04) * np.exp(-(((t - 0.045) / 0.035) ** 2)) * 0.7
    s = np.tanh((snap + knock + thump + chest) * 1.5)
    # The rifle itself: bolt back, bolt home.
    s += mix(total, (0.028, click(1150 * pitch, 0.008, 0.1)), (0.062, click(760 * pitch, 0.012, 0.13)))
    # A dull, short answer from the buildings.
    s += noise(total, 90, 850, 0.6) * fade(t, 0.13, 0.03) * 0.13
    s *= loud(OLD) / loud(s) * 0.92
    s = np.where(np.abs(s) > 0.8, np.sign(s) * (0.8 + 0.18 * np.tanh((np.abs(s) - 0.8) / 0.18)), s)
    print(f"{name}: loudness {loud(s) / loud(OLD):.2f} of before, peak {np.abs(s).max():.2f}")
    save(name, s, np.abs(s).max())


def far_shot():
    total = 1.4
    t = span(total)
    s = noise(total, 200, 2200, 0.4) * fade(t, 0.03, 0.001) + tone(t, 130, 50, 0.03) * fade(t, 0.1) * 1.2
    for d, g in ((0.12, 0.4), (0.27, 0.26), (0.48, 0.14)):
        i = int(d * RATE)
        s[i:] += noise(total, 90, 900, 0.5)[: len(s) - i] * fade(t, 0.16, 0.02)[: len(s) - i] * g
    save("shot_far", np.tanh(s * 1.4), 0.75)


OUT.mkdir(exist_ok=True)
OLD = old_shot()
for i, pitch in enumerate((1.0, 0.96, 1.05)):
    punch(f"shot{i}", pitch)
far_shot()

save("dry", click(1500, 0.012), 0.5)
save("mag_out", mix(0.35, (0, click(900, 0.02)), (0.05, noise(0.12, 500, 5000) * 0.3 * np.hanning(int(0.12 * RATE))), (0.17, click(520, 0.03, 0.7))), 0.6)
save("mag_in", mix(0.35, (0, noise(0.09, 500, 5000) * 0.25 * np.hanning(int(0.09 * RATE))), (0.09, click(640, 0.03)), (0.12, click(1200, 0.015, 0.6))), 0.7)
save("bolt", mix(0.35, (0, click(1300, 0.018, 0.8)), (0.03, noise(0.08, 900, 7000) * 0.3 * np.hanning(int(0.08 * RATE))), (0.13, click(820, 0.03, 1.1))), 0.75)
save("case", mix(0.5, *[(at, click(p, 0.03, g)) for at, p, g in ((0, 4200, 1), (0.09, 4600, 0.6), (0.15, 4400, 0.4), (0.19, 4700, 0.25))]), 0.35)

for i in range(3):
    t = span(0.22)
    save(f"step_dirt{i}", noise(0.22, 90, 1300, 0.4) * fade(t, 0.045, 0.012) + noise(0.22, 1200, 5000) * fade(t, 0.06, 0.03) * 0.25, 0.7)
    save(f"step_hard{i}", noise(0.22, 120, 2600, 0.3) * fade(t, 0.02, 0.002) + tone(t, 140 + i * 12, 70, 0.02) * fade(t, 0.03) * 0.7 + noise(0.22, 2000, 7000) * fade(t, 0.03, 0.02) * 0.16, 0.7)

t = span(0.35)
save("hit_dirt", noise(0.35, 80, 1800, 0.4) * fade(t, 0.05), 0.7)
save("hit_concrete", noise(0.35, 700, 9000) * fade(t, 0.03) + noise(0.35, 200, 2000) * fade(t, 0.06) * 0.6, 0.7)
save("hit_wood", noise(0.35, 200, 2600) * fade(t, 0.025) + tone(t, 420, 260, 0.02) * fade(t, 0.04), 0.7)
t = span(0.6)
ping = sum(np.sin(2 * np.pi * f * t) * g * fade(t, d) for f, g, d in ((1430, 0.6, 0.09), (2310, 0.5, 0.07), (3890, 0.4, 0.05), (640, 0.5, 0.05)))
save("hit_metal", ping + noise(0.6, 1500, 9000) * fade(t, 0.012), 0.6)
t = span(0.3)
save("hit_body", noise(0.3, 60, 900, 0.5) * fade(t, 0.05, 0.002) + tone(t, 130, 60, 0.03) * fade(t, 0.05), 0.8)
save("hurt", noise(0.3, 50, 600, 0.6) * fade(t, 0.07, 0.002) + tone(t, 95, 45, 0.04) * fade(t, 0.09) * 1.2, 0.9)
t = span(0.22)
save("whiz", noise(0.22, 1800, 8000) * np.exp(-(((t - 0.05) / 0.022) ** 2)) + noise(0.22, 700, 2500) * np.exp(-(((t - 0.09) / 0.03) ** 2)) * 0.5, 0.7)
t = span(0.7)
save("fall", mix(0.7, (0.0, noise(0.3, 50, 700, 0.5) * fade(span(0.3), 0.08, 0.01)), (0.28, noise(0.3, 60, 1500, 0.4) * fade(span(0.3), 0.06, 0.004)), (0.33, click(700, 0.03, 0.3))), 0.8)
t = span(3.0)
rip = noise(3.0, 700, 6000) * (0.12 + sum(np.exp(-(((t - c) / w) ** 2)) for c, w in ((0.25, 0.1), (0.8, 0.14), (1.4, 0.12), (2.1, 0.2), (2.6, 0.08))))
save("heal", rip, 0.3)
save("search", mix(1.2, *[(at, noise(0.2, 500, 4500) * np.hanning(int(0.2 * RATE)) * g) for at, g in ((0, 0.6), (0.25, 1), (0.55, 0.7), (0.9, 0.9))]), 0.35)
t = span(0.12)
save("tick", tone(t, 880, 880, 1) * fade(t, 0.03, 0.002), 0.35)
save("win", mix(1.6, *[(i * 0.16, tone(span(1.0), f, f, 1) * fade(span(1.0), 0.3, 0.01)) for i, f in enumerate((294, 370, 440, 587))]), 0.4)
save("lose", mix(2.0, *[(i * 0.3, tone(span(1.2), f, f * 0.97, 0.6) * fade(span(1.2), 0.4, 0.02)) for i, f in enumerate((220, 185, 147))]), 0.5)

# A low, slow wind that loops without a seam: its noise already repeats exactly.
t = span(12)
gust = 0.6 + 0.25 * np.sin(2 * np.pi * t / 12) + 0.15 * np.sin(2 * np.pi * t / 4 + 1)
s = noise(12, 60, 420, 0.9) * gust
s = s / np.abs(s).max() * 0.6
with wave.open(str(OUT / "wind.wav"), "wb") as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(RATE)
    w.writeframes((s * 32767).astype("<i2").tobytes())
