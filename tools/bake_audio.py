"""Cuts, layers and normalises the CC0 recordings listed in CREDITS.md.

usage: python3 tools/bake_audio.py <folder with unpacked sources> assets/audio
Siren, horn, taser, heartbeat and the bass layer of punches are synthesised here.
"""
import glob
import subprocess
import sys
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
SOURCE, OUT = Path(sys.argv[1]), Path(sys.argv[2])
OUT.mkdir(parents=True, exist_ok=True)
PREVIEW = Path("assets/preview/audio")
rng = np.random.default_rng(4)


def load(path, channels=1):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", str(channels), "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    data = np.frombuffer(raw, np.float32).astype(np.float64)
    return data.reshape(-1, channels).T if channels > 1 else data


def find(name):
    hits = sorted(glob.glob(str(SOURCE / "**" / name), recursive=True))
    if not hits:
        raise SystemExit("missing source " + name)
    return hits[0]


def filt(a, kind, hz):
    return sosfilt(butter(2, hz, kind, fs=SR, output="sos"), a)


def fade(a, start=0.002, end=0.05):
    a = a.copy()
    n, m = int(start * SR), min(int(end * SR), a.shape[-1] // 2)
    a[..., :n] *= np.linspace(0, 1, n)
    a[..., -m:] *= np.linspace(1, 0, m) ** 2
    return a


def onset(a, before=0.004, length=0.4):
    """Starts right where the sound begins so hits land exactly on contact."""
    level = np.abs(a)
    first = np.argmax(level > level.max() * 0.25)
    begin = max(0, first - int(before * SR))
    return fade(a[begin:begin + int(length * SR)])


def thump(high, low, length, gain):
    t = np.arange(int(length * SR)) / SR
    hz = low + (high - low) * np.exp(-t * 32)
    return np.sin(2 * np.pi * np.cumsum(hz) / SR) * np.exp(-t * (5.5 / length)) * gain


def mix(*parts):
    out = np.zeros(max(len(p) for p in parts))
    for p in parts:
        out[:len(p)] += p
    return out


def level(a, peak):
    return a / max(np.abs(a).max(), 1e-9) * peak


def save(name, a, peak=0.85, quality=4):
    a = np.tanh(level(a, 1.0) * 1.15) / np.tanh(1.15) * peak
    stereo = a.ndim > 1
    data = (a.T if stereo else a).astype(np.float32).tobytes()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "2" if stereo else "1", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", str(quality), str(OUT / (name + ".ogg"))], input=data, check=True)


def loop(a, cross):
    """Blends the end into the beginning so the file repeats without a click."""
    n = int(cross * SR)
    ramp = np.linspace(0, 1, n)
    body = a[..., :-n].copy()
    body[..., :n] = body[..., :n] * np.sqrt(ramp) + a[..., -n:] * np.sqrt(1 - ramp)
    return body


def segments(a, shortest, longest):
    """Splits a recording of single shouts at its silences."""
    window = int(0.02 * SR)
    loud = np.sqrt(np.convolve(a ** 2, np.ones(window) / window, "same")) > np.abs(a).max() * 0.05
    edges = np.flatnonzero(np.diff(np.concatenate([[0], loud.astype(int), [0]])))
    result, start, stop = [], None, None
    for begin, end in zip(edges[::2], edges[1::2]):
        if stop is not None and begin - stop < 0.07 * SR:
            stop = end
            continue
        if stop is not None:
            result.append((start, stop))
        start, stop = begin, end
    result.append((start, stop))
    return [fade(a[max(0, b - 200):e + 1500], 0.003, 0.06) for b, e in result if shortest < (e - b) / SR < longest]


for i, n in enumerate([2, 7, 12, 17, 28, 30]):
    hit = filt(onset(load(find("hit%02d.mp3.flac" % n)), length=0.32), "lowpass", 7000)
    base = onset(load(PREVIEW / ("impactPunch_medium_00%d.ogg" % (i % 2))), length=0.25)
    save("punch_%d" % i, mix(level(hit, 0.7), level(base, 0.5), thump(150, 62, 0.13, 0.75)), 0.8)
for i, n in enumerate([20, 24, 33, 34]):
    hit = filt(onset(load(find("hit%02d.mp3.flac" % n)), length=0.5), "lowpass", 5500)
    base = onset(load(PREVIEW / "impactPunch_heavy_000.ogg"), length=0.4)
    save("punch_heavy_%d" % i, mix(level(hit, 0.7), level(base, 0.6), thump(170, 42, 0.26, 1.0)), 0.95)
for i in range(3):
    pad = onset(load(PREVIEW / ("impactSoft_medium_00%d.ogg" % (i % 2))), length=0.25)
    slap = filt(onset(load(find("bfh1_hit_%02d.ogg" % (i + 1))), length=0.2), "lowpass", 3000)
    save("block_%d" % i, mix(level(pad, 0.8), level(slap, 0.5), thump(210, 110, 0.07, 0.4)), 0.7)
for i in range(3):
    cloth = load(find("cloth%d.ogg" % (i + 1)))
    drop = filt(onset(load(find("dropLeather.ogg" if i == 0 else "bookPlace%d.ogg" % i)), length=0.35), "lowpass", 1400)
    save("body_fall_%d" % i, mix(level(drop, 0.8), level(cloth, 0.25), thump(95, 38, 0.24, 0.9)), 0.9)
    save("cloth_%d" % i, cloth, 0.4)
for i, n in enumerate(["01", "04", "06"]):
    air = load(PREVIEW / ("swosh-%s.wav" % n))
    save("whoosh_%d" % i, filt(onset(air, 0.03, 0.3), "highpass", 180), 0.5)
men = segments(load(find("death*pain*grunts.wav")), 0.16, 0.75)
women = segments(load(find("female_hurt_grunts_groans_1.ogg")), 0.12, 0.8)
print("voices", len(men), len(women))
for i, voice in enumerate(men[:7]):
    save("hurt_m_%d" % i, filt(voice, "highpass", 90), 0.7)
for i, voice in enumerate(women[:7]):
    save("hurt_f_%d" % i, filt(voice, "highpass", 140), 0.7)
for i, n in enumerate(["L1", "L2", "L3", "R1", "R2", "R3"]):
    save("step_stone_%d" % i, filt(onset(load(find("Fantozzi-Stone%s.flac" % n)), 0.01, 0.22), "lowpass", 5200), 0.5)
    save("step_grass_%d" % i, filt(onset(load(find("Fantozzi-Sand%s.flac" % n)), 0.01, 0.28), "lowpass", 3800), 0.45)
    save("step_road_%d" % i, onset(load(find("footstep0%d.ogg" % (i if i < 4 else i + 3))), 0.01, 0.22), 0.5)

# Interface
for name, source in {"ui_hover": "tick_002.ogg", "ui_click": "click_003.ogg", "ui_open": "open_002.ogg", "ui_close": "close_002.ogg", "ui_confirm": "confirmation_002.ogg", "ui_alert": "error_006.ogg"}.items():
    save(name, load(find(source)), 0.45)

# Loops
save("engine", loop(filt(filt(load(find("Car_Engine_Loop.ogg")), "lowpass", 900), "highpass", 45), 0.5), 0.6)
save("rotor", loop(load(find("heli_0.ogg"))[int(8 * SR):int(17 * SR)], 1.0), 0.8)
street = load(find("gatve*Varniu_2.ogg"), 2)
save("street", loop(street[:, int(3 * SR):int(55 * SR)], 3.0), 0.8, 3)

# American two-tone horn
t = np.arange(int(0.55 * SR)) / SR
horn = sum(np.sin(2 * np.pi * f * k * t + k) / k ** 1.15 for f in (415.0, 523.0) for k in range(1, 9))
save("horn_0", fade(filt(np.tanh(horn * 0.8), "lowpass", 3600), 0.012, 0.07), 0.7)
double = fade(horn[:int(0.17 * SR)], 0.01, 0.04)
save("horn_1", filt(np.concatenate([double, np.zeros(int(0.09 * SR)), double]), "lowpass", 3600), 0.7)

# Wail siren: the phase is closed over one period, so it loops cleanly.
length = int(4.4 * SR)
t = np.arange(length) / length
hz = 610 + 760 * np.where(t < 0.36, np.sin(t / 0.36 * np.pi / 2), np.cos((t - 0.36) / 0.64 * np.pi / 2) ** 1.4)
phase = np.cumsum(hz) / SR
phase *= round(phase[-1]) / phase[-1]
wail = np.tanh(2.2 * np.sin(2 * np.pi * phase)) + 0.3 * np.sin(4 * np.pi * phase)
save("siren", filt(np.tile(wail, 2), "lowpass", 3800)[length:], 0.7)

# Taser: crackling 19 Hz pulses
t = np.arange(int(0.9 * SR)) / SR
pulse = np.exp(-((t * 19) % 1.0) * 14)
spark = filt(rng.normal(size=len(t)), "highpass", 2200) * pulse + 0.5 * np.sign(np.sin(2 * np.pi * 95 * t)) * pulse
save("taser_0", fade(spark, 0.002, 0.15), 0.6)
beat = mix(thump(75, 44, 0.16, 1.0), np.concatenate([np.zeros(int(0.17 * SR)), thump(66, 40, 0.16, 0.7)]))
save("heart_0", beat, 0.8)
