#!/usr/bin/env python3
"""Draws the pictures Vortex's effects are made of (UI/Glow.lua, UI/Flame.lua). Everything is white with the shape in
alpha, so the game tints it, and every picture is original and drawn from a formula: reproducible and licence-clean.

  FxDash    64x8     one dash and its gap; tiled along an edge for the running lines
  FxComet   256x8    a light with a tail; one around the whole edge
  FxSweep   64x64    a slanted band of light that crosses an icon
  FxRing    64x64    a soft outline that widens and fades
  FxFlame   512x512  thirty-two pictures of flames along an edge, 256x32 each, two columns of sixteen; the first follows
                     the last, and each joins itself left to right, so the game can play them in a row and side by side
  FxEmbers, FxFrost, FxArcs, FxWisps, FxThorns, FxMist
            512x512  the edges of the other themes, drawn and played the same way: low fire with sparks flying off, ice that
                     glints, lightning along the edge, swaying tendrils, thorns that breathe, a drifting haze with stars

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


# ---------------------------------------------------------------- the edges of the other themes
TAU = 2 * math.pi


def field():
    """x and height (in texels, from the edge outward) of one picture, at twice its size."""
    w, h, ss = FLAME["w"], FLAME["h"], FLAME["ss"]
    yy, xx = np.mgrid[0:h * ss, 0:w * ss]
    return (xx + 0.5) / ss, h - (yy + 0.5) / ss


def across(x, at):
    """How far x is from `at`, the shorter way round: the row joins itself left to right."""
    w = FLAME["w"]
    return (x - at + w / 2) % w - w / 2


def base_line(y, strength=0.6, thick=1.5):
    """The unbroken line of light every edge stands on."""
    return strength * np.exp(-(y / thick) ** 2)


def shrink(a, y):
    """Nothing reaches the upper edge of a picture; back to its real size."""
    w, h = FLAME["w"], FLAME["h"]
    a = a * (1 - smoothstep(h * 0.86, h, y))
    img = Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8)).resize((w, h), Image.LANCZOS)
    return np.asarray(img, dtype=np.float32) / 255


def over(*layers):
    """Lights laid over each other, never brighter than one."""
    gone = 1
    for a in layers:
        gone = gone * (1 - np.clip(a, 0, 1))
    return 1 - gone


def embers_frames():
    """Phoenix: a low bed of fire, and sparks that fly up from it, drift and go out."""
    rng, n = np.random.default_rng(5), FLAME["frames"]
    x, y = field()
    bed = flame_frames()
    count = 34
    born, start = rng.uniform(0, 1, count), (np.arange(count) + rng.uniform(-.5, .5, count)) / count * FLAME["w"]
    drift, turns, size = rng.uniform(-13, 13, count), rng.integers(1, 3, count), rng.uniform(0.65, 1.25, count)
    out = []
    for i in range(n):
        t = i / n
        sparks = np.zeros_like(x)
        for k in range(count):
            life = (t * turns[k] + born[k]) % 1
            at = start[k] + drift[k] * life + 2.2 * math.sin(TAU * (life * 1.5 + born[k]))
            high = 2 + 25 * life ** 0.85
            glow = (1 - life) ** 0.7 * min(1, life * 9)
            d2 = across(x, at) ** 2 + ((y - high) / 1.35) ** 2
            sparks = np.maximum(sparks, glow * (np.exp(-d2 / size[k] ** 2) + 0.28 * np.exp(-d2 / (size[k] * 3) ** 2)))
        low = np.zeros((FLAME["h"], FLAME["w"]), np.float32)
        half = np.asarray(Image.fromarray((bed[i] * 255).astype(np.uint8)).resize((FLAME["w"], 19), Image.LANCZOS), np.float32) / 255
        low[-19:] = half
        out.append(over(low * 0.95, shrink(sparks, y)))
    return out


def frost_frames():
    """Clean: crystals of ice on the edge; a glint runs along them once in the loop."""
    rng, n, w = np.random.default_rng(11), FLAME["frames"], FLAME["w"]
    x, y = field()
    count = 25
    at = (np.arange(count) + rng.uniform(-.32, .32, count)) / count * w
    tall, half = rng.uniform(8, 25, count), rng.uniform(2.4, 5.0, count)
    lean, phase = rng.uniform(-.30, .30, count), rng.uniform(0, 1, count)
    parts = []
    for k in range(count):
        dx = across(x, at[k]) - lean[k] * y
        room = half[k] * np.clip(1 - y / tall[k], 0, 1) ** 0.8             # a blade: straight sides, a point
        inside = smoothstep(-0.7, 0.7, room - np.abs(dx)) * (y < tall[k])
        rim = np.exp(-((room - np.abs(dx)) / 0.8) ** 2) * (y < tall[k])
        ridge = np.exp(-((dx - 0.15 * half[k]) / 0.55) ** 2) * inside
        face = np.where(dx < 0.15 * half[k], 0.42, 0.20) * inside
        parts.append((face, rim * 0.75 + ridge * 0.55))
    out = []
    for i in range(n):
        t = i / n
        layers = []
        for k, (face, line) in enumerate(parts):
            glint = math.exp(-(float(across(np.array(at[k]), t * w)) / 17) ** 2)
            breath = 0.86 + 0.14 * math.sin(TAU * (t + phase[k]))
            layers.append(face * (breath + 0.9 * glint) + line * (0.62 * breath + 0.6 * glint))
        out.append(shrink(over(base_line(y, 0.75), *layers), y))
    return out


def arcs_frames():
    """Vivid: lightning along the edge. Four strands bend in whole turns of the loop, and forks flash up from them."""
    rng, n, w = np.random.default_rng(17), FLAME["frames"], FLAME["w"]
    x, y = field()
    xs = (np.arange(w * FLAME["ss"]) + 0.5) / FLAME["ss"]
    waves = [[(rng.integers(2, 15), rng.integers(-3, 4) or 1, rng.uniform(0, 1), rng.uniform(.5, 1)) for _ in range(7)] for _ in range(4)]
    forks = [(rng.uniform(0, w), rng.uniform(0, 1), rng.uniform(12, 24), rng.uniform(-9, 9), rng.uniform(0, 1, 5)) for _ in range(13)]
    out = []
    for i in range(n):
        t = i / n
        layers = [base_line(y, 0.7)]
        for s, strand in enumerate(waves):
            path = sum(a * np.abs(((f * xs / w + v * t + ph) % 1) * 2 - 1) for f, v, ph, a in strand) / sum(a for *_, a in strand)
            path = 1.5 + (path - path.min()) / (np.ptp(path) + 1e-6) * (6.5 + 3.4 * s)
            d = np.abs(y - path[None, :])
            power = 0.55 + 0.45 * math.sin(TAU * (t * (s + 1) + s * 0.27))
            layers += [np.exp(-(d / 0.62) ** 2) * (0.35 + 0.6 * power), 0.22 * np.exp(-(d / 2.8) ** 2) * power]
        for at, born, tall, reach, kinks in forks:
            life = (t - born) % 1
            if life > 0.3:
                continue
            flash = math.sin(math.pi * life / 0.3) * (0.7 + 0.3 * math.cos(TAU * life * 11))
            v = np.clip(y / tall, 0, 1)
            bend = np.interp(v, np.linspace(0, 1, 6), np.concatenate([[0], (kinks - 0.5) * 8 + np.linspace(.2, 1, 5) * reach]))
            d = np.abs(across(x, at + bend))
            layers += [(y < tall) * flash * (1 - 0.6 * v) * np.exp(-(d / 0.7) ** 2), (y < tall) * flash * 0.25 * np.exp(-(d / 3) ** 2)]
        out.append(shrink(over(*layers), y))
    return out


def wisps_frames():
    """Grove: tendrils that sway like grass under water, a bead of light at some of their tips."""
    rng, n, w = np.random.default_rng(29), FLAME["frames"], FLAME["w"]
    x, y = field()
    count = 40
    at = (np.arange(count) + rng.uniform(-.45, .45, count)) / count * w
    tall, curl, phase = rng.uniform(9, 26, count), rng.uniform(-7, 7, count), rng.uniform(0, 1, count)
    turns, thick = rng.integers(1, 3, count), rng.uniform(0.9, 1.7, count)
    out = []
    for i in range(n):
        t = i / n
        layers = [base_line(y, 0.62), 0.16 * np.exp(-(y / 9) ** 2)]
        for k in range(count):
            v = np.clip(y / tall[k], 0, 1)
            sway = curl[k] * v ** 2 + 4.2 * v ** 1.6 * math.sin(TAU * (turns[k] * t + phase[k])) + 1.2 * np.sin(v * 5 + TAU * (t + phase[k]))
            d = across(x, at[k] + sway)
            leaf = thick[k] * (1 - v) ** 0.7 * (1 + 0.8 * np.sin(np.pi * v)) + 0.12
            layers.append((y < tall[k]) * np.exp(-(d / leaf) ** 2) * (0.80 - 0.42 * v))
            if k % 4 == 0:
                tip = curl[k] + 4.2 * math.sin(TAU * (turns[k] * t + phase[k])) + 1.2 * math.sin(5 + TAU * (t + phase[k]))
                d2 = across(x, at[k] + tip) ** 2 + (y - tall[k]) ** 2
                pulse = 0.55 + 0.45 * math.sin(TAU * (t + phase[k] * 3))
                layers.append(pulse * (0.95 * np.exp(-d2 / 1.3) + 0.35 * np.exp(-d2 / 9)))
        out.append(shrink(over(*layers), y))
    return out


def thorns_frames():
    """Crimson: hooked thorns that swell one after the other, like a pulse running along the edge."""
    rng, n, w = np.random.default_rng(37), FLAME["frames"], FLAME["w"]
    x, y = field()
    count = 23
    at = (np.arange(count) + rng.uniform(-.22, .22, count)) / count * w
    tall, half = rng.uniform(12, 24, count), rng.uniform(3.4, 5.4, count)
    hook = np.where(np.arange(count) % 2 == 0, 1, -1) * rng.uniform(4, 9, count)
    out = []
    for i in range(n):
        t = i / n
        layers = [base_line(y, 0.85, 1.8)]
        for k in range(count):
            beat = (0.5 + 0.5 * math.cos(TAU * (t * 2 - at[k] / w * 2))) ** 3
            high = tall[k] * (0.72 + 0.28 * beat)
            v = np.clip(y / high, 0, 1)
            d = across(x, at[k] + hook[k] * v ** 2.1)
            room = half[k] * (1 - v) ** 1.25
            inside = smoothstep(-0.6, 0.6, room - np.abs(d)) * (y < high)
            rim = np.exp(-((room - np.abs(d)) / 0.75) ** 2) * (y < high)
            layers += [inside * (0.34 + 0.38 * beat) * (1 - 0.35 * v), rim * (0.52 + 0.4 * beat)]
        out.append(shrink(over(*layers), y))
    return out


def mist_frames():
    """Moonlight: a haze that drifts along the edge, with small stars that come and go."""
    rng, n, w, h = np.random.default_rng(41), FLAME["frames"], FLAME["w"], FLAME["h"]
    x, y = field()
    near, far = lattice(rng, 8, 4, 4), lattice(rng, 16, 6, 4)
    stars = [(rng.uniform(0, w), rng.uniform(5, 24), rng.uniform(0, 1), rng.uniform(.8, 1.25)) for _ in range(17)]
    out = []
    for i in range(n):
        t = i / n
        fog = 0.6 * sample(near, x / w * 8 + t * 8, y / h * 2.2, np.full_like(x, t * 4)) \
            + 0.4 * sample(far, x / w * 16 - t * 16, y / h * 4, np.full_like(x, t * 4))
        top = 6 + 21 * smoothstep(0.25, 0.8, fog)
        haze = 0.62 * np.clip(1 - y / top, 0, 1) ** 1.3 * (0.55 + 0.45 * fog)
        layers = [base_line(y, 0.7, 1.4), haze]
        for at, high, ph, size in stars:
            shine = max(0, math.sin(TAU * (t + ph))) ** 3
            dx, dy = across(x, at), y - high
            cross = np.exp(-np.abs(dx) / (1.9 * size) - (dy / 0.55) ** 2) + np.exp(-np.abs(dy) / (1.9 * size) - (dx / 0.55) ** 2)
            layers.append(shine * np.clip(cross + 0.8 * np.exp(-(dx ** 2 + dy ** 2) / size), 0, 1))
        out.append(shrink(over(*layers), y))
    return out


EDGES = {"FxEmbers": embers_frames, "FxFrost": frost_frames, "FxArcs": arcs_frames, "FxWisps": wisps_frames,
         "FxThorns": thorns_frames, "FxMist": mist_frames}


def sheet_of(frames, name):
    p = FLAME
    rows = p["frames"] // p["cols"]
    sheet = np.zeros((512, 512), dtype=np.float32)
    assert rows * p["h"] <= 512 and p["cols"] * p["w"] <= 512
    for i, f in enumerate(frames):  # the game reads a row from left to right, then the next row
        r, c = divmod(i, p["cols"])
        sheet[r * p["h"]:(r + 1) * p["h"], c * p["w"]:(c + 1) * p["w"]] = f
    save(sheet, name)


def look_over(edges, path):
    """Every edge in the colours of its theme, four pictures of the loop, twice their size."""
    ink = {"FxFlame": (.22, .74, 1), "FxEmbers": (1, .42, .06), "FxFrost": (.48, .76, 1), "FxArcs": (.72, .48, 1), "FxWisps": (.27, .86, .60),
           "FxThorns": (1, .25, .36), "FxMist": (.82, .87, .96)}
    rows = []
    for name, frames in edges.items():
        row = []
        for k in (0, 5, 10, 16):
            im = np.zeros((44, 256, 3), np.float32) + np.array([.12, .13, .14], np.float32)
            im[32:] = (.05, .055, .08)
            a = frames[k][:, :, None] * 0.9
            im[:32] = im[:32] * (1 - a) + np.array(ink[name], np.float32) * a
            row.append(im)
        rows.append(np.concatenate(row, axis=1))
    im = np.concatenate(rows, axis=0)
    Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8)).resize((im.shape[1] * 2, im.shape[0] * 2), Image.LANCZOS).save(path)


def flame():
    frames = flame_frames()
    sheet_of(frames, "FxFlame")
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
    edges = {"FxFlame": made}
    for name, draw in EDGES.items():
        edges[name] = draw()
        sheet_of(edges[name], name)
    if "--edges" in sys.argv:
        look_over(edges, sys.argv[sys.argv.index("--edges") + 1])
    if "--preview" in sys.argv:
        preview(made, sys.argv[sys.argv.index("--preview") + 1])
    print("effects:", sorted(f for f in os.listdir(OUT) if f.startswith("Fx")))
