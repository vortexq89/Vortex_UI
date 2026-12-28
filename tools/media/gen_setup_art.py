#!/usr/bin/env python3
"""The living vortex behind the setup: two square pictures, light on black, drawn additively, tinted by the theme and turned
at different speeds (Config/Setup.lua). SetupArms: broad soft arms and the core. SetupDust: fine threads and stars.

  python3 tools/media/gen_setup_art.py      writes Media/Window/SetupArms.png and SetupDust.png"""
import pathlib

import numpy as np
from PIL import Image

OUT = pathlib.Path(__file__).resolve().parents[2] / "Media" / "Window"
N = 1024
rng = np.random.default_rng(7)


def noise(cells, octaves=4):
    """Smooth noise in polar coordinates: seamless around the circle."""
    out, amp = np.zeros((N, N), np.float32), 1.0
    for o in range(octaves):
        a, r = cells[0] * 2 ** o, cells[1] * 2 ** o
        grid = rng.random((r + 2, a), dtype=np.float32)
        x, y = TURN * a, R * r
        x0, y0 = np.floor(x).astype(int), np.clip(np.floor(y).astype(int), 0, r)
        fx, fy = x - np.floor(x), y - np.floor(y)
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        x1 = (x0 + 1) % a
        x0 %= a
        top = grid[y0, x0] * (1 - fx) + grid[y0, x1] * fx
        low = grid[y0 + 1, x0] * (1 - fx) + grid[y0 + 1, x1] * fx
        out += amp * (top * (1 - fy) + low * fy)
        amp *= 0.55
    return out / out.max()


yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
X, Y = (xx + 0.5) / N * 2 - 1, (yy + 0.5) / N * 2 - 1
D = np.sqrt(X * X + Y * Y)
R = np.clip(D, 0, 0.9999)
ANGLE = np.arctan2(Y, X)
WIND = 2.35 * np.log(R + 0.055)              # how far the arms are wound at this distance
TURN = ((ANGLE - WIND) / (2 * np.pi)) % 1.0  # an angle that follows the arms
EDGE = np.clip((1 - D) / 0.45, 0, 1) ** 1.6  # nothing left at the border of the square


def save(name, v):
    v = np.clip(v, 0, 1) * 255 + (rng.random((N, N)) - 0.5) * 1.6  # (a little noise: no steps in the dark)
    v = np.where(D > 0.995, 0, v)
    Image.fromarray(np.clip(v, 0, 255).astype(np.uint8), "L").convert("RGB").save(OUT / name)
    print(name, (OUT / name).stat().st_size // 1024, "KB")


arms = 0.5 + 0.5 * np.cos(2 * np.pi * TURN * 3)
clouds = noise((6, 5))
body = arms ** 2.4 * (0.35 + 0.9 * clouds ** 1.6)
core = np.exp(-(D / 0.10) ** 2) * 0.75 + np.exp(-(D / 0.27) ** 2) * 0.28
save("SetupArms.png", (body * 0.62 * np.exp(-(D / 0.62) ** 2) + core) * EDGE)

threads = noise((22, 3), 5)
fine = np.clip((threads - 0.55) / 0.45, 0, 1) ** 1.7
lanes = 0.25 + 0.75 * (0.5 + 0.5 * np.cos(2 * np.pi * (TURN * 3 + 0.06))) ** 1.5
dust = fine * lanes * np.exp(-((D - 0.34) / 0.36) ** 2) * 0.85
stars = np.zeros((N, N), np.float32)
for _ in range(420):
    a, d = rng.random() * 2 * np.pi, 0.08 + 0.86 * rng.random() ** 0.8
    cx, cy = (np.cos(a) * d + 1) / 2 * N, (np.sin(a) * d + 1) / 2 * N
    size, light = 0.7 + 1.1 * rng.random() ** 3, 0.25 + 0.75 * rng.random() ** 2
    x0, y0 = int(cx) - 6, int(cy) - 6
    if 0 <= x0 < N - 13 and 0 <= y0 < N - 13:
        px, py = np.meshgrid(np.arange(x0, x0 + 13) - cx, np.arange(y0, y0 + 13) - cy)
        stars[y0:y0 + 13, x0:x0 + 13] += light * np.exp(-(px * px + py * py) / (2 * size * size))
save("SetupDust.png", (dust + stars * 0.9) * EDGE)
