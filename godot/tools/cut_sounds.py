"""Cuts the recordings in tools/recordings into the game's sounds.
Needs numpy and ffmpeg: python3 cut_sounds.py
Where each recording comes from is listed in sounds/SOURCES.md."""
import subprocess
import wave
from pathlib import Path

import numpy as np

RATE = 32000
HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "sounds"


def cut(file, start=0.0, end=None, gain=1.0, pitch=1.0, top=9000, low=40, rise=0.0015):
    """A piece of a recording at an even level. `top` and `low` roll off what lies outside them."""
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(HERE / "recordings" / file), "-ac", "1", "-ar", str(int(RATE / pitch)), "-f", "f32le", "-"],
        capture_output=True, check=True).stdout
    s = np.frombuffer(raw, np.float32).astype(float)
    rate = RATE / pitch
    s = s[int(start * rate) : None if end is None else int(end * rate)]
    f = np.fft.rfftfreq(len(s), 1 / RATE)
    s = np.fft.irfft(np.fft.rfft(s) / (1 + (f / top) ** 4) * (f**4 / (f**4 + low**4)), len(s))
    s = s / np.abs(s).max()
    rise, tail = int(rise * RATE), len(s) // 4
    s[:rise] *= np.linspace(0, 1, rise)
    s[-tail:] *= np.linspace(1, 0, tail) ** 2
    return s * gain


def save(name, peak, *parts):
    """Each part is (start time, samples)."""
    total = max(int(at * RATE) + len(s) for at, s in parts)
    out = np.zeros(total)
    for at, s in parts:
        i = int(at * RATE)
        out[i : i + len(s)] += s
    out = out / np.abs(out).max() * peak
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((out * 32767).astype("<i2").tobytes())


RIFLE, MAGAZINE = "assaultriflereload1_0.wav", "gunreload1.wav"

# Handling the carbine: every reload sound is a recording of an airsoft gun being handled.
save("handle", 0.45, (0, cut("step_lth4.ogg", 0, 0.2, 0.8, top=3000)), (0.12, cut(RIFLE, 0.12, 0.22, 0.5, top=5000)))
save("mag_out", 0.7, (0, cut(RIFLE, 0.2, 0.42, top=6500)), (0.13, cut("step_lth2.ogg", gain=0.2, top=3000)))
save("mag_in", 0.85, (0, cut(MAGAZINE, 1.22, 1.56, top=6500)), (0.055, cut("thud3.wav", 0, 0.16, 0.3, top=1500)))
save("bolt_pull", 0.7, (0, cut(RIFLE, 1.02, 1.17, top=6500)))
save("bolt_home", 0.85, (0, cut(RIFLE, 1.175, 1.54, top=5000)))
save("dry", 0.5, (0, cut("switch_01.ogg", 0.005, top=6000)))
save("case", 0.25, (0, cut("singlebullet1.wav", 0.12, 0.28, top=5500)), (0.09, cut("singlebullet1.wav", 0.12, 0.26, 0.4, 1.08, top=5000)))
save("clatter", 0.8, (0, cut("bfh1_metal_falling_01.ogg", 0.28, 0.85, top=4500)), (0.005, cut("bfh1_wood_hit_02.ogg", gain=0.8)))
save("tick", 0.3, (0, cut("switch_02.ogg", 0.02, 0.25, top=4500)))

for i, (dirt, hard, pitch) in enumerate((("SandL1", "StoneL1", 1.0), ("SandL2", "StoneL2", 0.95), ("SandR3", "StoneR2", 1.05))):
    save(f"step_dirt{i}", 0.7, (0, cut(f"Fantozzi-{dirt}.ogg", 0, 0.3, top=3500)), (0, cut("step_lth1.ogg", 0, 0.16, 0.45, pitch, top=1200)))
    save(f"step_hard{i}", 0.7, (0, cut(f"Fantozzi-{hard}.ogg", 0, 0.26, 0.6, top=3500)), (0, cut("stone01.ogg", 0.033, 0.2, 1.0, pitch, top=4000)))

# What a round does to what it hits
save("hit_dirt", 0.7, (0, cut("hit_04.ogg", 0.055, 0.3, top=2500)), (0, cut("mud02.ogg", 0, 0.2, 0.5, top=4000)), (0.05, cut("gravel.ogg", 0.05, 0.35, 0.18, top=4500)))
save("hit_concrete", 0.75, (0, cut("bfh1_rock_hit_01.ogg", top=5000)), (0, cut("hit_04.ogg", 0.055, 0.25, 0.7)), (0.03, cut("bfh1_rock_falling_02.ogg", 0, 0.35, 0.3, top=4000)))
save("hit_wood", 0.75, (0, cut("bfh1_wood_hit_03.ogg", top=5000)))
save("hit_metal", 0.75, (0, cut("bfh1_metal_hit_04.ogg", top=4500)), (0, cut("thud3.wav", 0.005, 0.3, 0.7, top=2500)))
save("armor", 0.85, (0, cut("thud3.wav", 0.005, 0.2, top=2200)), (0, cut("bfh1_wood_hit_02.ogg", gain=0.9)))
save("hit_body", 0.8, (0, cut("bfh1_wood_hit_02.ogg", top=1500)), (0, cut("mud02.ogg", 0, 0.14, 0.35, top=2000)))

# Bodies and cloth
save("fall", 0.8, (0, cut("step_lth1.ogg", gain=0.5, top=2500)), (0.18, cut("bfh1_hit_07.ogg", top=2500)), (0.3, cut("bfh1_hit_02.ogg", 0.01, 0.4, 0.6, top=1500)))
RUB = ("step_lth1.ogg", "step_lth2.ogg", "step_lth4.ogg")


def rub(at, gain, pitch):
    return (at, cut(RUB[int(at * 20) % 3], 0, None, gain, pitch, 3500, 150, 0.04))


save("heal", 0.4, *[rub(*r) for r in (
    (0.1, 0.5, 0.8), (0.3, 0.6, 0.9), (0.55, 0.9, 0.7), (0.8, 0.7, 0.8), (1.1, 0.8, 0.75), (1.35, 0.9, 0.85),
    (1.65, 0.9, 0.7), (1.95, 0.7, 0.8), (2.3, 1.0, 0.9), (2.7, 0.5, 0.8))])
save("search", 0.45, *[rub(*r) for r in ((0, 0.6, 0.8), (0.25, 1.0, 0.75), (0.55, 0.7, 0.9), (0.9, 0.9, 0.8))], (0.42, cut(RIFLE, 0.12, 0.22, 0.3, top=4000)))

# A grenade: the recorded blast, with the ground and falling grit under it
save("blast", 0.95, (0, cut("explosion.ogg", 0, None, top=7000)), (0.01, cut("explosion.ogg", 0, None, 0.8, 0.6, 1500)), (0.35, cut("gravel.ogg", 0.05, 0.6, 0.14, 0.8, 3500)))

# Gunshots. Each is the recording made beside the gun, evened out so that it has weight as well as
# a snap, over the same gun recorded from farther off, which brings in the valley's echo.


def fire(file, squash=0.5, top=9000, pitch=1.0, length=0.9):
    """One recorded shot from its first instant. `squash` lifts what follows the crack."""
    s = cut(file, 0, None, 1.0, pitch, top, 45, 0.0005)
    first = max(0, int(np.argmax(np.abs(s) > 0.25)) - 40)
    s = s[first : first + int(length * RATE)]
    level = np.sqrt(np.convolve(s**2, np.ones(320) / 320, "same")) + 0.004
    s = s * level**-squash
    s = np.tanh(s / np.abs(s).max() * 3.5)
    return s * np.exp(-np.arange(len(s)) / RATE * 2.5) * np.linspace(1, 0, len(s)) ** 0.5


# name: recordings, squash, top, how much of the distant one, length
GUNS = {
    "pistol": ((0, 1, 2), 0.5, 7000, 0.28, 0.6),
    "revolver": ((0, 1, 2), 0.55, 7000, 0.34, 0.75),
    "smg": ((0, 1, 2), 0.5, 6500, 0.24, 0.55),
    "rifle": ((0, 1, 0), 0.55, 8000, 0.3, 0.75),
    "assault": ((0, 1, 2), 0.58, 7000, 0.32, 0.75),
    "battle": ((0, 1, 2), 0.62, 7500, 0.36, 0.95),
    "heavy": ((0, 1, 2), 0.66, 7500, 0.42, 1.3),
    "shotgun": ((0, 1, 2), 0.64, 6000, 0.38, 1.0),
}
for name, (takes, squash, top, echo, length) in GUNS.items():
    for i, take in enumerate(takes):
        pitch = 0.97 if i != take else 1.0
        close, away = fire(f"gun_{name}{take}.flac", squash, top, pitch, length), fire(f"gun_{name}_mid.flac", 0.3, 2800, 1.0, length)
        save(f"{name}{i}", 0.9, (0, close), (0, fire(f"gun_{name}{take}.flac", squash, 260, pitch * 0.8, 0.35) * 1.1), (0.012, away * echo))
for i in range(2):
    save(f"quiet{i}", 0.6, (0, fire(f"gun_quiet{i}.flac", 0.4, 1800, 0.9, 0.35)))
save("far_light", 0.28, (0, fire("gun_rifle_mid.flac", 0.45, 1700, 1.0, 1.6)))
save("far_heavy", 0.32, (0, fire("gun_heavy_mid.flac", 0.5, 1300, 0.95, 1.9)))
