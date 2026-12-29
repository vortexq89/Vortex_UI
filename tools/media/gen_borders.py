#!/usr/bin/env python3
"""Draws the picture borders for icons (Core/Borders.lua): one 128x128 TGA each. The icon lies on the 96x96 in the middle, so a
border may reach a sixth of the icon's half over its edge (flames, spikes, gems) and covers a few texels of the icon.

Every border is a height map lit from the upper left, coloured by a ramp from its shade to its light. Two kinds:
  grey ones (TINT)  are drawn in greys, and the game multiplies the player's colour into them
  painted ones      bring their own colours
All of it is drawn from formulas here: nothing is copied or traced.

Usage: python3 tools/media/gen_borders.py [--sheet out.png icon.png ...]   (repo root)"""
import argparse

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

OUT = "Media/Textures"
N, SS = 128, 4
HALF = 48.0  # half the icon, in texels
yy, xx = np.mgrid[0:N * SS, 0:N * SS]
X, Y = (xx + 0.5) / SS - N / 2, (yy + 0.5) / SS - N / 2  # from the centre, y down
AX, AY = np.abs(X), np.abs(Y)
ALONG = np.minimum(AX, AY) / HALF          # 0 in the middle of a side, 1 at a corner
DIAG = (AX + AY) / np.sqrt(2)              # distance along the diagonal
ANG = np.arctan2(Y, X)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def box(r, half=HALF):
    """Signed distance to the rounded edge of the icon: below 0 inside."""
    qx, qy = AX - (half - r), AY - (half - r)
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r


def noise(seed, scale, octaves=4):
    rng = np.random.default_rng(seed)
    out, amp, total = np.zeros_like(X), 1.0, 0.0
    for o in range(octaves):
        g = gaussian_filter(rng.standard_normal(X.shape), scale * SS / 2 ** o, mode="wrap")
        out += amp * g / g.std()
        total += amp
        amp *= 0.5
    return out / total


def ramp(stops, t):
    """stops: [(position, (r, g, b))] in 0..1 -> an RGB picture."""
    pos = [p for p, _ in stops]
    return np.stack([np.interp(t, pos, [c[i] for _, c in stops]) for i in range(3)], -1)


def light(h, depth=1.0, shine=0.5, gloss=18):
    """Diffuse and shine of a height map (in texels) under a lamp at the upper left."""
    gy, gx = np.gradient(gaussian_filter(h, SS * 0.35), 1 / SS)
    n = np.stack([-gx * depth, -gy * depth, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    lamp = np.array([-0.45, -0.68, 0.58]); lamp /= np.linalg.norm(lamp)
    half = lamp + np.array([0, 0, 1.0]); half /= np.linalg.norm(half)
    diff = np.clip(n @ lamp, 0, 1)
    return diff, shine * np.clip(n @ half, 0, 1) ** gloss


def band(d, inner, outer, soft=0.6):
    return step(-inner - soft, -inner + soft, d) * (1 - step(outer - soft, outer + soft, d))


def bevel(d, inner, outer, height=3.0, power=2.4):
    """A round moulding between -inner and outer."""
    mid, half = (outer - inner) / 2, (outer + inner) / 2
    t = np.clip(np.abs(d - mid) / half, 0, 1)
    return height * (1 - t ** power) ** (1 / power)


def over(base, rgb, a):
    """Lays colour rgb with cover a (premultiplied) on the RGBA picture base."""
    a = a[..., None]
    c = rgb if np.ndim(rgb) == 3 else np.broadcast_to(np.array(rgb, float), base.shape[:2] + (3,))
    out = base.copy()
    out[..., :3] = c * a + base[..., :3] * (1 - a)
    out[..., 3:] = a + base[..., 3:] * (1 - a)
    return out


def blank():
    return np.zeros(X.shape + (4,))


def grade(diff, spec, stops):
    return np.clip(ramp(stops, diff) + spec[..., None], 0, 1)


def body(d, inner, outer, h, stops, shine=0.5, gloss=18, depth=1.0, rim=(0, 0, 0), rimw=1.3, base=None):
    """The usual border: a dark line on both sides, the lit body between them."""
    im = base if base is not None else blank()
    im = over(im, rim, band(d, inner + rimw, outer + rimw))
    diff, spec = light(h, depth, shine, gloss)
    return over(im, grade(diff, spec, stops), band(d, inner, outer))


def glow(im, d, colour, reach, strength):
    """Light around the outer edge, under what is there."""
    a = strength * np.exp(-(np.maximum(d, 0) / reach) ** 2) * step(-3, 0, d) * (1 - step(13.0, 15.8, np.maximum(AX, AY) - HALF))
    under = over(blank(), colour, np.clip(a, 0, 1))
    a_top = im[..., 3:]
    out = under * (1 - a_top) + im
    out[..., 3:] = a_top + under[..., 3:] * (1 - a_top)
    return out


def hexa(s):
    return tuple(int(s[i:i + 2], 16) / 255 for i in (0, 2, 4))


def metal(dark, mid, lit, white="ffffff"):
    return [(0, hexa(dark)), (0.35, hexa(mid)), (0.72, hexa(lit)), (1, hexa(white))]


GREY = [(0, (.16,) * 3), (0.3, (.42,) * 3), (0.6, (.74,) * 3), (0.85, (.95,) * 3), (1, (1,) * 3)]


def corner_mask(length, soft=1.0):
    """1 near the corners: the last `length` texels of each side."""
    return step(HALF - length - soft, HALF - length + soft, np.minimum(AX, AY))


def gem(cx, cy, r, stops, im, rim=(0.05, 0.03, 0.02), facet=False):
    """A round (or cut) stone at every corner or side: cx, cy measured from the centre, mirrored."""
    dx, dy = AX - cx, AY - cy
    if cx == 0:
        dx = X
    if cy == 0:
        dy = Y
    q = (np.abs(dx) + np.abs(dy)) / np.sqrt(2) * 1.12 if facet else np.hypot(dx, dy)
    h = np.sqrt(np.clip(r * r - q * q, 0, None)) if not facet else np.clip(r - q, 0, None) * 0.9
    im = over(im, rim, 1 - step(r + 0.9, r + 2.0, q))
    diff, spec = light(h, 0.9, 0.9, 30)
    return over(im, grade(diff, spec, stops), 1 - step(r - 0.5, r + 0.5, q))


def tongues(seed, count, low, high, width, lean=0.3, up=1.0):
    """Flames standing on the icon's edge, pointing outwards and leaning up: how far they reach, at every pixel."""
    rng = np.random.default_rng(seed)
    reach = np.zeros_like(X)
    side = np.where(AX > AY, np.where(X > 0, 1, 3), np.where(Y > 0, 2, 0))
    d = box(6)
    for s in range(4):
        u = X if s in (0, 2) else -Y      # along the side; on the left and right "along" is upwards
        size = {0: up, 1: 0.74, 2: 0.34, 3: 0.74}[s]
        for k in range(count):
            at = (k + 0.5 + rng.uniform(-0.3, 0.3)) / count * 2 * HALF - HALF
            tall = rng.uniform(low, high) * size
            w = width * rng.uniform(0.75, 1.25)
            bend = rng.uniform(-lean, lean) if s in (0, 2) else lean + 0.35
            out = np.maximum(d, 0)
            off = u - at - bend * out * (0.35 + out / 16) - 0.9 * np.sin(out * 0.55 + k * 2.1) * step(0, 5, out)
            t = np.clip(np.abs(off) / w, 0, 1)
            tip = tall * (1 - t) ** 0.95
            reach = np.where(side == s, np.maximum(reach, tip), reach)
    return reach, d


# ---------------------------------------------------------------- the grey ones
def bevel_():
    d = box(5)
    return body(d, 6, 2.5, bevel(d, 6, 2.5, 3.2), GREY, 0.35)


def double():
    d = box(5)
    im = over(blank(), (0, 0, 0), band(d, 8.2, 3.4))
    for a, b in ((-0.6, 2.4), (6.9, -4.4)):
        diff, spec = light(bevel(d, a, b, 1.4), 1, 0.3)
        im = over(im, grade(diff, spec, GREY), band(d, a, b))
    return im


def brackets():
    d = box(3)
    m = corner_mask(20)
    im = over(blank(), (0, 0, 0), band(d, 1.2, 1.2))
    lit = grade(*light(bevel(d, 5.2, 3.2, 3), 1, 0.35), GREY)
    im = over(im, (0, 0, 0), band(d, 6.6, 4.6) * corner_mask(21.6))
    return over(im, lit, band(d, 5.2, 3.2) * m)


def neon():
    d = box(7)
    im = over(blank(), (0, 0, 0), band(d, 5.5, 2.0) * 0.85)
    core = np.exp(-((d + 1.6) / 1.5) ** 2)
    halo_ = 0.62 * np.exp(-(np.abs(d + 1.6) / 6.0) ** 1.5)
    im = over(im, (0.92,) * 3, np.clip(halo_, 0, 1) * (1 - step(12.5, 15.5, np.maximum(AX, AY) - HALF)))
    return over(im, (1, 1, 1), core)


def studs():
    d = box(4)
    im = body(d, 6.5, 2.5, bevel(d, 6.5, 2.5, 2.2, 5), [(0, (.12,) * 3), (.5, (.4,) * 3), (1, (.66,) * 3)], 0.2)
    for p in (0, 23, 46):
        for a, b in ((p, 46), (46, p)):
            im = gem(a, b, 2.9, GREY, im, (0.05,) * 3)
    return im


def rope():
    d = box(8)
    u = np.where(AX > AY, Y, X)
    sign = np.where(AX > AY, np.sign(X), -np.sign(Y))
    twist = np.sin((u * sign + d * 1.1) * 2 * np.pi / 8.0)
    return body(d, 5.5, 2.5, bevel(d, 5.5, 2.5, 3.2, 2) + 0.85 * twist, GREY, 0.3)


# ---------------------------------------------------------------- the painted ones
def onyx():
    d = box(6)
    h = bevel(d, 7, 2.8, 3.4, 3)
    im = body(d, 7, 2.8, h, [(0, hexa("050507")), (.5, hexa("16171d")), (.8, hexa("2c2e38")), (1, hexa("4a4e5c"))], 0.75, 40)
    return im


def iron():
    d = box(3)
    h = bevel(d, 7.5, 2.5, 2.4, 6) + 0.5 * noise(5, 2.2)
    im = body(d, 7.5, 2.5, h, metal("17181b", "3a3d42", "6d7278", "b9c0c8"), 0.25)
    for a, b in ((45, 45), (15, 45.5), (45.5, 15)):
        im = gem(a, b, 2.7, metal("202226", "565b62", "9aa1a9", "eef2f6"), im)
    return im


def steel():
    d = box(5)
    u = np.where(AX > AY, Y, X)
    brush = 0.16 * np.sin(u * 1.7 + 3 * noise(9, 5))
    return body(d, 6.5, 2.8, bevel(d, 6.5, 2.8, 3, 3) + brush, metal("1d242c", "566472", "a5b4c2", "ffffff"), 0.5)


def silver():
    d = box(6)
    h = bevel(d, 7.5, -1.8, 2.0) + bevel(d, 1.0, 3.0, 1.9)
    im = body(d, 7.5, 3.0, h, metal("3a4048", "8c949e", "d4dae0", "ffffff"), 0.6)
    return gem(45.5, 45.5, 4.4, metal("2a2f52", "5a6bc0", "a9b8ff", "ffffff"), im, facet=True)


GOLD = metal("3a1c04", "a2670f", "f0bf45", "fff6cf")


def gold():
    d = box(5)
    return body(d, 6.5, 2.8, bevel(d, 6.5, 2.8, 3.3), GOLD, 0.55, rim=hexa("140800"))


def royal():
    d = box(4)
    u = np.where(AX > AY, Y, X)
    beads = np.clip(np.cos(u * 2 * np.pi / 6.4), 0, 1) ** 0.6 * np.exp(-((d + 3.4) / 1.5) ** 2) * 1.8
    h = bevel(d, 8.2, -5.8, 1.5) + bevel(d, 0.8, 3.2, 1.9) + beads
    im = body(d, 8.2, 3.2, h, GOLD, 0.6, rim=hexa("140800"))
    im = gem(46, 46, 6.2, GOLD, im, hexa("140800"), True)
    return gem(46, 46, 3.6, metal("4a0410", "b5122b", "ff5d6c", "ffffff"), im, hexa("2a0208"))


def bronze():
    d = box(3)
    h = bevel(d, 7.5, 2.6, 2.6, 5) + 0.45 * noise(21, 3)
    im = body(d, 7.5, 2.6, h, metal("1c0f08", "6b3d1f", "b9793f", "f7d7a6"), 0.3)
    plate = step(HALF - 17, HALF - 15.5, ALONG * HALF)
    lit = grade(*light(bevel(d, 9, 4, 3, 5) + 0.4 * noise(22, 3), 1, 0.35), metal("22120a", "7d4a27", "cf8d4c", "ffe3b5"))
    im = over(im, hexa("0d0603"), band(d, 10.2, 5.2) * step(HALF - 18.4, HALF - 17, ALONG * HALF))
    im = over(im, lit, band(d, 9, 4) * plate)
    return gem(43.5, 43.5, 2.9, metal("22120a", "8a5630", "e0a565", "fff0cf"), im)


VORTEX = metal("071c33", "0f5f8f", "2fd3f7", "e9fdff")
VIOLET = metal("12083a", "3b22a8", "7d62ff", "efe9ff")


def vortex():
    """Four blades, one around each corner, turning the same way, like the emblem."""
    d = box(6)
    im = body(d, 5.5, 2.4, bevel(d, 5.5, 2.4, 2.4), metal("060a1c", "141d4a", "2f3f94", "8fa2ff"), 0.35, rim=hexa("02030a"))
    turn = (ANG / (np.pi / 2) - 0.5) % 1.0             # 0..1 from one corner to the next, clockwise
    wide = np.clip(6.6 * (1 - turn / 0.93), 0, None) ** 0.9 * step(0, 0.05, turn) + 0.01
    c = d - 1.2 + 1.5 * turn
    on = turn < 0.93
    im = over(im, hexa("02101c"), (1 - step(wide + 0.5, wide + 1.6, np.abs(c))) * on)
    h = 3.4 * np.clip(1 - (np.abs(c) / np.maximum(wide, 0.3)) ** 2, 0, 1)
    im = over(im, grade(*light(h, 1, 0.7, 24), VORTEX), (1 - step(wide - 0.6, wide + 0.3, np.abs(c))) * on * (wide > 0.5))
    return glow(im, d, hexa("2fa8f7"), 6.5, 0.55)


def crystal():
    """Cut aqua crystals growing outwards from the corners."""
    d = box(5)
    im = body(d, 5.5, 2.2, bevel(d, 5.5, 2.2, 2.6), VIOLET, 0.4, rim=hexa("050214"))
    rng = np.random.default_rng(4)
    for k, (tilt, size, w) in enumerate(((0.0, 21, 5.6), (0.62, 16, 4.4), (-0.62, 16, 4.4), (1.05, 12, 3.4), (-1.05, 12, 3.4))):
        a = np.pi / 4 + tilt
        ox, oy = 42, 42
        along = (AX - ox) * np.cos(a) + (AY - oy) * np.sin(a)
        side = -(AX - ox) * np.sin(a) + (AY - oy) * np.cos(a)
        tip = size
        width = np.where(along < tip * 0.45, w * (0.72 + 0.28 * along / (tip * 0.45)), w * (tip - along) / (tip * 0.55))
        width = np.where(along < -4, 0, np.maximum(width, 0))
        inside = (1 - step(-0.4, 0.5, np.abs(side) - width)) * (along > -5) * (along < tip)
        facet = np.where(side > 0, 0.30, 0.78) + 0.20 * np.clip(along / tip, 0, 1) - 0.05 * rng.random()
        flip = np.where(np.sign(X) * np.sign(Y) > 0, facet, 1.08 - facet)
        im = over(im, hexa("03141f"), (1 - step(0.6, 1.6, np.abs(side) - width)) * (along > -5) * (along < tip + 0.6))
        im = over(im, ramp(VORTEX, np.clip(flip, 0, 1)), inside)
        im = over(im, (0.93, 1, 1), 0.8 * np.exp(-(side / 0.5) ** 2) * (width > 0.4))
    return glow(im, d, hexa("37c9ff"), 6, 0.45)


def storm():
    """Lightning running over a dark frame."""
    d = box(5)
    im = body(d, 6.5, 2.8, bevel(d, 6.5, 2.8, 2.6, 3), metal("05070f", "161d38", "34406e", "8fa0dd"), 0.3, rim=hexa("010208"))
    for seed, w, col in ((31, 1.0, "9fe9ff"), (37, 0.7, "ffffff"), (43, 0.6, "8c7bff")):
        path = 3.4 * noise(seed, 5, 5)
        im = over(im, hexa("2f7dff"), 0.55 * np.exp(-(np.abs(d + 1.8 - path) / 3.0) ** 1.4) * band(d, 8, 8, 2))
        im = over(im, hexa(col), np.exp(-(np.abs(d + 1.8 - path) / w) ** 2) * band(d, 8, 8, 2))
    return glow(im, d, hexa("3f7dff"), 6, 0.5)


LAVA = [(0, hexa("2a0502")), (.35, hexa("b3200a")), (.62, hexa("ff6a12")), (.85, hexa("ffc53a")), (1, hexa("fffbd6"))]


def flamed(seed, rgbs, count=10, low=10, high=17, width=8.5):
    """A row of flames as an RGBA picture: hot at the foot, dark at the tip."""
    im = blank()
    for k, (stops, scale) in enumerate(rgbs):
        reach, d = tongues(seed + k * 7, count, low * scale, high * scale, width * (0.7 + 0.3 * scale))
        heat = np.clip(1 - np.maximum(d, 0) / np.maximum(reach, 0.01), 0, 1)
        a = step(0, 0.16, heat) * (d > -4)
        im = over(im, ramp(stops, np.clip(0.18 + heat * 0.8, 0, 1)), a)
    return im


RED = [(0, hexa("4a0303")), (.3, hexa("a30d06")), (.6, hexa("e8330c")), (1, hexa("ff7a1e"))]
ORANGE = [(0, hexa("d6300a")), (.4, hexa("ff7a14")), (.75, hexa("ffc53a")), (1, hexa("fff3b0"))]


def phoenix():
    """Red-hot metal with red flames climbing out of it (small on the screen: gold drowned the red)."""
    im = flamed(3, ((RED, 1.0), (ORANGE, 0.55)), count=8, low=12, high=18, width=11)
    d = box(6)
    im = body(d, 6, 1.8, bevel(d, 6, 1.8, 3.0), metal("2a0502", "9c1a08", "ee4a12", "ffc25a"), 0.55, rim=hexa("1c0401"), base=im)
    return im


def embers():
    """Burnt rock with glowing cracks."""
    d = box(4)
    rock = noise(11, 2.4)
    im = body(d, 8, 3.0, bevel(d, 8, 3.0, 2.6, 4) + 0.9 * rock, metal("080504", "241410", "4b2d23", "96685a"), 0.12, rim=hexa("050100"))
    crack = np.abs(noise(17, 5.0, 3))
    hot = np.exp(-(crack / 0.16) ** 2) * band(d, 7.6, 2.8)
    im = over(im, hexa("c22a06"), np.exp(-(crack / 0.36) ** 2) * band(d, 7.6, 2.8) * 0.8)
    im = over(im, ramp(LAVA, 0.55 + 0.4 * hot), hot)
    return glow(im, d, hexa("ff4a10"), 6, 0.6)


def feather():
    """Gold wings folded over the two upper corners."""
    d = box(6)
    im = body(d, 5.5, 2.4, bevel(d, 5.5, 2.4, 3), metal("300a04", "8c2a0c", "ee7d22", "ffe5ac"), 0.5, rim=hexa("160301"))
    for k in range(5, -1, -1):
        a = np.radians(200 - k * 21)                      # from along the top edge down to along the side
        size = 31 - 2.0 * abs(k - 2.5)
        ox, oy = 48.5, -47.5
        px, py = AX - ox, Y - oy
        ca, sa = np.cos(a), np.sin(a)
        along, side = px * ca + py * -sa, px * sa + py * ca
        t = np.clip(along / size, 0, 1)
        w = 4.6 * np.sqrt(np.clip(t * 6, 0, 1)) * (1 - t ** 2.6)
        ins = (1 - step(-0.4, 0.5, np.abs(side) - w)) * (along > 0) * (along < size)
        edge = (1 - step(0.6, 1.7, np.abs(side) - w)) * (along > -1) * (along < size + 1)
        h = 2.4 * np.clip(1 - (np.abs(side) / np.maximum(w, 0.3)) ** 2, 0, 1) + 0.35 * np.cos((along - np.abs(side)) * 2.4)
        im = over(im, hexa("220602"), edge)
        im = over(im, grade(*light(h, 1, 0.45), metal("4a1204", "c25510", "ffb936", "fff6d0")), ins)
    dx, dy = AX - 47, Y + 47
    r = np.hypot(dx, dy)
    im = over(im, hexa("220602"), 1 - step(5.0, 6.2, r))
    im = over(im, grade(*light(np.sqrt(np.clip(25 - r * r, 0, None)), .9, .9, 30), metal("4a0303", "c21b0a", "ff6a3a", "ffffff")), 1 - step(4.4, 5.2, r))
    return glow(im, d, hexa("ff7a1e"), 5, 0.3)


def spikes(seed, count, low, high, w, stops, rim, facet=True):
    """Pointed shards standing on the edge, each with a lit and a shaded face."""
    rng = np.random.default_rng(seed)
    im, d = blank(), box(4)
    side = np.where(AX > AY, np.where(X > 0, 1, 3), np.where(Y > 0, 2, 0))
    for s in range(4):
        u = X if s in (0, 2) else Y
        lit = {0: 1, 1: -1, 2: 1, 3: -1}[s]
        for k in range(count):
            at = (k + 0.5 + rng.uniform(-0.3, 0.3)) / count * 2 * HALF - HALF
            tall, ww = rng.uniform(low, high), w * rng.uniform(0.7, 1.3)
            off = (u - at - rng.uniform(-0.2, 0.2) * np.maximum(d, 0))
            wid = ww * np.clip(1 - np.maximum(d, -3) / tall, 0, 1.2)
            here = (side == s) & (d < tall) & (d > -5)
            tone = np.where(off * lit < 0, 0.86, 0.36) + 0.1 * d / tall
            im = over(im, rim, (1 - step(0.4, 1.5, np.abs(off) - wid)) * here)
            im = over(im, ramp(stops, np.clip(tone, 0, 1)), (1 - step(-0.5, 0.4, np.abs(off) - wid)) * here)
    return im


ICE = metal("0c2b4d", "3f8fc9", "a9e4ff", "ffffff")


def frost():
    im = spikes(8, 9, 6, 14.5, 4.6, ICE, hexa("071a30"))
    d = box(5)
    im = body(d, 6.5, 1.8, bevel(d, 6.5, 1.8, 2.8, 3) + 0.5 * noise(3, 3), ICE, 0.6, rim=hexa("05152a"), base=im)
    return glow(im, d, hexa("7fd4ff"), 6, 0.35)


def fel():
    im = flamed(41, (([(0, hexa("052b08")), (.4, hexa("148a12")), (1, hexa("4fe02a"))], 0.95),
                     ([(0, hexa("2fae14")), (.5, hexa("a6ff3a")), (1, hexa("f6ffc9"))], 0.55)), 9, 9, 16.5, 8)
    d = box(3)
    im = body(d, 7, 2, bevel(d, 7, 2, 2.6, 4) + 0.7 * noise(12, 2.5), metal("060a05", "1c2a18", "3f5a37", "9cc48b"), 0.2, rim=hexa("020401"), base=im)
    crack = np.abs(noise(19, 5, 3))
    return over(im, hexa("8dff2e"), np.exp(-(crack / 0.15) ** 2) * band(d, 6.4, 1.6))


def void():
    d = box(7)
    smoke = noise(51, 5.5, 4)
    a = np.clip(1.0 - np.maximum(d, 0) / (11.5 + 5.5 * smoke), 0, 1) ** 1.2 * step(-3, 1, d) * (1 - step(13, 15.8, np.maximum(AX, AY) - HALF))
    im = over(blank(), ramp([(0, hexa("12031f")), (.5, hexa("4a1590")), (1, hexa("9a4dff"))], np.clip(a * 0.9, 0, 1)), a * 0.95)
    return body(d, 6.5, 2.0, bevel(d, 6.5, 2.0, 3) + 0.3 * smoke, metal("08020f", "2b0f52", "7a3fd0", "ecd6ff"), 0.6, 26, rim=hexa("050009"), base=im)


def arcane():
    d = box(4)
    im = over(blank(), hexa("0c0620"), band(d, 8.4, 3.2))
    for a, b in ((-0.8, 2.4), (7.4, -5.2)):
        im = over(im, grade(*light(bevel(d, a, b, 1.5), 1, 0.4), metal("33124f", "8d3fc6", "e6a0ff", "ffffff")), band(d, a, b))
    u = np.where(AX > AY, Y, X)
    rune = np.exp(-((np.abs((u + 100) % 8.0 - 4.0) - 1.6) / 0.6) ** 2) * band(d, 4.4, -1.6, 0.4) * (ALONG < 0.72)
    im = over(im, hexa("ff9ff5"), rune * 0.9)
    im = gem(45.5, 45.5, 5.6, metal("3d0f5c", "a03fdd", "f0b0ff", "ffffff"), im, hexa("10041c"), True)
    im = gem(0, 49, 4.0, metal("3d0f5c", "a03fdd", "f0b0ff", "ffffff"), im, hexa("10041c"), True)
    return glow(im, d, hexa("c45bff"), 5.5, 0.4)


def blood():
    d = box(5)
    im = body(d, 6.8, 2.6, bevel(d, 6.8, 2.6, 3) + 0.25 * noise(61, 4), metal("1a0104", "6d0713", "cf1d2c", "ffd0c8"), 0.85, 34, rim=hexa("0b0002"))
    rng = np.random.default_rng(6)                       # drops hanging from the lower edge
    for at, tall, w in ((-33, 9, 3.4), (-19, 5.5, 2.6), (-3, 11, 3.8), (14, 6.5, 2.8), (31, 10, 3.4)):
        u, v = X - at, Y - HALF
        wid = w * np.where(v < tall * 0.6, 0.62 + 0.38 * np.clip(v / (tall * 0.6), 0, 1), np.sqrt(np.clip(1 - ((v - tall * 0.6) / (tall * 0.4)) ** 2, 0, 1)))
        wid = np.where((v < 0) | (v > tall), 0, wid)
        h = np.sqrt(np.clip(wid ** 2 - u ** 2, 0, None))
        im = over(im, hexa("0b0002"), (1 - step(0.4, 1.4, np.abs(u) - wid)) * (v > 0) * (v < tall + 1))
        im = over(im, grade(*light(h, .9, .9, 34), metal("3a020a", "9a0b1a", "e52f3c", "ffffff")), (1 - step(-0.4, 0.4, np.abs(u) - wid)) * (v > 0.5))
    return im


def grove():
    """A vine around the frame with leaves at the corners."""
    d = box(8)
    u = np.where(AX > AY, Y * np.sign(X), -X * np.sign(Y))
    im = blank()
    for ph, col in ((0, metal("120c05", "3d2b14", "7c5b30", "d8bd8a")), (np.pi, metal("0c1405", "2b4414", "5f8a30", "cdeb95"))):
        c = d + 2.0 + 2.2 * np.sin(u * 2 * np.pi / 19.2 + ph)
        im = over(im, hexa("060a02"), 1 - step(3.0, 4.0, np.abs(c)))
        im = over(im, grade(*light(np.sqrt(np.clip(7.3 - c * c, 0, None)), .9, .3), col), 1 - step(2.2, 3.0, np.abs(c)))
    for tilt, size, w in ((0.75, 17, 5.2), (-0.75, 17, 5.2), (0.0, 16, 5.6)):
        a = np.pi / 4 + tilt
        px, py = AX - 41, AY - 41
        along, side = px * np.cos(a) + py * np.sin(a), -px * np.sin(a) + py * np.cos(a)
        t = np.clip(along / size, 0, 1)
        wid = w * np.sin(np.pi * t ** 0.75) * (along > 0) * (along < size)
        h = 1.7 * np.clip(1 - np.abs(side) / np.maximum(wid, 0.3), 0, 1) + 0.22 * np.cos((along - np.abs(side)) * 2.6)
        im = over(im, hexa("081204"), (1 - step(0.4, 1.5, np.abs(side) - wid)) * (along > 0) * (along < size))
        im = over(im, grade(*light(h, 1.1, .3), metal("12300a", "2f7a1c", "7fd23f", "f0ffce")), (1 - step(-0.4, 0.4, np.abs(side) - wid)) * (wid > 0.3))
    return im


def holy():
    d = box(8)
    ray = 0.5 + 0.5 * np.cos(ANG * 32)
    im = over(blank(), hexa("ffe9a0"), np.clip(np.exp(-(np.maximum(d, 0) / (4.5 + 5 * ray)) ** 2), 0, 1) * 0.7 * step(-2, 1, d) * (1 - step(13, 15.8, np.maximum(AX, AY) - HALF)))
    return body(d, 6, 2.2, bevel(d, 6, 2.2, 3), metal("6b4a12", "d3a640", "fff0b8", "ffffff"), 0.6, rim=hexa("3a2404"), base=im)


TINT = {"Bevel": bevel_, "Double": double, "Corners": brackets, "Neon": neon, "Studs": studs, "Rope": rope}
PAINT = {"Onyx": onyx, "Iron": iron, "Steel": steel, "Silver": silver, "Gold": gold, "Royal": royal, "Bronze": bronze,
         "Blades": vortex, "Crystal": crystal, "Storm": storm, "Phoenix": phoenix, "Embers": embers, "Feather": feather,
         "Frost": frost, "Fel": fel, "Void": void, "Arcane": arcane, "Blood": blood, "Grove": grove, "Holy": holy}


def render(draw):
    im = np.clip(draw(), 0, 1)                            # premultiplied, SS times too large
    im = im.reshape(N, SS, N, SS, 4).mean((1, 3))
    a = im[..., 3:]
    rgb = np.where(a > 1e-4, im[..., :3] / np.maximum(a, 1e-4), 0)
    # the colour runs on where nothing is drawn, so the edge does not go dark when the game shrinks the picture
    empty = a[..., 0] < 0.02
    if empty.any():
        w = np.where(empty, 0, 1.0)
        for _ in range(3):
            blur = np.stack([gaussian_filter(rgb[..., i] * w, 1.5) for i in range(3)], -1) / np.maximum(gaussian_filter(w, 1.5), 1e-4)[..., None]
            fill = empty & (gaussian_filter(w, 1.5) > 1e-3)
            rgb = np.where(fill[..., None], blur, rgb)
            w = np.where(fill, 1.0, w)
    return Image.fromarray((np.concatenate([np.clip(rgb, 0, 1), a], -1) * 255 + 0.5).astype(np.uint8), "RGBA")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--sheet", nargs="+")
    ap.add_argument("--only")
    args = ap.parse_args()
    done = {}
    for name, draw in {**TINT, **PAINT}.items():
        if args.only and name not in args.only.split(","):
            continue
        done[name] = render(draw)
        done[name].save(f"{OUT}/Frame{name}.tga")
    if not args.only:                                     # the cooldown's sweep: the part of the icon a border leaves free
        a = (np.clip(1 - step(-6.6, -5.4, box(5)), 0, 1).reshape(N, SS, N, SS).mean((1, 3)) * 255 + 0.5).astype(np.uint8)[16:112, 16:112]
        alpha = Image.fromarray(a).resize((64, 64), Image.LANCZOS)
        white = Image.new("L", (64, 64), 255)
        Image.merge("RGBA", (white, white, white, alpha)).save(f"{OUT}/FrameSwipe.tga")
    if args.sheet:
        from PIL import ImageChops, ImageDraw
        icons = [Image.open(p).convert("RGB") for p in args.sheet[1:]]
        cell, cols = 200, 7
        rows = -(-len(done) // cols)
        sheet = Image.new("RGB", (cols * cell, rows * cell), (58, 52, 46))
        pen = ImageDraw.Draw(sheet)
        for i, (name, art) in enumerate(done.items()):
            x, y = i % cols * cell, i // cols * cell
            if name in TINT:
                tint = Image.new("RGB", art.size, ((198, 30, 58), (0, 255, 152), (63, 199, 235))[i % 3])
                art = Image.merge("RGBA", (*ImageChops.multiply(art.convert("RGB"), tint).split(), art.getchannel("A")))
            icon = icons[i % len(icons)].resize((96, 96), Image.LANCZOS)
            sheet.paste(icon, (x + 20, y + 24)); sheet.paste(art, (x + 4, y + 8), art)
            small = art.resize((60, 60), Image.BILINEAR)   # the size on a bar
            sheet.paste(icon.resize((45, 45), Image.LANCZOS), (x + 141, y + 50)); sheet.paste(small, (x + 133, y + 42), small)
            pen.text((x + 20, y + 150), name, fill=(255, 255, 255))
        sheet.save(args.sheet[0])
