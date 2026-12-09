#!/usr/bin/env python3
"""Draws the Glue Handheld wallpapers: python3 make.py [outdir]. Needs PIL and numpy."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

W, H = 1920, 1200
Y, X = np.mgrid[0:H, 0:W].astype(np.float32)
U, V = X / W, Y / H
rng = np.random.default_rng(7)


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32)


def vgrad(*stops):
    """vertical gradient through (pos, colour) stops"""
    out = np.zeros((H, W, 3), np.float32)
    pos = [p for p, _ in stops]
    for c in range(3):
        out[..., c] = np.interp(V, pos, [rgb(col)[c] for _, col in stops])
    return out


def blob(img, cx, cy, r, col, a=1.0):
    """soft round light added on top"""
    d = ((U - cx) * W / H) ** 2 + (V - cy) ** 2
    img += np.exp(-d / (2 * r * r))[..., None] * rgb(col) * a


def ribbon(img, y0, amp, freq, phase, width, col, a=1.0, tilt=0.0):
    """a glowing band along a sine curve"""
    cy = y0 + tilt * (U - 0.5) + amp * np.sin(U * freq * 2 * np.pi + phase)
    d = np.abs(V - cy)
    img += (np.exp(-(d / width) ** 2) * 0.55 + np.exp(-(d / (width * 0.18)) ** 2) * 0.45)[..., None] * rgb(col) * a


def bokeh(img, n, cols, rmin, rmax, alpha, ymin=0.0, ymax=1.0, blur=3, band=None):
    layer = Image.new("RGB", (W, H))
    arr = np.zeros((H, W, 3), np.float32)
    for _ in range(n):
        cx, cy = rng.uniform(0, W), rng.uniform(ymin * H, ymax * H)
        if band:  # keep to a diagonal band
            cy = (band[0] + (band[1] - band[0]) * cx / W) * H + rng.normal(0, band[2] * H)
        r = rng.uniform(rmin, rmax)
        col = rgb(cols[rng.integers(len(cols))]) * rng.uniform(alpha * 0.4, alpha)
        x0, x1 = int(max(0, cx - r - 2)), int(min(W, cx + r + 2))
        y0, y1 = int(max(0, cy - r - 2)), int(min(H, cy + r + 2))
        d = np.sqrt((X[y0:y1, x0:x1] - cx) ** 2 + (Y[y0:y1, x0:x1] - cy) ** 2)
        disc = np.clip(r - d, 0, 1) * (0.75 + 0.25 * np.clip(d / r, 0, 1) ** 4)
        arr[y0:y1, x0:x1] += disc[..., None] * col
    layer = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(blur))
    img += np.asarray(layer, np.float32)


def soft(img_r):
    return np.asarray(Image.fromarray(img_r).filter(ImageFilter.GaussianBlur(2)), np.float32)


def save(img, path):
    # a little noise keeps the gradients from banding
    img = img + rng.normal(0, 1.1, (H, W, 1)).astype(np.float32)
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(path, quality=86, optimize=True, progressive=True)


def w_soft():
    img = vgrad((0, "#e9a6b8"), (0.5, "#b9a3e0"), (1, "#7fa6e6"))
    blob(img, 0.12, 0.15, 0.32, "#ffb07a", 0.5)
    blob(img, 0.88, 0.25, 0.28, "#7fd0ff", 0.35)
    blob(img, 0.5, 1.0, 0.38, "#8a6ad8", 0.4)
    img *= 0.78
    return img


def w_ribbons():
    img = vgrad((0, "#0b1020"), (0.6, "#141a33"), (1, "#1d1430"))
    ribbon(img, 0.52, 0.10, 0.8, 0.3, 0.06, "#6fd3ff", 0.65, tilt=-0.18)
    ribbon(img, 0.58, 0.08, 0.95, 1.4, 0.05, "#b48cff", 0.55, tilt=-0.22)
    ribbon(img, 0.64, 0.12, 0.7, 2.6, 0.08, "#ff8fc8", 0.35, tilt=-0.15)
    blob(img, 0.5, 0.55, 0.35, "#3a4cff", 0.18)
    return img


def w_bokeh():
    img = vgrad((0, "#120d1d"), (0.5, "#1b1730"), (1, "#0d1622"))
    blob(img, 0.3, 0.6, 0.45, "#ff9a5a", 0.16)
    blob(img, 0.8, 0.4, 0.4, "#5aa8ff", 0.14)
    cols = ["#ffc27a", "#ff8a8a", "#8ac6ff", "#c8a2ff", "#fff0c8"]
    bokeh(img, 18, cols, 80, 150, 0.35, blur=14, band=(0.8, 0.25, 0.2))
    bokeh(img, 34, cols, 12, 55, 0.55, blur=3, band=(0.8, 0.25, 0.12))
    return img


def w_dusk():
    img = vgrad((0, "#1a1440"), (0.38, "#5a2d6e"), (0.62, "#e0766a"), (0.72, "#f6b77a"), (1, "#f6b77a"))
    blob(img, 0.62, 0.7, 0.18, "#ffe0a8", 0.55)
    # three hazy dune lines, darker toward the front
    for i, (base, amp, col) in enumerate([(0.74, 0.035, "#7a3d68"), (0.82, 0.05, "#4a2550"), (0.92, 0.04, "#26163a")]):
        edge = base + amp * np.sin(U * (2.2 + i) * np.pi + i * 1.7) + 0.02 * np.sin(U * 9 * np.pi + i)
        m = np.clip((V - edge) * H / 3, 0, 1)[..., None]
        img = img * (1 - m) + rgb(col) * m
    return img


def w_deep():
    img = vgrad((0, "#03122e"), (0.55, "#062a5c"), (1, "#020a1c"))
    blob(img, 0.5, -0.1, 0.45, "#2f7dff", 0.45)
    # faint light shafts from above
    for x, w, a in [(0.3, 0.05, 0.12), (0.45, 0.03, 0.1), (0.62, 0.06, 0.09), (0.75, 0.025, 0.08)]:
        sx = x + (V * 0.18)
        img += (np.exp(-((U - sx) / w) ** 2) * np.clip(1 - V * 1.1, 0, 1))[..., None] * rgb("#9cc8ff") * a
    bokeh(img, 40, ["#7fb6ff", "#b8e0ff"], 3, 10, 0.35, 0.2, 1.0)
    return img


def curtain(img, y0, amp, freq, phase, height, col, a):
    """aurora curtain: bright at its lower edge, fading upward in streaks"""
    edge = y0 + amp * np.sin(U * freq * 2 * np.pi + phase) + 0.015 * np.sin(U * 7 * np.pi + phase)
    up = edge - V
    shape = np.where(up > 0, np.exp(-up / height), np.exp(-(up / 0.03) ** 2))
    # streaks that come and go along the curtain
    streak = 0.6 + 0.4 * np.sin(U * 70 + 4 * np.sin(U * 9 + phase)) * (0.5 + 0.5 * np.sin(U * 5 + phase * 2))
    img += (shape * streak)[..., None] * rgb(col) * a


def w_aurora():
    img = vgrad((0, "#030b14"), (0.75, "#0a1c26"), (1, "#061018"))
    bokeh(img, 160, ["#ffffff", "#cfe8ff"], 0.6, 1.8, 0.7, 0.0, 0.8, blur=0.6)
    curtain(img, 0.52, 0.09, 0.55, 0.8, 0.13, "#3dffb0", 0.45)
    curtain(img, 0.42, 0.06, 0.8, 2.4, 0.1, "#4fb8ff", 0.22)
    curtain(img, 0.30, 0.05, 0.4, 4.0, 0.12, "#9a6bff", 0.12)
    return img


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).parent)
    for name, fn in [("soft-morning", w_soft), ("light-ribbons", w_ribbons), ("bokeh-night", w_bokeh),
                     ("dusk", w_dusk), ("deep-blue", w_deep), ("aurora", w_aurora)]:
        img = fn()
        save(img, out / f"{name}.jpg")
        size = (out / f"{name}.jpg").stat().st_size
        assert size < 400_000, f"{name}.jpg is {size} bytes"
        print(f"{name}.jpg {size // 1024} KB")


if __name__ == "__main__":
    main()
