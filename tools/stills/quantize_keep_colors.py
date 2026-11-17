"""Reduce a still image's colors without losing small accent colors.

The default method is k-means, started from an octree palette. Unlike a
plain median-cut reduction, it keeps colors that cover only a few pixels,
such as hair or window lights, because every color is pulled toward the
pixels that actually use it.

`--keep` reserves palette slots for accent colors that still get lost.
Reserved colors stay fixed while k-means adjusts the rest. No dithering
is applied.

Usage:
    python quantize_keep_colors.py IN.png OUT.png
    python quantize_keep_colors.py IN.png OUT.png --colors 32 --keep 200,230,90
    python quantize_keep_colors.py IN.png OUT.png --method mediancut --keep 200,230,90
"""

from __future__ import annotations

import argparse

import numpy as np
from PIL import Image

CHUNK = 65536


def parse_rgb(text: str) -> tuple[int, int, int]:
    parts = [int(p) for p in text.split(",")]
    if len(parts) != 3:
        raise argparse.ArgumentTypeError(f"expected R,G,B but got {text!r}")
    return parts[0], parts[1], parts[2]


def accent_shades(pixels: np.ndarray, anchor, radius: float, shades: int) -> list[tuple[int, int, int]]:
    """Pick up to `shades` colors from pixels near `anchor`, split by brightness."""
    dist = np.sqrt(((pixels - np.array(anchor)) ** 2).sum(axis=1))
    near = pixels[dist <= radius]
    if len(near) == 0:
        return []
    order = np.argsort(near.sum(axis=1))
    groups = np.array_split(near[order], min(shades, len(near)))
    return [tuple(int(v) for v in g.mean(axis=0)) for g in groups if len(g)]


def nearest(pixels: np.ndarray, palette: np.ndarray) -> np.ndarray:
    """Index of the nearest palette color for each pixel."""
    labels = np.empty(len(pixels), dtype=int)
    for start in range(0, len(pixels), CHUNK):
        chunk = pixels[start:start + CHUNK]
        d = ((chunk[:, None, :] - palette[None, :, :]) ** 2).sum(axis=2)
        labels[start:start + CHUNK] = d.argmin(axis=1)
    return labels


def initial_palette(img: Image.Image, count: int, method: str) -> np.ndarray:
    pil_method = Image.Quantize.MEDIANCUT if method == "mediancut" else Image.Quantize.FASTOCTREE
    base = img.quantize(colors=count, method=pil_method, dither=Image.Dither.NONE).convert("RGB")
    return np.array([c for _, c in base.getcolors(1 << 16)], dtype=float)


def kmeans(pixels: np.ndarray, free: np.ndarray, fixed: np.ndarray, iterations: int) -> np.ndarray:
    """Refine `free` colors with k-means; `fixed` colors take part but never move."""
    for _ in range(iterations):
        palette = np.vstack([free, fixed]) if len(fixed) else free
        labels = nearest(pixels, palette)
        moved = False
        for k in range(len(free)):
            members = pixels[labels == k]
            if len(members):
                center = members.mean(axis=0)
                if np.abs(center - free[k]).max() > 0.5:
                    moved = True
                free[k] = center
        if not moved:
            break
    return np.vstack([free, fixed]) if len(fixed) else free


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("input")
    ap.add_argument("output")
    ap.add_argument("--colors", type=int, default=32, help="total palette size")
    ap.add_argument("--method", choices=["kmeans", "mediancut"], default="kmeans")
    ap.add_argument("--iterations", type=int, default=15, help="k-means iterations")
    ap.add_argument("--keep", type=parse_rgb, action="append", default=[], help="accent color to preserve (R,G,B); repeatable")
    ap.add_argument("--keep-radius", type=float, default=60.0, help="RGB distance that counts as 'near' an accent color")
    ap.add_argument("--keep-shades", type=int, default=3, help="palette slots reserved per accent color")
    args = ap.parse_args()

    img = Image.open(args.input).convert("RGB")
    shape = np.asarray(img).shape
    pixels = np.asarray(img).reshape(-1, 3).astype(float)

    reserved: list[tuple[int, int, int]] = []
    for anchor in args.keep:
        shades = accent_shades(pixels, anchor, args.keep_radius, args.keep_shades)
        print(f"accent {anchor}: {len(shades)} shade(s) {shades}")
        reserved.extend(shades)
    fixed = np.array(reserved, dtype=float).reshape(-1, 3)

    free = initial_palette(img, max(1, args.colors - len(reserved)), args.method)
    if args.method == "kmeans":
        palette = kmeans(pixels, free, fixed, args.iterations)
    else:
        palette = np.vstack([free, fixed]) if len(fixed) else free

    out = palette[nearest(pixels, palette)].round().clip(0, 255).astype(np.uint8)
    result = Image.fromarray(out.reshape(shape))
    result.save(args.output)
    print(f"saved {args.output}: {img.size[0]}x{img.size[1]}, {len(result.getcolors(1 << 16))} colors, method {args.method}")


if __name__ == "__main__":
    main()
