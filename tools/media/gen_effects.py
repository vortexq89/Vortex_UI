#!/usr/bin/env python3
"""Draws the pictures Vortex's effects are made of (UI/Glow.lua, UI/Flame.lua). Everything is white with the shape in
alpha, so the game tints it, and every picture is original and drawn from a formula: reproducible and licence-clean.

  FxDash    64x8     one dash and its gap; tiled along an edge for the running lines
  FxComet   256x8    a light with a tail; one around the whole edge
  FxSweep   64x64    a slanted band of light that crosses an icon
  FxRing    64x64    a soft outline that widens and fades
  FxFlame   512x512  thirty-two pictures of flames along an edge, 256x32 each, two columns of sixteen; the first follows
                     the last, and each joins itself left to right, so the game can play them in a row and side by side

Usage: python3 tools/media/gen_effects.py [--preview out.png]   (repo root)"""
import math
import os
import sys

import numpy as np
from PIL import Image

OUT = "Media/Textures"


def save(alpha, name):
    """alpha: 2D float array 0..1 -> white RGBA TGA."""
    a = np.clip(alpha * 255 + 0.5, 0, 255).astype(np.uint8)
    white = np.full_like(a, 255)
    Image.merge("RGBA", [Image.fromarray(c) for c in (white, white, white, a)]).save(f"{OUT}/{name}.tga")


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- the running lines
def dash():
    w, h, fill = 64, 8, 35  # 55 percent of the tile is the dash, as the lines always were
    x = np.arange(w) + 0.5
    a = smoothstep(0, 1.5, x) * (1 - smoothstep(fill - 1.5, fill, x))
    save(np.tile(a, (h, 1)), "FxDash")


def comet():
    w, h, head = 256, 8, 232
    x = np.arange(w) + 0.5
    tail = np.clip(x / head, 0, 1) ** 2.4
    a = np.where(x <= head, tail, 0) * (1 - smoothstep(head - 3, head, x) * 0 )
    a = a * (1 - smoothstep(head - 2.0, head + 0.5, x))  # the head ends within two texels
    save(np.tile(a, (h, 1)), "FxComet")


def sweep():
    n = 64
    y, x = np.mgrid[0:n, 0:n] + 0.5
    # a band leaning 20 degrees, brightest on its middle line, gone at both sides of the picture
    d = (x - n / 2) - (n / 2 - y) * math.tan(math.radians(20))
    a = np.exp(-(d / 9.0) ** 2) * 0.9
    a *= smoothstep(0, 6, x) * (1 - smoothstep(n - 6, n, x))
    save(a, "FxSweep")


def ring():
    n, r, half = 64, 9.0, 1.6
    y, x = np.mgrid[0:n, 0:n] + 0.5
    inset = 6.0  # room for the soft rim
    qx = np.abs(x - n / 2) - (n / 2 - inset - r)
    qy = np.abs(y - n / 2) - (n / 2 - inset - r)
    d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r  # distance to the rounded box
    a = np.exp(-(d / half) ** 2) + 0.35 * np.exp(-(d / (half * 3)) ** 2)
    save(np.clip(a, 0, 1), "FxRing")


# ---------------------------------------------------------------- flames
def lattice(rng, px, py, pz):
    return rng.random((pz, py, px))


def sample(grid, x, y, z):
    """Smooth value noise on a grid that repeats in every direction."""
    pz, py, px = grid.shape
    x0, y0, z0 = np.floor(x).astype(int), np.floor(y).astype(int), np.floor(z).astype(int)
    fx, fy, fz = x - x0, y - y0, z - z0
    fx, fy, fz = (f * f * (3 - 2 * f) for f in (fx, fy, fz))
    out = 0
    for dz in (0, 1):
        for dy in (0, 1):
            for dx in (0, 1):
                wgt = (fx if dx else 1 - fx) * (fy if dy else 1 - fy) * (fz if dz else 1 - fz)
                out = out + wgt * grid[(z0 + dz) % pz, (y0 + dy) % py, (x0 + dx) % px]
    return out


FLAME = dict(frames=32, cols=2, w=256, h=32, ss=2)


def flame_frames():
    """Thirty-two pictures 256x32, alpha 0..1. Flames stand on the lower edge and rise; the row repeats left to right
    and the last picture leads into the first (every tongue breathes and leans in whole turns of the loop)."""
    p = FLAME
    n, w, h, ss = p["frames"], p["w"], p["h"], p["ss"]
    rng = np.random.default_rng(23)
    count = 27
    pos = (np.arange(count) + rng.uniform(-0.35, 0.35, count)) / count * w   # where a tongue stands, in texels
    foot = rng.uniform(5.0, 9.0, count)                                      # half its width at the foot
    low = rng.uniform(0.28, 0.50, count)                                     # how high it stays at least ...
    swing = rng.uniform(0.28, 0.48, count)                                   # ... and how much higher it flares
    turns = rng.integers(1, 4, count); phase = rng.uniform(0, 1, count)
    flick = rng.integers(3, 7, count); fphase = rng.uniform(0, 1, count)
    bend = rng.uniform(-1, 1, count); bturns = rng.integers(1, 3, count); bphase = rng.uniform(0, 1, count)
    inner = lattice(rng, 48, 6, 4)
    yy, xx = np.mgrid[0:h * ss, 0:w * ss]
    x = (xx + 0.5) / ss                   # texels across
    v = 1 - (yy + 0.5) / (h * ss)         # 0 at the foot, 1 at the tip
    tau = 2 * math.pi
    out = []
    for i in range(n):
        t = i / n
        gone = np.ones_like(v)
        for k in range(count):
            wave = 0.5 + 0.5 * math.sin(tau * (turns[k] * t + phase[k]))
            flutter = 0.5 + 0.5 * math.sin(tau * (flick[k] * t + fphase[k]))
            top = low[k] + swing[k] * (0.72 * wave + 0.28 * flutter)
            rel = np.clip(v / top, 0, 1)
            lean = (bend[k] * 0.5 + 0.9 * math.sin(tau * (bturns[k] * t + bphase[k]))) * 5.0 * rel ** 1.7
            dx = (x - pos[k] - lean + w / 2) % w - w / 2                      # the row joins itself left to right
            half = foot[k] * (1 - rel) ** 1.05 * (1 + 0.35 * np.sin(rel * 5.0)) + 0.4
            one = np.exp(-(dx / half) ** 2) * (1 - rel) ** 0.55 * (v < top)
            gone *= 1 - 0.9 * one
        a = 1 - gone
        churn = sample(inner, x / w * 48, v * 6 - t * 12, np.full_like(v, t * 4))  # what climbs inside a tongue
        a *= 0.74 + 0.26 * smoothstep(0.25, 0.75, churn)
        a *= 0.52 + 0.48 * (1 - v) ** 1.25                                      # light at the foot, a breath at the tip
        a = np.maximum(a, 0.55 * np.exp(-(v * h / 1.6) ** 2))                    # an unbroken line of light along the edge
        a *= 1 - smoothstep(0.86, 1.0, v)                                       # nothing reaches the upper edge
        img = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8)).resize((w, h), Image.LANCZOS)
        out.append(np.asarray(img, dtype=np.float32) / 255)
    return out


def flame():
    p = FLAME
    frames = flame_frames()
    rows = p["frames"] // p["cols"]
    sheet = np.zeros((512, 512), dtype=np.float32)
    assert rows * p["h"] <= 512 and p["cols"] * p["w"] <= 512
    for i, f in enumerate(frames):  # the game reads a row from left to right, then the next row
        r, c = divmod(i, p["cols"])
        sheet[r * p["h"]:(r + 1) * p["h"], c * p["w"]:(c + 1) * p["w"]] = f
    save(sheet, "FxFlame")
    return frames


def preview(frames, path):
    """Four of the pictures around a dark bar, in Vortex's aqua over violet, at the size of the game and three times that."""
    w, h = FLAME["w"], FLAME["h"]
    accent = np.array([0.18, 0.83, 0.97]); glow = np.array([0.36, 0.24, 0.96])
    rows = []
    for k in range(4):
        f = frames[k * 8]
        th, side = 12, 8
        im = np.zeros((70, 300, 3), dtype=np.float32) + np.array([0.13, 0.15, 0.12])
        im[:, ::17] += 0.05                                              # a ground that is not black, as the world is not
        top = np.asarray(Image.fromarray((f * 255).astype(np.uint8)).resize((w, th), Image.LANCZOS), dtype=np.float32)[:, :, None] / 255
        low = np.asarray(Image.fromarray((f * 255).astype(np.uint8)).resize((w, side), Image.LANCZOS), dtype=np.float32)[:, :, None] / 255
        x0, y0, bh = 22, 24, 22
        im[y0 - th:y0, x0:x0 + w] += top * (accent * 0.75 + glow * 0.25)
        im[y0 + bh:y0 + bh + side, x0:x0 + w] += low[::-1] * (accent * 0.4 + glow * 0.6) * 0.8
        im[y0:y0 + bh, x0:x0 + w] = np.array([0.08, 0.085, 0.11])
        im[y0:y0 + 1, x0:x0 + w] = accent * 0.9; im[y0 + bh - 1:y0 + bh, x0:x0 + w] = accent * 0.9
        rows.append(np.clip(im, 0, 1))
    one = np.concatenate(rows[:2], axis=1)
    big = np.concatenate(rows[2:], axis=1)
    big = np.asarray(Image.fromarray((big * 255).astype(np.uint8)).resize((big.shape[1] * 3, big.shape[0] * 3), Image.NEAREST), dtype=np.float32) / 255
    pad = np.zeros((one.shape[0], big.shape[1], 3), dtype=np.float32) + 0.03
    pad[:, :one.shape[1]] = one
    Image.fromarray((np.concatenate([pad, big], axis=0) * 255).astype(np.uint8)).save(path)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    dash(); comet(); sweep(); ring()
    made = flame()
    if "--preview" in sys.argv:
        preview(made, sys.argv[sys.argv.index("--preview") + 1])
    print("effects:", sorted(f for f in os.listdir(OUT) if f.startswith("Fx")))
