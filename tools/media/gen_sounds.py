#!/usr/bin/env python3
# Copyright (c) 2026 VortexQ8. All rights reserved.
"""Makes Vortex's own alert sounds (Media/Sounds/Vortex/*.ogg) out of plain tones: no samples, nothing taken from anywhere.
Run from the repo root: python3 tools/media/gen_sounds.py  (needs ffmpeg with libvorbis)"""
import pathlib
import subprocess

import numpy as np

OUT = pathlib.Path(__file__).resolve().parents[2] / "Media" / "Sounds" / "Vortex"
RATE = 44100
rng = np.random.default_rng(8)


def t(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def tone(freq, seconds, decay, partials=((1, 1.0),), attack=0.004):
    x = t(seconds)
    wave = sum(a * np.sin(2 * np.pi * freq * k * x) * np.exp(-x * decay * (0.6 + 0.4 * k)) for k, a in partials)
    return wave * np.clip(x / attack, 0, 1)


def at(length, *parts):
    out = np.zeros(int(RATE * length))
    for start, wave in parts:
        i = int(RATE * start)
        n = min(len(wave), len(out) - i)
        out[i:i + n] += wave[:n]
    return out


BELL = ((1, 1.0), (2.76, 0.45), (5.4, 0.2), (8.9, 0.08))
GLASS = ((1, 1.0), (2, 0.25), (3.01, 0.35), (4.2, 0.12))
SOFT = ((1, 1.0), (2, 0.3), (3, 0.1))


def sweep(f0, f1, seconds):
    x = t(seconds)
    f = f0 * (f1 / f0) ** (x / seconds)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def whoosh(seconds=0.55):
    x = t(seconds)
    noise = rng.standard_normal(len(x))
    out, y = np.zeros_like(noise), 0.0
    cut = 0.02 + 0.25 * np.sin(np.pi * x / seconds) ** 2
    for i, n in enumerate(noise):
        y += cut[i] * (n - y)
        out[i] = y
    return out * np.sin(np.pi * x / seconds) ** 1.5


SOUNDS = {
    "Crystal": at(0.9, (0, tone(1318.5, 0.9, 6, GLASS)), (0.07, 0.8 * tone(1975.5, 0.8, 7, GLASS))),
    "Bell": tone(880, 1.4, 3.2, BELL),
    "Ready": at(0.6, (0, tone(659.3, 0.3, 10, SOFT)), (0.09, tone(987.8, 0.5, 8, SOFT))),
    "Warning": at(0.6, (0, tone(740, 0.22, 7, SOFT)), (0.2, tone(554.4, 0.4, 7, SOFT))),
    "Alarm": at(0.62, *[(i * 0.15, tone(1046.5 if i % 2 == 0 else 830.6, 0.14, 5, ((1, 1), (3, 0.3), (5, 0.12)))) for i in range(4)]),
    "Pop": sweep(420, 1100, 0.09) * np.exp(-t(0.09) * 26),
    "Whoosh": whoosh(),
    "Gong": tone(146.8, 2.0, 1.9, ((1, 1.0), (1.51, 0.6), (2.31, 0.5), (3.14, 0.3), (4.6, 0.15)), attack=0.02),
}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, wave in SOUNDS.items():
        wave = wave / np.abs(wave).max() * 0.8
        tail = int(RATE * 0.02)
        wave[-tail:] *= np.linspace(1, 0, tail)
        raw = (wave * 32767).astype("<i2").tobytes()
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                        str(OUT / (name + ".ogg"))], input=raw, check=True)
        print("%-8s %.2f s" % (name, len(wave) / RATE))
