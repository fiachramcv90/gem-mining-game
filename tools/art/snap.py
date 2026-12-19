#!/usr/bin/env python3
"""Snap an AI-generated (or any) image onto Gem Miner's pixel grid and palette.

    python3 tools/art/snap.py in.png out.png --size 16x16 [--crop] [--bg ff00ff]

Image generators draw "pixel art" with soft edges, off-grid pixels and
colours that are almost-but-not-quite on the palette. This fixes all three:

1. Every pixel is mapped to the nearest Resurrect-64 colour (the game's one
   master palette, spec §7), or to transparent if it is close to the
   background key colour (magenta by default; ask the generator for a flat
   #FF00FF background).
2. With --crop, the picture is cropped to its non-background content first.
3. The result is cut into a --size grid; each cell takes the colour most of
   its pixels have (majority vote, so a blurry edge cannot smear in a new
   colour). A cell that is mostly background becomes transparent.

Writes out.png at the true size plus out@8x.png, an 8x nearest-neighbour
preview for checking by eye. Always finish by hand in Pixelorama: this gets
you 80% of the way, not a final sprite. Needs Pillow (pip install pillow).
"""

import argparse
import collections
import sys

from PIL import Image

RESURRECT_64 = (
    "2e222f 3e3546 625565 966c6c ab947a 694f62 7f708a 9babb2 c7dcd0 ffffff "
    "6e2727 b33831 ea4f36 f57d4a ae2334 e83b3b fb6b1d f79617 f9c22b 7a3045 "
    "9e4539 cd683d e6904e fbb954 4c3e24 676633 a2a947 d5e04b fbff86 165a4c "
    "239063 1ebc73 91db69 cddf6c 313638 374e4a 547e64 92a984 b2ba90 0b5e65 "
    "0b8a8f 0eaf9b 30e1b9 8ff8e2 323353 484a77 4d65b4 4d9be6 8fd3ff 45293f "
    "6b3e75 905ea9 a884f3 eaaded 753c54 a24b6f cf657f ed8099 831c5d c32454 "
    "f04f78 f68181 fca790 fdcbb0"
).split()
PALETTE = [tuple(int(h[i : i + 2], 16) for i in (0, 2, 4)) for h in RESURRECT_64]
assert len(PALETTE) == 64


def hex_rgb(text):
    text = text.lstrip("#")
    return tuple(int(text[i : i + 2], 16) for i in (0, 2, 4))


def dist2(a, b):
    # Weighted RGB distance ("redmean"): cheap and closer to the eye than plain RGB.
    rm = (a[0] + b[0]) / 2
    dr, dg, db = a[0] - b[0], a[1] - b[1], a[2] - b[2]
    return (2 + rm / 256) * dr * dr + 4 * dg * dg + (2 + (255 - rm) / 256) * db * db


def classify(img, bg, bg_tol):
    """Map each pixel to a palette index, or -1 for background/transparent."""
    cache = {}
    w, h = img.size
    px = img.load()
    out = [[-1] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128 or dist2((r, g, b), bg) < bg_tol:
                continue
            key = (r, g, b)
            if key not in cache:
                cache[key] = min(range(64), key=lambda i: dist2(key, PALETTE[i]))
            out[y][x] = cache[key]
    return out


def content_box(grid):
    ys = [y for y, row in enumerate(grid) if any(v >= 0 for v in row)]
    xs = [x for x in range(len(grid[0])) if any(row[x] >= 0 for row in grid)]
    if not ys:
        sys.exit("the image is all background: check --bg")
    return min(xs), min(ys), max(xs) + 1, max(ys) + 1


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("src")
    ap.add_argument("dst")
    ap.add_argument("--size", required=True, help="target size in art pixels, e.g. 16x16")
    ap.add_argument("--crop", action="store_true", help="crop to content before gridding")
    ap.add_argument("--bg", default="ff00ff", help="background key colour (hex)")
    ap.add_argument("--bg-tol", type=float, default=6000.0, help="background match tolerance")
    args = ap.parse_args()

    tw, th = (int(v) for v in args.size.lower().split("x"))
    img = Image.open(args.src).convert("RGBA")
    grid = classify(img, hex_rgb(args.bg), args.bg_tol)
    x0, y0, x1, y1 = (0, 0, img.width, img.height)
    if args.crop:
        x0, y0, x1, y1 = content_box(grid)
        # Grow the box to the target aspect so the sprite is not stretched.
        bw, bh = x1 - x0, y1 - y0
        scale = max(bw / tw, bh / th)
        cw, ch = tw * scale, th * scale
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        x0, x1 = cx - cw / 2, cx + cw / 2
        y0, y1 = cy - ch / 2, cy + ch / 2

    out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    opx = out.load()
    cell_w, cell_h = (x1 - x0) / tw, (y1 - y0) / th
    for ty in range(th):
        for tx in range(tw):
            votes = collections.Counter()
            for y in range(int(y0 + ty * cell_h), max(int(y0 + (ty + 1) * cell_h), int(y0 + ty * cell_h) + 1)):
                for x in range(int(x0 + tx * cell_w), max(int(x0 + (tx + 1) * cell_w), int(x0 + tx * cell_w) + 1)):
                    if 0 <= x < img.width and 0 <= y < img.height:
                        votes[grid[y][x]] += 1
                    else:
                        votes[-1] += 1
            idx, _ = votes.most_common(1)[0] if votes else (-1, 0)
            if idx >= 0:
                opx[tx, ty] = PALETTE[idx] + (255,)
    out.save(args.dst)
    stem = args.dst.rsplit(".", 1)[0]
    out.resize((tw * 8, th * 8), Image.NEAREST).save(stem + "@8x.png")
    used = sorted({opx[x, y][:3] for x in range(tw) for y in range(th) if opx[x, y][3]})
    print(f"wrote {args.dst} ({tw}x{th}, {len(used)} palette colours) and {stem}@8x.png")


if __name__ == "__main__":
    main()
