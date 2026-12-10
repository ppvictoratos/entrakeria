#!/usr/bin/env python3
"""Draws contact sheets of the animations to PNG, so a pose can be checked without opening the app.

Each row is one exercise: the first pose, the last pose (both from the exercise's own view) and the last
pose from three-quarters. Usage from the repo root:
    python3 tools/animations/preview.py [out_prefix] [id ...]
Needs Pillow (pip install pillow).
"""
import glob
import json
import math
import pathlib
import sys

from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parents[2]
CELL = (300, 270)
GOLD, CLAY, PARCH, LINE, BG, BRONZE = (214, 169, 77), (176, 100, 38), (232, 220, 200), (70, 52, 36), (26, 20, 17), (150, 100, 55)


def project(p, yaw, pitch=0.17):
    x = p[0] * math.cos(yaw) + p[2] * math.sin(yaw)
    z = -p[0] * math.sin(yaw) + p[2] * math.cos(yaw)
    return x, p[1] * math.cos(pitch) - z * math.sin(pitch), p[1] * math.sin(pitch) + z * math.cos(pitch)


def draw(d, anim, sample, yaw, origin):
    names = anim["joints"]
    pts = {n: (sample[i * 3] / 1000, sample[i * 3 + 1] / 1000, sample[i * 3 + 2] / 1000) for i, n in enumerate(names)}
    focus, extent = anim.get("focusY", 0.86), anim.get("extent", 2.0)
    scale = min(CELL) / extent
    cx, cy, _ = project((0, focus, -0.15), yaw)

    def scr(p):
        x, y, depth = project(p, yaw)
        return (origin[0] + CELL[0] / 2 + (x - cx) * scale, origin[1] + CELL[1] / 2 - (y - cy) * scale, depth)

    ring = [scr((0.6 * math.cos(a / 24 * 2 * math.pi), 0, -0.15 + 0.6 * math.sin(a / 24 * 2 * math.pi)))[:2] for a in range(25)]
    d.line(ring, fill=LINE, width=1)
    arrow = (scr((0, 0, 0.45)), scr((0, 0, 0.7)))
    d.line([arrow[0][:2], arrow[1][:2]], fill=BRONZE, width=2)

    items = []
    for prop in anim.get("props", []):
        if prop["kind"] == "box":
            cx_, cy_, cz_ = [v / 1000 for v in prop["at"]]; w, h, dd = [v / 1000 for v in prop["size"]]
            corners = [(cx_ + sx * w / 2, cy_ + sy * h / 2, cz_ + sz * dd / 2) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
            s = [scr(c) for c in corners]
            for i in range(8):
                for j in range(i + 1, 8):
                    if bin(i ^ j).count("1") == 1:
                        items.append((-9, lambda a=s[i], b=s[j]: d.line([a[:2], b[:2]], fill=BRONZE, width=1)))
        elif prop["kind"] == "dumbbell":
            c = pts[prop["joint"]]
            if prop.get("joint2"):
                c = tuple((a + b) / 2 for a, b in zip(c, pts[prop["joint2"]]))
            ax = {"x": (1, 0, 0), "y": (0, 1, 0), "z": (0, 0, 1)}[prop.get("axis", "z")]
            h = prop["length"] / 2000
            a, b = scr(tuple(c[i] - ax[i] * h for i in range(3))), scr(tuple(c[i] + ax[i] * h for i in range(3)))
            r = prop["plate"] / 2000 * scale
            def dumb(a=a, b=b, r=r):
                d.line([a[:2], b[:2]], fill=PARCH, width=3)
                for e in (a, b):
                    d.ellipse([e[0] - r, e[1] - r, e[0] + r, e[1] + r], fill=PARCH)
            items.append(((a[2] + b[2]) / 2, dumb))
        elif prop["kind"] == "bar":
            if prop.get("joint"):
                p1, p2 = pts[prop["joint"]], pts[prop["joint2"]]
                v = tuple(b - a for a, b in zip(p1, p2)); n = math.sqrt(sum(c * c for c in v)) or 1
                e = prop["length"] / 1000
                p1 = tuple(p1[i] - v[i] / n * e for i in range(3)); p2 = tuple(p2[i] + v[i] / n * e for i in range(3))
            else:
                c = [v / 1000 for v in prop["at"]]; h = prop["length"] / 2000
                p1, p2 = (c[0] - h, c[1], c[2]), (c[0] + h, c[1], c[2])
            a, b = scr(p1), scr(p2)
            items.append(((a[2] + b[2]) / 2, lambda a=a, b=b: d.line([a[:2], b[:2]], fill=PARCH, width=4)))

    for a, b in anim["bones"]:
        pa, pb = scr(pts[a]), scr(pts[b])
        side = {x[-1] for x in (a, b) if x[-1] in "LR"}
        color = GOLD if side == {"L"} else CLAY if side == {"R"} else PARCH
        items.append(((pa[2] + pb[2]) / 2, lambda pa=pa, pb=pb, c=color: d.line([pa[:2], pb[:2]], fill=c, width=5)))
    h = scr(pts[anim["head"]]); r = anim["headRadius"] / 1000 * scale
    items.append((h[2], lambda: d.ellipse([h[0] - r, h[1] - r, h[0] + r, h[1] + r], outline=PARCH, width=3)))
    for _, fn in sorted(items, key=lambda i: i[0]):
        fn()


def main():
    args = sys.argv[1:]
    prefix = args[0] if args else "preview"
    wanted = set(args[1:])
    anims = [json.load(open(f)) for f in sorted(glob.glob(str(ROOT / "Animations" / "*.json")))]
    anims = [a for a in anims if not wanted or a["id"] in wanted]
    per_sheet = 7
    for s in range(0, len(anims), per_sheet):
        chunk = anims[s:s + per_sheet]
        img = Image.new("RGB", (CELL[0] * 3, CELL[1] * len(chunk)), BG)
        d = ImageDraw.Draw(img)
        for row, a in enumerate(chunk):
            yaw = math.radians(a.get("view", 35))
            for col, (sample, y) in enumerate([(a["samples"][0], yaw), (a["samples"][-1], yaw), (a["samples"][-1], 0.6)]):
                draw(d, a, sample, y, (col * CELL[0], row * CELL[1]))
            d.text((8, row * CELL[1] + 6), a["id"], fill=GOLD)
        out = f"{prefix}-{s // per_sheet}.png"
        img.save(out)
        print("wrote", out)


if __name__ == "__main__":
    main()
