"""Makes the near misses, wind and raid-end chords from noise and tones.
Needs numpy: python3 make_sounds.py. Add "shots" to make the first gunshots again, before there were recordings. Every other sound is cut from a recording by cut_sounds.py."""
import sys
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
if "shots" in sys.argv:
    # The game used these until it had recordings. Copies are in tools/old_shots.
    for i, pitch in enumerate((1.0, 0.96, 1.05)):
        punch(f"shot{i}", pitch)
    far_shot()

t = span(0.3)
save("hurt", noise(0.3, 50, 600, 0.6) * fade(t, 0.07, 0.002) + tone(t, 95, 45, 0.04) * fade(t, 0.09) * 1.2, 0.9)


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


def whiz(name, length, high, crack):
    """A round going past: a snap as it arrives, then a hiss that drops in pitch as it leaves."""
    t = span(length)
    bend = high * 0.32 + high * 0.68 / (1 + np.exp((t - 0.05) / 0.016))
    hiss = np.zeros_like(t)
    # Noise carried on a falling pitch, so it slides the way a passing thing does.
    for i in range(5):
        wander = np.interp(t, np.linspace(0, length, 60), rng.standard_normal(60)) * 0.05
        hiss += np.sin(2 * np.pi * np.cumsum(bend * (0.72 + 0.14 * i) * (1 + wander)) / RATE + rng.uniform(0, 6.28))
    hiss = hiss / 5 * (0.55 + 0.45 * noise(length, 300, 6000, 0.2)) + noise(length, 700, 5200, 0.3) * 0.5
    hiss *= np.exp(-(((t - 0.05) / np.where(t < 0.05, 0.022, length * 0.26)) ** 2))
    snap = noise(length, 900, 7000) * fade(np.maximum(0, t - 0.04), 0.003, 0.0001) * (t >= 0.04) * crack
    save(name, room(snap + hiss * 0.75, 0.1), 0.85)


whiz("whiz0", 0.34, 2600, 1.0)
whiz("whiz1", 0.42, 2000, 0.7)
whiz("whiz2", 0.3, 3100, 1.2)

if __name__ == "__main__":
    # Tinny sounds sit high. Anything well above 2500 Hz deserves another listen.
    for path in sorted(OUT.glob("*.wav")):
        with wave.open(str(path)) as w:
            x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768
        power = np.abs(np.fft.rfft(x)) ** 2
        print(f"{path.stem:14} centre {int((power * np.fft.rfftfreq(len(x), 1 / RATE)).sum() / power.sum()):5} Hz")
