#!/usr/bin/env python3
"""Generate crisp 4x-supersampled minimal RGBA vector icons (32x32 @2x for 14-16px AR display)."""
import math
from pathlib import Path
from PIL import Image, ImageDraw

ASSETS = Path(__file__).resolve().parent.parent / "agent" / "assets"
S = 128  # 4x supersample canvas -> downsampled to 32x32 RGBA PNG


def new_canvas():
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))


def save_icon(img: Image.Image, name: str):
    out = img.resize((32, 32), Image.Resampling.LANCZOS)
    path = ASSETS / f"ico-{name}.png"
    out.save(path, format="PNG", optimize=True)
    return path.stat().st_size


def draw_play(color):
    im = new_canvas()
    d = ImageDraw.Draw(im)
    d.polygon([(38, 24), (38, 104), (102, 64)], fill=color)
    return im


def draw_cam(color):
    im = new_canvas()
    d = ImageDraw.Draw(im)
    w = 10
    d.rounded_rectangle([16, 36, 112, 102], radius=16, outline=color, width=w)
    d.polygon([(42, 36), (52, 22), (76, 22), (86, 36)], fill=color)
    d.ellipse([46, 51, 82, 87], outline=color, width=w)
    return im


def draw_volume(color):
    im = new_canvas()
    d = ImageDraw.Draw(im)
    d.polygon([(20, 48), (42, 48), (68, 26), (68, 102), (42, 80), (20, 80)], fill=color)
    d.arc([58, 36, 94, 92], start=-50, end=50, fill=color, width=9)
    d.arc([70, 20, 114, 108], start=-52, end=52, fill=color, width=9)
    return im


def draw_chat(color):
    im = new_canvas()
    d = ImageDraw.Draw(im)
    w = 9
    d.rounded_rectangle([18, 22, 110, 90], radius=22, outline=color, width=w)
    d.polygon([(36, 88), (28, 110), (56, 90)], fill=color)
    # 3 subtle dots inside bubble
    for cx in (46, 64, 82):
        d.ellipse([cx - 5, 51, cx + 5, 61], fill=color)
    return im


def draw_trophy(color):
    im = new_canvas()
    d = ImageDraw.Draw(im)
    w = 9
    d.rounded_rectangle([34, 20, 94, 68], radius=18, outline=color, width=w)
    d.arc([14, 26, 40, 58], start=90, end=270, fill=color, width=8)
    d.arc([88, 26, 114, 58], start=-90, end=90, fill=color, width=8)
    d.line([(64, 68), (64, 98)], fill=color, width=w)
    d.line([(40, 102), (88, 102)], fill=color, width=w)
    return im


def draw_next(color):
    im = new_canvas()
    d = ImageDraw.Draw(im)
    w = 11
    d.line([(22, 64), (98, 64)], fill=color, width=w)
    d.line([(68, 34), (102, 64)], fill=color, width=w)
    d.line([(68, 94), (102, 64)], fill=color, width=w)
    return im


def draw_retry(color):
    im = new_canvas()
    d = ImageDraw.Draw(im)
    w = 10
    d.arc([22, 22, 106, 106], start=35, end=315, fill=color, width=w)
    d.polygon([(86, 16), (112, 42), (80, 46)], fill=color)
    return im


def draw_home(color):
    im = new_canvas()
    d = ImageDraw.Draw(im)
    w = 10
    d.line([(18, 60), (64, 22)], fill=color, width=w)
    d.line([(64, 22), (110, 60)], fill=color, width=w)
    d.rounded_rectangle([32, 54, 96, 106], radius=10, outline=color, width=w)
    return im


def draw_heart(color, filled=True):
    im = new_canvas()
    d = ImageDraw.Draw(im)
    pts = []
    for i in range(120):
        t = (i / 120.0) * 2 * math.pi
        x = 16 * (math.sin(t) ** 3)
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        px = 64 + x * 3.0
        py = 58 - y * 3.0
        pts.append((px, py))
    if filled:
        d.polygon(pts, fill=color)
    else:
        d.polygon(pts, outline=color, width=8)
    return im


def draw_star(color):
    im = new_canvas()
    d = ImageDraw.Draw(im)
    pts = []
    for i in range(10):
        ang = -math.pi / 2 + i * math.pi / 5
        r = 48 if i % 2 == 0 else 21
        pts.append((64 + r * math.cos(ang), 66 + r * math.sin(ang)))
    d.polygon(pts, fill=color)
    return im


def draw_flame(color):
    im = new_canvas()
    d = ImageDraw.Draw(im)
    pts = [
        (66, 14), (88, 42), (102, 70), (94, 98),
        (64, 114), (34, 98), (28, 68), (44, 46),
        (50, 60), (56, 36)
    ]
    d.polygon(pts, fill=color)
    return im


def main():
    ASSETS.mkdir(parents=True, exist_ok=True)
    dark_ink = (4, 22, 8, 255)       # #041608 on bright emerald button
    light_ink = (224, 248, 229, 255) # #E0F8E5 on ghost/outline button
    cyan_ink = (100, 218, 255, 255)  # #64DAFF
    gold_ink = (255, 204, 0, 255)    # #FFCC00
    amber_ink = (255, 154, 0, 255)   # #FF9A00
    coral_ink = (255, 75, 75, 255)   # #FF4B4B
    dim_heart = (90, 52, 56, 170)

    icons = {
        "play-dark": draw_play(dark_ink),
        "cam-dark": draw_cam(dark_ink),
        "next-dark": draw_next(dark_ink),
        "retry-dark": draw_retry(dark_ink),
        "volume": draw_volume(cyan_ink),
        "chat": draw_chat(amber_ink),
        "trophy": draw_trophy(gold_ink),
        "next": draw_next(light_ink),
        "home": draw_home(light_ink),
        "heart-on": draw_heart(coral_ink, filled=True),
        "heart-off": draw_heart(dim_heart, filled=False),
        "star": draw_star(gold_ink),
        "flame": draw_flame(amber_ink),
    }

    total = 0
    for name, im in icons.items():
        total += save_icon(im, name)
    print(f"Generated {len(icons)} crisp vector icons ({total / 1024:.1f} KB total)")


if __name__ == "__main__":
    main()
