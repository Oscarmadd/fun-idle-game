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
    return clack(pitch * 0.45, length * 0.6, gain)


def clack(low, length, gain=1.0, body=0.6, modes=16):
    """Two hard parts meeting. Many clashing tones that die at once, over a dull body, so nothing rings."""
    total = length * 9 + 0.03
    t = span(total)
    out = np.zeros_like(t)
    for at, g in ((0, 1.0), (rng.uniform(0.004, 0.007), 0.55), (rng.uniform(0.010, 0.016), 0.3)):
        i = int(at * RATE)
        s = np.zeros_like(t)
        for f in np.exp(rng.uniform(np.log(low), np.log(low * 9), modes)):
            s += np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * fade(t, length * (low / f) ** 0.5) * rng.uniform(0.3, 1) * (low / f) ** 0.35
        s = s / np.abs(s).max() + noise(total, low, low * 10, 0.4) * fade(t, length * 0.3) * 0.9
        out[i:] += s[: len(t) - i] * g
    out += tone(t, low * 0.8, low * 0.45, 0.01) * fade(t, length * 1.6, 0.001) * body
    return gain * out / np.abs(out).max()


def scrape(seconds, low, high, gain=1.0):
    """Metal or plastic sliding: a rough, uneven rub instead of smooth hiss."""
    s = noise(seconds, low, high, 0.5)
    grit = np.abs(noise(seconds, 15, 120)) ** 0.7
    return gain * s * (0.25 + grit) * np.hanning(len(s))


def cloth(seconds, gain=1.0):
    return gain * noise(seconds, 180, 2600, 0.7) * np.hanning(int(seconds * RATE)) * (0.4 + np.abs(noise(seconds, 4, 30)))


def room(s, amount=0.16):
    """A little space around a dry sound, and no harsh top."""
    out = np.concatenate([s, np.zeros(int(0.09 * RATE))])
    for ms, g in ((7, 0.5), (13, 0.42), (21, 0.33), (34, 0.24), (49, 0.15)):
        i = int(ms / 1000 * RATE)
        d = np.convolve(s, np.ones(9) / 9, "same") * g * amount
        out[i : i + len(d)] += d[: len(out) - i]
    f = np.fft.rfftfreq(len(out), 1 / RATE)
    return np.fft.irfft(np.fft.rfft(out) / (1 + (f / 5200) ** 4), len(out))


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

# Handling the carbine
save("dry", room(clack(480, 0.007)), 0.5)
save("handle", room(mix(0.4, (0, cloth(0.3)), (0.1, clack(260, 0.009, 0.4)), (0.2, clack(330, 0.006, 0.22)))), 0.55)
save("mag_out", room(mix(0.42, (0, clack(620, 0.005, 0.45)), (0.035, scrape(0.13, 250, 2400, 0.5)), (0.14, clack(230, 0.012, 0.8)), (0.16, cloth(0.24, 0.45)))), 0.65)
save("mag_in", room(mix(0.45, (0, clack(300, 0.008, 0.35)), (0.02, scrape(0.09, 220, 2200, 0.5)), (0.1, clack(170, 0.017, 1.0, 1.1)), (0.112, clack(560, 0.006, 0.5)), (0.27, clack(150, 0.013, 0.6, 1.2)))), 0.8)
save("bolt_pull", room(mix(0.3, (0, clack(420, 0.006, 0.3)), (0.01, scrape(0.14, 350, 3000, 0.6)), (0.14, clack(260, 0.011, 0.8)))), 0.65)
save("bolt_home", room(mix(0.35, (0, scrape(0.03, 400, 3200, 0.4)), (0.022, clack(190, 0.016, 1.0, 1.0, 22)), (0.034, clack(480, 0.007, 0.45)))), 0.85)
save("case", room(mix(0.3, *[(at, clack(p, 0.005, g, 0.1)) for at, p, g in ((0, 1500, 1), (0.07, 1650, 0.5), (0.115, 1550, 0.3))]), 0.1), 0.3)
save("clatter", room(mix(0.6, (0, clack(140, 0.02, 1.0, 1.0, 22)), (0.09, clack(230, 0.014, 0.55)), (0.16, clack(180, 0.012, 0.4)), (0.21, scrape(0.2, 200, 1800, 0.2)))), 0.75)

for i in range(3):
    t = span(0.22)
    save(f"step_dirt{i}", noise(0.22, 90, 1300, 0.4) * fade(t, 0.045, 0.012) + noise(0.22, 1200, 5000) * fade(t, 0.06, 0.03) * 0.25, 0.7)
    save(f"step_hard{i}", noise(0.22, 120, 2600, 0.3) * fade(t, 0.02, 0.002) + tone(t, 140 + i * 12, 70, 0.02) * fade(t, 0.03) * 0.7 + noise(0.22, 2000, 7000) * fade(t, 0.03, 0.02) * 0.16, 0.7)

t = span(0.35)
save("hit_dirt", noise(0.35, 80, 1800, 0.4) * fade(t, 0.05), 0.7)
save("hit_concrete", room(noise(0.35, 250, 4200, 0.4) * fade(t, 0.014) + tone(t, 190, 80, 0.012) * fade(t, 0.03) * 0.8 + noise(0.35, 500, 3000) * fade(t, 0.09, 0.02) * 0.14), 0.75)
save("hit_wood", noise(0.35, 200, 2600) * fade(t, 0.025) + tone(t, 420, 260, 0.02) * fade(t, 0.04), 0.7)
t = span(0.6)
save("hit_metal", room(clack(150, 0.03, 1.0, 1.0, 26)[: len(t)]), 0.7)
save("armor", room(clack(120, 0.02, 1.0, 1.6, 20) + mix(0.21, (0, noise(0.2, 90, 1400, 0.5) * fade(span(0.2), 0.025)))[: int(RATE * 0.21)][: len(clack(120, 0.02))]), 0.85)
t = span(0.3)
save("hit_body", noise(0.3, 60, 900, 0.5) * fade(t, 0.05, 0.002) + tone(t, 130, 60, 0.03) * fade(t, 0.05), 0.8)
save("hurt", noise(0.3, 50, 600, 0.6) * fade(t, 0.07, 0.002) + tone(t, 95, 45, 0.04) * fade(t, 0.09) * 1.2, 0.9)
t = span(0.22)
save("whiz", room(noise(0.22, 500, 5000, 0.3) * fade(t, 0.004, 0.0002) + noise(0.22, 400, 2200, 0.4) * np.exp(-(((t - 0.04) / 0.03) ** 2)) * 0.35), 0.7)
t = span(0.7)
save("fall", mix(0.7, (0.0, noise(0.3, 50, 700, 0.5) * fade(span(0.3), 0.08, 0.01)), (0.28, noise(0.3, 60, 1500, 0.4) * fade(span(0.3), 0.06, 0.004)), (0.33, click(700, 0.03, 0.3))), 0.8)
t = span(3.0)
save("heal", room(mix(3.0, *[(at, cloth(d, g)) for at, d, g in ((0.1, 0.35, 0.7), (0.55, 0.5, 1), (1.1, 0.5, 0.9), (1.65, 0.5, 1), (2.3, 0.28, 1.3), (2.75, 0.2, 0.5))])), 0.4)
save("search", room(mix(1.2, *[(at, cloth(0.24, g)) for at, g in ((0, 0.6), (0.25, 1), (0.55, 0.7), (0.9, 0.9))], (0.42, clack(280, 0.008, 0.25)))), 0.45)
save("tick", room(clack(240, 0.006, 1.0, 0.8, 8)), 0.35)


def swell(seconds, notes, bend):
    """A low, dark chord for the end of a raid."""
    t = span(seconds)
    s = sum(np.sin(2 * np.pi * np.cumsum(f * d * (1 + bend * t / seconds)) / RATE) for f in notes for d in (0.997, 1.0, 1.004))
    s = s + noise(seconds, 60, 500, 0.8) * 1.2
    return s * np.minimum(1, t / 0.25) * np.exp(-t / (seconds * 0.35))


save("win", swell(2.6, (98, 147, 196, 247), 0.0), 0.45)
save("lose", swell(3.0, (65, 98, 104), -0.05), 0.6)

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


if __name__ == "__main__":
    # Tinny sounds sit high. Anything well above 2500 Hz deserves another listen.
    for path in sorted(OUT.glob("*.wav")):
        with wave.open(str(path)) as w:
            x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768
        power = np.abs(np.fft.rfft(x)) ** 2
        print(f"{path.stem:14} centre {int((power * np.fft.rfftfreq(len(x), 1 / RATE)).sum() / power.sum()):5} Hz")
